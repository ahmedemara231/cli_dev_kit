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
  final checks = [
    _check(
      'gradle',
      _gradle(project),
      policy.gradleMinimum,
      policy.gradleWarning,
    ),
    _check(
      'agp',
      _agp(project),
      policy.agpMinimum,
      policy.agpWarning,
      unsupportedMajor: policy.agpFirstUnsupportedMajor,
    ),
  ];
  final statuses = checks.map((check) => check['status']);
  return {
    'id': 'flutter_${policy.version.replaceAll('.', '_')}_android_toolchain',
    'classification': 'review_declared_toolchain_versions',
    'source_url': policy.uri.toString(),
    if (capturedSource != null) 'captured_source': capturedSource,
    'status': statuses.any(_requiresReview.contains)
        ? 'review_required'
        : checks.every((check) => check['declared_version'] != null)
        ? 'observed'
        : 'partial',
    'runtime_status': 'pending',
    'checks': checks,
    'runtime_checks': [
      for (final check in policy.runtimeChecks) {...check, 'status': 'pending'},
    ],
    'limitations': [
      'Checks stable wrapper and Android application plugin declarations only.',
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
final _agpVersion = RegExp(
  r'''^version(?:\s*\(\s*['"]('''
  '$_stable'
  r''')['"]\s*\)|\s+['"]('''
  '$_stable'
  r''')['"])(?:\s+apply(?:\s+(?:false|true)|\s*\(\s*(?:false|true)\s*\)))?\s*;?$''',
);

_Declaration _agp(Project project) {
  final files = [
    for (final path in _settingsPaths)
      (path: path, input: _read(project, path)),
  ].where((file) => file.input.status != 'missing');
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
    final id = _agpId.firstMatch(code.trimLeft());
    if (id != null) {
      final version = _agpVersion.firstMatch(
        code.trimLeft().substring(id.end).trim(),
      );
      declarations.add(version?.group(1) ?? version?.group(2));
    }
  }
  return declarations.length > 1
      ? (version: null, status: 'conflicting', path: file.path)
      : (
          version: declarations.firstOrNull,
          status: 'unresolved',
          path: file.path,
        );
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
