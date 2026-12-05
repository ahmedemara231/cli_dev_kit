import 'dart:convert';
import 'dart:io';

import 'package:pub_semver/pub_semver.dart';

import 'android_release_guidance.dart';
import 'project.dart';

/// Reviews local declarations against the checker for the exact target.
Map<String, Object?> flutterAndroidAssessment(
  Project project,
  AndroidReleaseGuidance policy, {
  Map<String, Object?>? capturedSource,
}) {
  final settings = [
    for (final path in _settingsPaths)
      (path: path, input: _read(project, path)),
  ];
  final agp = _settingsDeclaration(settings, _agpId);
  final checks = [
    _check(
      'gradle',
      _gradle(project),
      policy.gradleMinimum,
      policy.gradleWarning,
    ),
    _check(
      'agp',
      agp,
      policy.agpMinimum,
      policy.agpWarning,
      unsupportedMajor: policy.agpFirstUnsupportedMajor,
    ),
  ];
  final kotlin = _kotlinAssessment(
    project,
    policy,
    agp,
    _settingsDeclaration(settings, _kgpId, absent: 'not_declared'),
  );
  final kotlinComparison = kotlin['comparison'] as Map<String, Object?>;
  final needsReview =
      checks.any((check) => _requiresReview.contains(check['status'])) ||
      _requiresReview.contains(kotlinComparison['status']);
  return {
    'id': 'flutter_${policy.version.replaceAll('.', '_')}_android_toolchain',
    'classification': 'review_declared_toolchain_versions',
    'source_url': policy.uri.toString(),
    if (capturedSource != null) 'captured_source': capturedSource,
    'status': needsReview
        ? 'review_required'
        : checks.every((check) => check['declared_version'] != null)
        ? 'observed'
        : 'partial',
    'runtime_status': 'pending',
    'checks': checks,
    'kotlin_gradle_plugin': kotlin,
    'runtime_checks': [
      for (final check in policy.runtimeChecks) {...check, 'status': 'pending'},
    ],
    'limitations': [
      'Checks scoped wrapper, Android application plugin and Kotlin declarations.',
      'Runtime Java and external KGP thresholds describe the reviewed Flutter source.',
      'Effective Gradle JVM, Kotlin plugin resolution, built-in Kotlin, '
          'Android SDK and builds require separate verification.',
    ],
  };
}

const _requiresReview = {
  'below_required',
  'below_recommended',
  'unsupported_major',
};

typedef _Declaration = ({String? version, String status, String? path});

Map<String, Object?> _check(
  String id,
  _Declaration declaration,
  String minimum,
  String recommended, {
  int? unsupportedMajor,
}) {
  final raw = declaration.version;
  var status = declaration.status;
  if (raw != null) {
    final version = Version.parse(raw);
    status = switch (version) {
      _ when unsupportedMajor != null && version.major >= unsupportedMajor =>
        'unsupported_major',
      _ when version < Version.parse(minimum) => 'below_required',
      _ when version < Version.parse(recommended) => 'below_recommended',
      _ => 'meets_reviewed_range',
    };
  }
  return {
    'id': id,
    'minimum': minimum,
    'recommended': recommended,
    if (unsupportedMajor != null) 'first_unsupported_major': unsupportedMajor,
    'status': status,
    if (declaration.path != null) 'path': declaration.path,
    if (raw != null) 'declared_version': raw,
  };
}

const _wrapper = 'android/gradle/wrapper/gradle-wrapper.properties';
final _distributionKey = RegExp(r'^distributionUrl(?:\s*[=:]\s*|\s+)(.*)$');
const _stable = r'[0-9]{1,4}\.[0-9]{1,4}\.[0-9]{1,4}';
final _distribution = RegExp(
  r'^https\\?://(?:services|downloads)\.gradle\.org/distributions/gradle-('
  '$_stable'
  r')-(?:all|bin)\.zip$',
);

_Declaration _gradle(Project project) {
  final input = _read(project, _wrapper);
  if (input.text case final text?) {
    final lines = const LineSplitter().convert(text).map((line) => line.trim());
    if (lines.any((line) => line.endsWith(r'\'))) {
      return (version: null, status: 'unresolved', path: _wrapper);
    }
    final declarations = lines.map(_distributionKey.firstMatch).nonNulls;
    if (declarations.length > 1) {
      return (version: null, status: 'conflicting', path: _wrapper);
    }
    final url = declarations.firstOrNull?.group(1);
    final version = url == null
        ? null
        : _distribution.firstMatch(url)?.group(1);
    return (version: version, status: 'unresolved', path: _wrapper);
  }
  return (version: null, status: input.status, path: _wrapper);
}

const _settingsPaths = [
  'android/settings.gradle',
  'android/settings.gradle.kts',
];
final _agpId = RegExp(
  r'''^id(?:\s*\(\s*(['"])com\.android\.application\1\s*\)|\s+(['"])com\.android\.application\2)\s*''',
);
final _pluginVersion = RegExp(
  r'''^version(?:\s*\(\s*['"]('''
  '$_stable'
  r''')['"]\s*\)|\s+['"]('''
  '$_stable'
  r''')['"])(?:\s+apply(?:\s+(?:false|true)|\s*\(\s*(?:false|true)\s*\)))?\s*;?$''',
);

final _kgpId = RegExp(
  r"""^id(?:\s*\(\s*(['"])(?:org\.jetbrains\.kotlin\.android|kotlin-android)\1\s*\)|\s+(['"])(?:org\.jetbrains\.kotlin\.android|kotlin-android)\2)\s*""",
);

_Declaration _settingsDeclaration(
  List<({String path, ({String? text, String status}) input})> settings,
  RegExp pluginId, {
  String absent = 'unresolved',
}) {
  final files = settings.where((file) => file.input.status != 'missing');
  if (files.isEmpty) return (version: null, status: 'missing', path: null);
  final blocked = files.where((file) => file.input.status == 'blocked_path');
  if (blocked.isNotEmpty) {
    return (version: null, status: 'blocked_path', path: blocked.first.path);
  }
  if (files.length != 1) {
    return (version: null, status: 'conflicting', path: null);
  }
  final file = files.single;
  final text = file.input.text;
  if (text == null) {
    return (version: null, status: file.input.status, path: file.path);
  }
  final declarations = <String?>[];
  for (final line in const LineSplitter().convert(text)) {
    final code = _settingsCode(line);
    if (code == null) {
      return (version: null, status: 'unresolved', path: file.path);
    }
    final id = pluginId.firstMatch(code.trimLeft());
    if (id != null) {
      final version = _pluginVersion.firstMatch(
        code.trimLeft().substring(id.end).trim(),
      );
      declarations.add(version?.group(1) ?? version?.group(2));
    }
  }
  return declarations.length > 1
      ? (version: null, status: 'conflicting', path: file.path)
      : (
          version: declarations.firstOrNull,
          status: declarations.isEmpty ? absent : 'unresolved',
          path: file.path,
        );
}

const _gradleProperties = 'android/gradle.properties';
final _builtInKotlinKey = RegExp(
  r'^android\.builtInKotlin(?:\s*[=:]\s*|\s+|$)(.*)$',
);
final _propertyKey = RegExp(r'^[^\s=:]+');

Map<String, Object?> _builtInKotlin(Project project) {
  final input = _read(project, _gradleProperties);
  final result = <String, Object?>{'path': _gradleProperties};
  final text = input.text;
  if (text == null) return {...result, 'status': input.status};
  final entries = <({String value, int line})>[];
  for (final (index, raw) in const LineSplitter().convert(text).indexed) {
    final line = raw.trim();
    if (line.startsWith('#') || line.startsWith('!')) continue;
    if (line.endsWith(r'\') ||
        (_propertyKey.stringMatch(line)?.contains(r'\') ?? false)) {
      return {...result, 'status': 'unresolved'};
    }
    if (_builtInKotlinKey.firstMatch(line) case final match?) {
      entries.add((value: match[1]!.trim(), line: index + 1));
    }
  }
  if (entries.isEmpty) return {...result, 'status': 'not_declared'};
  if (entries.length != 1) return {...result, 'status': 'conflicting'};
  final (:value, :line) = entries.single;
  return {
    ...result,
    'line': line,
    'status': const {'true', 'false'}.contains(value)
        ? 'declared'
        : 'unresolved',
    if (const {'true', 'false'}.contains(value)) 'enabled': value == 'true',
  };
}

Map<String, Object?> _kotlinAssessment(
  Project project,
  AndroidReleaseGuidance policy,
  _Declaration agp,
  _Declaration kgp,
) {
  final builtIn = _builtInKotlin(project);
  final agpMajor = agp.version == null
      ? null
      : Version.parse(agp.version!).major;
  final unsupported = policy.agpFirstUnsupportedMajor;
  final applicability = switch (agpMajor) {
    _ when !policy.skipsBuiltInKotlin => 'external_comparison',
    null => 'applicability_unresolved',
    _ when unsupported != null && agpMajor >= unsupported =>
      'applicability_unresolved',
    < 9 => 'external_comparison',
    _ when builtIn['enabled'] == false => 'external_comparison',
    _ when builtIn['enabled'] == true => 'built_in_kotlin_declared',
    _ => 'applicability_unresolved',
  };
  return {
    'declaration': {
      'status': kgp.version == null ? kgp.status : 'declared',
      if (kgp.path != null) 'path': kgp.path,
      if (kgp.version != null) 'declared_version': kgp.version,
    },
    'built_in_kotlin': builtIn,
    'app_application': _appKotlinApplication(project),
    'comparison': _check(
      'kgp',
      applicability == 'external_comparison'
          ? kgp
          : (version: null, status: applicability, path: kgp.path),
      policy.kgpMinimum,
      policy.kgpWarning,
    ),
    'runtime_status': 'pending',
  };
}

final _pluginsBlock = RegExp(r'^plugins\s*\{$');
final _applyPlugin = RegExp(r'^apply\b');
final _literalPluginId = RegExp(
  r'''^id(?:\s*\(\s*(['"])[a-zA-Z0-9_.-]+\1\s*\)|\s+(['"])[a-zA-Z0-9_.-]+\2)(?:\s|$)''',
);

Map<String, Object?> _appKotlinApplication(Project project) {
  final files = [
    for (final path in [
      'android/app/build.gradle',
      'android/app/build.gradle.kts',
    ])
      (path: path, input: _read(project, path)),
  ].where((file) => file.input.status != 'missing').toList();
  if (files.isEmpty) return {'status': 'missing'};
  if (files.length != 1) return {'status': 'conflicting'};
  final file = files.single;
  final text = file.input.text;
  final result = <String, Object?>{'path': file.path};
  if (text == null) return {...result, 'status': file.input.status};

  var inPlugins = false;
  var sawPlugins = false;
  var unresolved = false;
  var depth = 0;
  final declarations = <String>[];
  for (final raw in const LineSplitter().convert(text)) {
    final parsed = _settingsCode(raw);
    if (parsed == null) return {...result, 'status': 'unresolved'};
    final code = parsed.trim();
    if (inPlugins) {
      if (code == '}') {
        inPlugins = false;
      } else if (_kgpId.firstMatch(code) case final match?) {
        declarations.add(switch (code.substring(match.end).trim()) {
          '' || 'apply true' || 'apply(true)' => 'declared',
          'apply false' || 'apply(false)' => 'not_applied',
          _ => 'unresolved',
        });
      } else if (code.isNotEmpty && !_literalPluginId.hasMatch(code)) {
        unresolved = true;
      }
      continue;
    }
    if (depth == 0 && _pluginsBlock.hasMatch(code)) {
      if (sawPlugins) return {...result, 'status': 'conflicting'};
      inPlugins = sawPlugins = true;
    } else {
      if (_applyPlugin.hasMatch(code) || code.startsWith('plugins')) {
        unresolved = true;
      }
      // Count only braces outside the same quoted tokens used above.
      final structural = code.replaceAll(_gradleTokens, '');
      depth +=
          '{'.allMatches(structural).length - '}'.allMatches(structural).length;
      if (depth < 0) return {...result, 'status': 'unresolved'};
    }
  }
  return {
    ...result,
    'status': switch (declarations) {
      _ when inPlugins || depth != 0 => 'unresolved',
      [final status] when !unresolved => status,
      [] when !unresolved => 'not_declared',
      [] || [_] => 'unresolved',
      _ => 'conflicting',
    },
  };
}

// Accept simple single-line quotes and comments. Unsupported multiline or
// slashy syntax must remain unresolved rather than exposing a false match
// from text embedded in a string or comment.
final _gradleTokens = RegExp(
  r'''//.*|"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|(['"/\\])''',
);
final _multilineQuotes = RegExp('"""|\\x27\\x27\\x27');

String? _settingsCode(String line) {
  for (final token in _gradleTokens.allMatches(line)) {
    if (token.group(1) != null) return null;
    if (token.group(0)!.startsWith('//')) {
      line = line.substring(0, token.start);
      break;
    }
  }
  return _multilineQuotes.hasMatch(line) ? null : line;
}

({String? text, String status}) _read(Project project, String relative) {
  const maxBytes = 64 * 1024;
  try {
    final path = project.resolve(relative);
    final type = FileSystemEntity.typeSync(path, followLinks: false);
    if (type == FileSystemEntityType.notFound) {
      return (text: null, status: 'missing');
    }
    if (type != FileSystemEntityType.file) {
      return (text: null, status: 'blocked_path');
    }
    final input = File(path).openSync();
    try {
      final bytes = input.readSync(maxBytes + 1);
      return bytes.length > maxBytes
          ? (text: null, status: 'unresolved')
          : (text: utf8.decode(bytes), status: 'read');
    } on FormatException {
      return (text: null, status: 'unresolved');
    } finally {
      input.closeSync();
    }
  } on FormatException {
    return (text: null, status: 'blocked_path');
  } on FileSystemException {
    return (text: null, status: 'unreadable');
  }
}
