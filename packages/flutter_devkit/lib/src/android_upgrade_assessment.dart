import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:pub_semver/pub_semver.dart';
import 'package:toml/toml.dart';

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
  final app = _AndroidAppPluginInputs(project, settings);
  final agpApplication = _appPluginApplication(app, _agpId, _agpPluginIds);
  final agpComparison = _appPolicyComparison(
    agpApplication,
    'agp',
    policy.agpMinimum,
    policy.agpWarning,
    unsupportedMajor: policy.agpFirstUnsupportedMajor,
  );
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
    _appPluginApplication(app, _kgpId, _kotlinPluginIds),
  );
  final needsReview =
      checks.any((check) => _requiresReview.contains(check['status'])) ||
      _requiresReview.contains(agpComparison?['status']) ||
      kotlin.needsReview;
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
    'android_application_plugin': {
      'app_application': agpApplication,
      if (agpComparison != null) 'app_comparison': agpComparison,
      'runtime_status': 'pending',
    },
    'kotlin_gradle_plugin': kotlin.report,
    'runtime_checks': [
      for (final check in policy.runtimeChecks) {...check, 'status': 'pending'},
    ],
    'limitations': [
      'Checks scoped wrapper, Android application plugin and Kotlin declarations.',
      'App aliases use literal entries from the conventional Android version catalog.',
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
typedef _AndroidInput = ({String? text, String status, String? sha256});
typedef _AndroidSource = ({String path, _AndroidInput input});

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
  List<_AndroidSource> settings,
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

({Map<String, Object?> report, bool needsReview}) _kotlinAssessment(
  Project project,
  AndroidReleaseGuidance policy,
  _Declaration agp,
  _Declaration kgp,
  Map<String, Object?> application,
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
  final settingsComparison = _check(
    'kgp',
    applicability == 'external_comparison'
        ? kgp
        : (version: null, status: applicability, path: kgp.path),
    policy.kgpMinimum,
    policy.kgpWarning,
  );
  final appComparison = _appPolicyComparison(
    application,
    'kgp',
    policy.kgpMinimum,
    policy.kgpWarning,
    applicability: applicability,
  );
  return (
    report: {
      'declaration': {
        'status': kgp.version == null ? kgp.status : 'declared',
        if (kgp.path != null) 'path': kgp.path,
        if (kgp.version != null) 'declared_version': kgp.version,
      },
      'built_in_kotlin': builtIn,
      'app_application': application,
      'comparison': settingsComparison,
      if (appComparison != null) 'app_comparison': appComparison,
      'runtime_status': 'pending',
    },
    needsReview:
        _requiresReview.contains(settingsComparison['status']) ||
        _requiresReview.contains(appComparison?['status']),
  );
}

Map<String, Object?>? _appPolicyComparison(
  Map<String, Object?> application,
  String id,
  String minimum,
  String recommended, {
  String applicability = 'external_comparison',
  int? unsupportedMajor,
}) {
  final version = application['declared_version'] as String?;
  if (version == null) return null;
  final status = application['status'] == 'not_applied'
      ? 'not_applied'
      : applicability;
  return _check(
    id,
    (
      version: status == 'external_comparison' ? version : null,
      status: status,
      path: application['path'] as String?,
    ),
    minimum,
    recommended,
    unsupportedMajor: unsupportedMajor,
  );
}

final _pluginsBlock = RegExp(r'^plugins\s*\{$');
final _applyPlugin = RegExp(r'^apply\b');
final _literalPluginId = RegExp(
  r'''^id(?:\s*\(\s*(['"])[a-zA-Z0-9_.-]+\1\s*\)|\s+(['"])[a-zA-Z0-9_.-]+\2)(?:\s|$)''',
);
const _catalogPath = 'android/gradle/libs.versions.toml';
const _aliasAccessor =
    r'libs\.plugins\.([A-Za-z][A-Za-z0-9]*(?:\.[A-Za-z][A-Za-z0-9]*)*)';
final _parenthesizedAlias = RegExp(
  '^alias\\s*\\(\\s*$_aliasAccessor\\s*\\)(?=\\s|;|\$)',
);
final _groovyAlias = RegExp('^alias\\s+$_aliasAccessor(?=\\s|;|\$)');
final _catalogAlias = RegExp(
  r'^[A-Za-z][A-Za-z0-9]*(?:[._-][A-Za-z][A-Za-z0-9]*)*$',
);
final _catalogSeparators = RegExp(r'[._-]');
final _catalogPluginId = RegExp(r'^[a-zA-Z0-9_.-]+$');
final _catalogVersion = RegExp('^$_stable\$');
final _customCatalog = RegExp(
  r'\b(?:defaultLibrariesExtensionName|versionCatalogs)\b',
);
const _kotlinPluginIds = {'org.jetbrains.kotlin.android', 'kotlin-android'};
const _agpPluginIds = {'com.android.application'};
const _reservedAccessorParts = {'class', 'convention', 'extensions'};

Iterable<String> _matchingCatalogNames(
  Map<String, Object?> entries,
  String accessor,
) => entries.keys.where(
  (name) =>
      _catalogAlias.hasMatch(name) &&
      name.replaceAll(_catalogSeparators, '.') == accessor,
);

bool _conventionalCatalogScope(List<_AndroidSource> settings) {
  final available = settings.where((file) => file.input.status != 'missing');
  if (available.length != 1) return false;
  final text = available.single.input.text;
  if (text == null) return false;
  for (final raw in const LineSplitter().convert(text)) {
    final code = _settingsCode(raw);
    if (code == null ||
        _applyPlugin.hasMatch(code.trimLeft()) ||
        _customCatalog.hasMatch(code.replaceAll(_gradleTokens, ''))) {
      return false;
    }
  }
  return true;
}

final class _AndroidPluginCatalog {
  _AndroidPluginCatalog(Project project)
    : input = _read(project, _catalogPath, digest: true) {
    if (input.text case final text?) {
      try {
        tables = TomlDocument.parse(text).toMap();
      } on TomlException {
        // Invalid and duplicate definitions leave the catalog unresolved.
      } on FormatException {
        // A value the decoder cannot represent is unresolved as well.
      } on StackOverflowError {
        // A deeply nested catalog can exceed the parser's recursion limit.
      }
    }
  }

  final _AndroidInput input;
  Map<String, Object?>? tables;

  Map<String, Object?> resolve(String accessor, Set<String> pluginIds) {
    final evidence = <String, Object?>{
      'catalog_path': _catalogPath,
      if (input.sha256 case final hash?) 'catalog_sha256': hash,
    };
    final plugins = tables?['plugins'];
    if (plugins is! Map<String, Object?> ||
        accessor.split('.').any(_reservedAccessorParts.contains)) {
      return {...evidence, 'status': 'unresolved'};
    }
    final names = _matchingCatalogNames(plugins, accessor).take(2).toList();
    if (names.length != 1) {
      return {
        ...evidence,
        'status': names.isEmpty ? 'unresolved' : 'conflicting',
      };
    }
    final alias = names.single;
    final plugin = plugins[alias];
    if (plugin is! Map<String, Object?> ||
        plugin.length != 2 ||
        !plugin.containsKey('version') ||
        plugin['id'] is! String ||
        !_catalogPluginId.hasMatch(plugin['id'] as String)) {
      return {...evidence, 'status': 'unresolved'};
    }
    final pluginId = plugin['id'] as String;
    if (!pluginIds.contains(pluginId)) return {'status': 'other_plugin'};
    final versions = tables?['versions'];
    var version = plugin['version'];
    if (version is Map<String, Object?> &&
        version.length == 1 &&
        versions is Map<String, Object?> &&
        version['ref'] is String) {
      final ref = version['ref'] as String;
      final matches = _matchingCatalogNames(
        versions,
        ref.replaceAll(_catalogSeparators, '.'),
      ).take(2).toList();
      if (matches.length > 1) return {...evidence, 'status': 'conflicting'};
      version = versions[matches.firstOrNull];
    }
    if (version is! String || !_catalogVersion.hasMatch(version)) {
      return {...evidence, 'status': 'unresolved'};
    }
    return {
      ...evidence,
      'status': 'resolved',
      'catalog_alias': alias,
      'plugin_id': pluginId,
      'declared_version': version,
    };
  }
}

final _literalApply = RegExp(
  r'^apply(?:\s+(true|false)|\s*\(\s*(true|false)\s*\))$',
);

String _applicationStatus(String suffix) {
  final code = suffix.endsWith(';')
      ? suffix.substring(0, suffix.length - 1).trimRight()
      : suffix;
  if (code.isEmpty) return 'declared';
  final match = _literalApply.firstMatch(code);
  return switch (match?[1] ?? match?[2]) {
    'true' => 'declared',
    'false' => 'not_applied',
    _ => 'unresolved',
  };
}

final class _AndroidAppPluginInputs {
  _AndroidAppPluginInputs(this.project, this.settings);

  final Project project;
  final List<_AndroidSource> settings;
  late final files = [
    for (final path in [
      'android/app/build.gradle',
      'android/app/build.gradle.kts',
    ])
      (path: path, input: _read(project, path, digest: true)),
  ].where((file) => file.input.status != 'missing').toList();
  late final catalog = _conventionalCatalogScope(settings)
      ? _AndroidPluginCatalog(project)
      : null;
}

Map<String, Object?> _appPluginApplication(
  _AndroidAppPluginInputs app,
  RegExp literalId,
  Set<String> pluginIds,
) {
  final files = app.files;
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
  final declarations = <Map<String, Object?>>[];
  Map<String, Object?>? unresolvedAlias;
  final groovy = file.path.endsWith('.gradle');
  for (final (index, raw) in const LineSplitter().convert(text).indexed) {
    final parsed = _settingsCode(raw);
    if (parsed == null) return {...result, 'status': 'unresolved'};
    final code = parsed.trim();
    if (inPlugins) {
      if (code == '}') {
        inPlugins = false;
      } else if (literalId.firstMatch(code) case final match?) {
        declarations.add({
          'status': _applicationStatus(code.substring(match.end).trim()),
        });
      } else if ((_parenthesizedAlias.firstMatch(code) ??
              (groovy ? _groovyAlias.firstMatch(code) : null))
          case final match?) {
        final status = _applicationStatus(code.substring(match.end).trim());
        final catalog = status == 'unresolved' ? null : app.catalog;
        if (catalog == null) {
          unresolved = true;
          continue;
        }
        final resolved = catalog.resolve(match[1]!, pluginIds);
        if (resolved['status'] == 'other_plugin') continue;
        final evidence = {
          ...resolved,
          'line': index + 1,
          'sha256': file.input.sha256,
        };
        switch (resolved['status']) {
          case 'resolved':
            declarations.add({...evidence, 'status': status});
          case 'conflicting':
            declarations.add(evidence);
          default:
            unresolvedAlias ??= evidence;
            unresolved = true;
        }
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
    ...switch (declarations) {
      _ when inPlugins || depth != 0 => {'status': 'unresolved'},
      [final declaration] when !unresolved => declaration,
      [] when !unresolved => {'status': 'not_declared'},
      [] => unresolvedAlias ?? {'status': 'unresolved'},
      [_] => {'status': 'unresolved'},
      _ => {'status': 'conflicting'},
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

_AndroidInput _read(Project project, String relative, {bool digest = false}) {
  const maxBytes = 64 * 1024;
  try {
    final path = project.resolve(relative);
    final type = FileSystemEntity.typeSync(path, followLinks: false);
    if (type == FileSystemEntityType.notFound) {
      return (text: null, status: 'missing', sha256: null);
    }
    if (type != FileSystemEntityType.file) {
      return (text: null, status: 'blocked_path', sha256: null);
    }
    final input = File(path).openSync();
    try {
      final bytes = input.readSync(maxBytes + 1);
      return bytes.length > maxBytes
          ? (text: null, status: 'unresolved', sha256: null)
          : (
              text: utf8.decode(bytes),
              status: 'read',
              sha256: digest ? sha256.convert(bytes).toString() : null,
            );
    } on FormatException {
      return (text: null, status: 'unresolved', sha256: null);
    } finally {
      input.closeSync();
    }
  } on FormatException {
    return (text: null, status: 'blocked_path', sha256: null);
  } on FileSystemException {
    return (text: null, status: 'unreadable', sha256: null);
  }
}
