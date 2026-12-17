import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

import 'arb_message_syntax.dart';
import 'localization_usage.dart';
import 'project.dart';

/// Audits Flutter ARB catalogs without changing translations.
final class LocalizationService {
  LocalizationService(this.project);

  final Project project;

  static final _identifier = RegExp(r'^[a-zA-Z_$][a-zA-Z0-9_$]*$');
  static final _fileName = RegExp(r'\w+\.arb$');
  static const _maxConfigurationBytes = 64 * 1024;
  static const _maxDirectoryEntries = 1024;
  static const _maxTargets = 64;
  static const _maxCatalogBytes = 1024 * 1024;
  static const _maxReportedKeys = 128;
  static const _maxReportedKeyLength = 256;

  /// Reports missing message keys in a configured Flutter ARB project.
  /// Optionally reports likely untranslated values for review.
  Future<Map<String, Object?>> missing({bool includeUntranslated = false}) =>
      _inspectConfigured(
        _ConfiguredCheck.missing,
        includeUntranslated: includeUntranslated,
      );

  /// Reports repeated decoded JSON keys in configured Flutter ARB catalogs.
  /// Optionally groups keys with exactly equal, nonblank message values.
  Future<Map<String, Object?>> duplicates({bool includeValues = false}) =>
      _inspectConfigured(
        _ConfiguredCheck.duplicates,
        includeValues: includeValues,
      );

  /// Validates supported message syntax and source placeholder compatibility.
  Future<Map<String, Object?>> validate() =>
      _inspectConfigured(_ConfiguredCheck.validate);

  /// Reports advisory unused message candidates within exact Dart files.
  Future<Map<String, Object?>> unused(List<String> paths) async {
    final scope = localizationUsageScope(paths);
    final inventory = await _discover(includeTargets: false);
    final result = <String, Object?>{
      'scope': scope,
      'configuration': inventory?.configuration,
      'limitations': const [
        'Candidates reflect resolved generated accessor references in the selected Dart files.',
        'Usage outside the selected files, through indirect runtime dispatch or under another conditional configuration can remain unobserved.',
      ],
    };

    Map<String, Object?> unavailable(String kind) => {
      ...result,
      'status': 'review_required',
      'generated': null,
      'unused_candidate_count': null,
      'unused_candidates': const [],
      'gaps': [
        {'kind': kind},
      ],
    };

    if (inventory == null) {
      return unavailable('flutter_arb_configuration_not_detected');
    }
    final source = _inspectCatalog(
      inventory.source,
      duplicates: false,
      includeValues: false,
    );
    result['source'] = source.report;
    final catalog = source.catalog;
    if (catalog == null || catalog.messages.isEmpty) {
      return unavailable('source_catalog_unavailable');
    }
    if (_boolOption(inventory.options, 'synthetic-package')) {
      return unavailable('synthetic_package_scope_unsupported');
    }
    final outputDirectory = _configuredPath(
      inventory.options,
      'output-dir',
      inventory.configuration['arb_directory']!,
      allowRoot: true,
    );
    final outputFile = _configuredPath(
      inventory.options,
      'output-localization-file',
      'app_localizations.dart',
    );
    final className = inventory.options['output-class'] ?? 'AppLocalizations';
    if (!outputFile.endsWith('.dart') ||
        className is! String ||
        !_identifier.hasMatch(className)) {
      return unavailable('generated_accessor_configuration_unsupported');
    }
    return {
      ...result,
      ...await inspectLocalizationUsage(
        project,
        scope: scope,
        entrypoint: outputDirectory == '.'
            ? outputFile
            : '$outputDirectory/$outputFile',
        className: className,
        messageKeys: catalog.messages.keys.toSet(),
      ),
    };
  }

  Future<Map<String, Object?>> _inspectConfigured(
    _ConfiguredCheck check, {
    bool includeValues = false,
    bool includeUntranslated = false,
  }) async {
    final inventory = await _discover();
    if (inventory == null) {
      return {
        'status': 'review_required',
        'configuration': null,
        'targets': const [],
        'gaps': const [
          {'kind': 'flutter_arb_configuration_not_detected'},
        ],
        if (includeValues) 'duplicate_values': const {'status': 'partial'},
        if (includeUntranslated) 'untranslated': const {'status': 'partial'},
      };
    }

    final duplicates = check == _ConfiguredCheck.duplicates;
    final validates = check == _ConfiguredCheck.validate;
    final escaping =
        validates && _boolOption(inventory.options, 'use-escaping');
    final relaxed = validates && _boolOption(inventory.options, 'relax-syntax');
    final gaps = inventory.gaps;
    if (relaxed) gaps.add({'kind': 'relaxed_icu_syntax_unverified'});
    final source = _inspectCatalog(
      inventory.source,
      duplicates: duplicates,
      includeValues: includeValues,
    );
    if (!duplicates && source.catalog?.messages.isEmpty == true) {
      source.report['status'] = 'failed';
      source.report['reason'] = 'source_has_no_messages';
    }
    if (!duplicates && inventory.targets.isEmpty && gaps.isEmpty) {
      gaps.add({'kind': 'target_catalogs_missing'});
    }

    final sourceCatalog = source.catalog;
    final sourceMessages = source.report['status'] == 'passed'
        ? sourceCatalog?.messages
        : null;
    final sourceKeys = sourceMessages?.keys.toList() ?? <String>[];
    sourceKeys.sort();
    final sourceArguments = validates && !relaxed && sourceCatalog != null
        ? _validateMessages(sourceCatalog, source.report, useEscaping: escaping)
        : null;
    final targets = <Map<String, Object?>>[];
    for (final path in inventory.targets) {
      final target = _inspectCatalog(
        path,
        duplicates: duplicates,
        includeValues: includeValues,
      );
      var untranslatedCount = 0;
      final untranslated = <Map<String, String>>[];
      if (target.catalog case final catalog? when !duplicates) {
        if (sourceMessages == null) {
          target.report['status'] = 'review_required';
          target.report['reason'] = 'source_catalog_unavailable';
        } else {
          final missing = sourceKeys.where(
            (key) => !catalog.messages.containsKey(key),
          );
          final keys = _reportedKeys(missing);
          final missingCount = missing.length;
          if (includeUntranslated) {
            for (final key in sourceKeys) {
              final message = catalog.messages[key];
              if (message == null) continue;
              final reason = _untranslatedReason(sourceMessages[key]!, message);
              if (reason == null) continue;
              untranslatedCount++;
              if (untranslated.length < _maxReportedKeys &&
                  key.length <= _maxReportedKeyLength) {
                untranslated.add({'key': key, 'reason': reason});
              }
            }
          }
          target.report.addAll({
            'status': _status(missingCount, untranslatedCount),
            'missing_count': missingCount,
            'missing_keys': keys,
            if (missingCount > keys.length)
              'keys_omitted': missingCount - keys.length,
          });
        }
        if (validates && !relaxed) {
          _validateMessages(
            catalog,
            target.report,
            useEscaping: escaping,
            template: sourceCatalog,
            templateArguments: sourceArguments,
          );
        }
      }
      if (includeUntranslated) {
        final compared = sourceMessages != null && target.catalog != null;
        target.report['untranslated'] = {
          'status': compared ? 'complete' : 'partial',
          if (compared) ...{
            'candidate_count': untranslatedCount,
            'candidates': untranslated,
            if (untranslatedCount > untranslated.length)
              'candidates_omitted': untranslatedCount - untranslated.length,
          } else
            'reason': target.report['reason'],
        };
      }
      targets.add(target.report);
    }

    final reports = [source.report, ...targets];
    return {
      'status': reports.any((row) => row['status'] == 'failed')
          ? 'failed'
          : _status(
              0,
              gaps.length +
                  reports
                      .where((row) => row['status'] == 'review_required')
                      .length,
            ),
      'configuration': inventory.configuration,
      'source': source.report,
      'targets': targets,
      'gaps': gaps,
      if (includeValues)
        'duplicate_values': {
          'status':
              gaps.isEmpty &&
                  reports.every(
                    (row) =>
                        (row['duplicate_values'] as Map)['status'] ==
                        'complete',
                  )
              ? 'complete'
              : 'partial',
        },
      if (includeUntranslated)
        'untranslated': {
          'status':
              gaps.isEmpty &&
                  targets.every(
                    (row) =>
                        (row['untranslated'] as Map)['status'] == 'complete',
                  )
              ? 'complete'
              : 'partial',
          'limitation': 'Blank and source-identical messages are candidates for human review.',
        },
      if (validates)
        'message_validation': {
          'status': relaxed ? 'configuration_unsupported' : 'static_subset',
          'use_escaping': escaping,
        },
    };
  }

  static bool _boolOption(Map<String, dynamic> options, String key) {
    if (!options.containsKey(key)) return false;
    final value = options[key];
    if (value is! bool) throw FormatException('Expected a boolean for $key.');
    return value;
  }

  static _CatalogArguments _validateMessages(
    _Catalog catalog,
    Map<String, Object?> report, {
    required bool useEscaping,
    _Catalog? template,
    _CatalogArguments? templateArguments,
  }) {
    final arguments = <String, Map<String, Set<ArbArgumentRole>>>{};
    final findings = <Map<String, Object?>>[];
    var failures = 0;
    var pending = 0;
    var compared = 0;

    void record(
      String key,
      String kind, {
      bool review = false,
      Map<String, Object?> details = const {},
    }) {
      if (review) {
        pending++;
      } else {
        failures++;
      }
      if (findings.length < _maxReportedKeys &&
          key.length <= _maxReportedKeyLength) {
        findings.add({..._finding(kind, key, error: !review), ...details});
      }
    }

    for (final key in catalog.messages.keys.toList()..sort()) {
      final Map<String, Set<ArbArgumentRole>> message;
      try {
        message = readArbArguments(
          catalog.messages[key]!,
          useEscaping: useEscaping,
        );
      } on ArbSyntaxIssue catch (issue) {
        record(
          key,
          'icu_syntax',
          review: issue.pending,
          details: {'reason': issue.reason, 'offset': issue.offset},
        );
        continue;
      }
      arguments[key] = message;
      final declared = catalog.placeholders[key];
      final templateDeclared = template?.placeholders[key];
      final expected = templateArguments?[key];
      if (expected != null) {
        compared++;
        final missing = expected.keys.where(
          (name) => !message.containsKey(name),
        );
        final added = message.keys.where(
          (name) =>
              !expected.containsKey(name) &&
              !(templateDeclared?.containsKey(name) ?? false),
        );
        if (missing.isNotEmpty || added.isNotEmpty) {
          record(
            key,
            'placeholder_usage_changed',
            review: true,
            details: {
              'missing_count': missing.length,
              'missing_placeholders': _reportedKeys(missing.toList()..sort()),
              'added_count': added.length,
              'added_placeholders': _reportedKeys(added.toList()..sort()),
            },
          );
        }
      }
      for (final name in message.keys.toList()..sort()) {
        final typedRoles = _typedRoles(message[name])
            .union(_typedRoles(expected?[name]));
        final actualType = declared?[name]?['type'];
        final expectedType = templateDeclared?[name]?['type'];
        if (typedRoles.length > 1 ||
            (actualType != null &&
                expectedType != null &&
                actualType != expectedType) ||
            !_matchesDeclaredType(typedRoles, actualType ?? expectedType)) {
          record(
            key,
            'placeholder_type_conflict',
            details: {
              if (name.length <= _maxReportedKeyLength) 'placeholder': name,
            },
          );
        }
      }
    }

    final syntaxStatus = _status(failures, pending);
    if (report['status'] != 'failed' && syntaxStatus != 'passed') {
      report['status'] = syntaxStatus;
    }
    report['message_validation'] = {
      'status': syntaxStatus,
      'messages_parsed': arguments.length,
      if (template != null) 'placeholder_comparisons': compared,
      'errors': failures,
      'review_items': pending,
      'findings': findings,
      if (findings.length < failures + pending)
        'findings_omitted': failures + pending - findings.length,
    };
    return arguments;
  }

  static Set<ArbArgumentRole> _typedRoles(Set<ArbArgumentRole>? roles) => {
    if (roles != null)
      for (final role in roles)
        if (role != ArbArgumentRole.value) role,
  };

  static bool _matchesDeclaredType(Set<ArbArgumentRole> roles, String? type) =>
      type == null ||
      roles.every(
        (role) => switch (role) {
          ArbArgumentRole.plural => type == 'int' || type == 'num',
          ArbArgumentRole.select => type == 'String',
          ArbArgumentRole.dateTime => type == 'DateTime',
          ArbArgumentRole.value => true,
        },
      );

  Future<_ArbInventory?> _discover({bool includeTargets = true}) async {
    const configuration = 'l10n.yaml';
    final file = File(project.resolve(configuration));
    final type = FileSystemEntity.typeSync(file.path, followLinks: false);
    final Map<String, dynamic> options;
    final String configurationSource;
    if (type == FileSystemEntityType.notFound) {
      final manifest = File(project.resolve('pubspec.yaml'));
      if (FileSystemEntity.typeSync(manifest.path, followLinks: false) !=
          FileSystemEntityType.file) {
        return null;
      }
      final flutter = readYamlObject(
        manifest,
        boundExpandedText: true,
      )['flutter'];
      if (flutter is! Map || flutter['generate'] != true) return null;
      options = const {};
      configurationSource = 'pubspec.yaml#flutter.generate';
    } else {
      if (type != FileSystemEntityType.file) {
        throw const FormatException('Expected a regular l10n.yaml file.');
      }
      final text = _readText(file, configuration, _maxConfigurationBytes);
      final yaml = text.trim().isEmpty ? const {} : loadYaml(text);
      if (yaml is! Map) {
        throw const FormatException('Expected a mapping in l10n.yaml.');
      }
      options = normalizeProjectDocument(yaml, boundExpandedText: true);
      configurationSource = configuration;
    }

    final directory = _configuredPath(
      options,
      'arb-dir',
      'lib/l10n',
      allowRoot: true,
    );
    final template = _configuredPath(
      options,
      'template-arb-file',
      'app_en.arb',
    );
    if (!_fileName.hasMatch(template)) {
      throw const FormatException(
        'Expected an .arb file for template-arb-file.',
      );
    }
    String inDirectory(String name) =>
        directory == '.' ? name : '$directory/$name';
    final source = inDirectory(template);
    final report = {'source': configurationSource, 'arb_directory': directory};
    final gaps = <Map<String, String>>[];
    final targets = <String>[];
    if (!includeTargets) {
      return (
        configuration: report,
        options: options,
        source: source,
        targets: targets,
        gaps: gaps,
      );
    }
    project.resolve(source);
    final absolute = directory == '.'
        ? project.path
        : project.resolve(directory);
    if (FileSystemEntity.typeSync(absolute, followLinks: false) !=
        FileSystemEntityType.directory) {
      gaps.add({'kind': 'catalog_directory_unavailable', 'path': directory});
    } else {
      final entries = await Directory(absolute)
          .list(followLinks: false)
          .take(_maxDirectoryEntries + 1)
          .toList();
      if (entries.length > _maxDirectoryEntries) {
        gaps.add({'kind': 'directory_entry_limit', 'path': directory});
      } else {
        entries.sort((a, b) => a.path.compareTo(b.path));
        for (final entry in entries) {
          final name = p.basename(entry.path);
          if (!_fileName.hasMatch(name)) continue;
          final relative = inDirectory(name);
          if (relative == source) continue;
          if (relative.toLowerCase() == source.toLowerCase()) {
            gaps.add({
              'kind': 'template_catalog_case_mismatch',
              'path': relative,
            });
          } else if (entry is Link) {
            gaps.add({'kind': 'linked_catalog_skipped', 'path': relative});
          } else if (entry is File) {
            targets.add(relative);
          }
        }
        if (targets.length > _maxTargets) {
          targets.removeRange(_maxTargets, targets.length);
          gaps.add({'kind': 'target_catalog_limit', 'path': directory});
        }
      }
    }
    return (
      configuration: report,
      options: options,
      source: source,
      targets: targets,
      gaps: gaps,
    );
  }

  static String _configuredPath(
    Map<String, dynamic> options,
    String key,
    String fallback, {
    bool allowRoot = false,
  }) {
    if (!options.containsKey(key)) return fallback;
    final raw = options[key];
    if (raw is! String || raw.trim().isEmpty || raw.startsWith('/')) {
      throw FormatException('Expected a project-relative path for $key.');
    }
    final path = raw
        .split('/')
        .where((part) => part.isNotEmpty && part != '.')
        .join('/');
    if (path.isEmpty && allowRoot) return '.';
    validateRelativePath(path);
    return path;
  }

  Map<String, Object?> audit(String source, List<String> targets) {
    if (targets.isEmpty) {
      throw const FormatException('Supply at least one target ARB catalog.');
    }
    final unique = <String>{source.toLowerCase()};
    for (final path in targets) {
      if (!unique.add(path.toLowerCase())) {
        throw const FormatException(
          'Supply distinct source and target catalogs.',
        );
      }
    }

    final template = _read(source);
    if (template.messages.isEmpty) {
      throw const FormatException('The source ARB catalog has no messages.');
    }

    final catalogs = <Map<String, Object?>>[];
    var errors = 0;
    var warnings = 0;
    for (final path in targets) {
      final catalog = _read(path);
      final result = _compare(template, catalog);
      catalogs.add(result);
      for (final finding in result['findings'] as List<Map<String, Object?>>) {
        if (finding['severity'] == 'error') {
          errors++;
        } else {
          warnings++;
        }
      }
    }

    return {
      'status': _status(errors, warnings),
      'source': {
        'path': template.path,
        'locale': template.locale,
        'message_count': template.messages.length,
      },
      'targets': catalogs,
      'counts': {
        'targets': catalogs.length,
        'errors': errors,
        'warnings': warnings,
      },
      'limitations': const [
        'Blank and source-identical messages are candidates for human review.',
        'Obsolete keys here are absent from the source catalog. Usage is not scanned.',
        'Placeholder checks compare explicitly declared names, types and formats. '
            'Missing declarations, ICU message syntax and translation quality '
            'require separate verification.',
      ],
    };
  }

  _Catalog _read(String relative) {
    final document = _decode(_catalogFile(relative), relative);
    if (document.duplicateEntries != 0) {
      throw FormatException('Duplicate JSON object keys in $relative.');
    }
    return _parse(relative, document.data);
  }

  _CatalogInspection _inspectCatalog(
    String relative, {
    required bool duplicates,
    required bool includeValues,
  }) {
    _CatalogInspection unavailable(String reason, [String? message]) => (
      catalog: null,
      report: {
        'path': relative,
        'status': 'failed',
        'reason': reason,
        if (message != null) 'message': message,
        if (includeValues)
          'duplicate_values': _unavailableDuplicateValues(reason),
      },
    );

    try {
      final document = _decode(
        _catalogFile(relative),
        relative,
        maxBytes: _maxCatalogBytes,
      );
      if (document.duplicateEntries != 0) {
        final properties = duplicates
            ? _topLevelKeyCounts(document.text)
            : const <String, int>{};
        return (
          catalog: null,
          report: {
            'path': relative,
            'status': 'failed',
            'reason': 'duplicate_json_keys',
            'duplicate_entries': document.duplicateEntries,
            if (duplicates) ..._reportDuplicateKeys(document, properties),
            if (includeValues)
              'duplicate_values': _duplicateValuesWithRepeatedKeys(
                relative,
                document,
                properties,
              ),
          },
        );
      }
      final catalog = _parse(relative, document.data);
      return (
        catalog: catalog,
        report: {
          'path': relative,
          'status': 'passed',
          'locale': catalog.locale,
          'message_count': catalog.messages.length,
          if (duplicates) 'duplicate_entries': 0,
          if (duplicates) 'duplicate_keys': const [],
          if (includeValues)
            'duplicate_values': _reportDuplicateValues(catalog),
        },
      );
    } on FormatException catch (error) {
      return unavailable('invalid_catalog', error.message);
    } on FileSystemException {
      return unavailable('catalog_unreadable');
    } on StackOverflowError {
      return unavailable('catalog_structure_limit');
    }
  }

  File _catalogFile(String relative) {
    if (!relative.toLowerCase().endsWith('.arb')) {
      throw const FormatException('Specify a project-relative .arb catalog.');
    }
    final absolute = project.resolve(relative);
    if (FileSystemEntity.typeSync(absolute, followLinks: false) !=
        FileSystemEntityType.file) {
      throw FormatException('Expected a regular ARB file at $relative.');
    }
    return File(absolute);
  }

  static _Catalog _parse(String relative, Map<String, dynamic> data) {
    final locale = _optionalString(data['@@locale'], '@@locale in $relative');

    final messages = <String, String>{};
    final metadata = <String, Map<String, Map<String, String>>>{};
    for (final MapEntry(:key, :value) in data.entries) {
      if (!key.startsWith('@')) {
        if (!_identifier.hasMatch(key) || value is! String) {
          throw FormatException(
            'ARB messages must have identifier keys and string values in $relative.',
          );
        }
        messages[key] = value;
        continue;
      }
      if (key.startsWith('@@')) continue;

      final message = key.substring(1);
      if (!_identifier.hasMatch(message) ||
          value is! Map<String, dynamic> ||
          !data.containsKey(message)) {
        throw FormatException(
          'ARB message metadata must map to an existing message in $relative.',
        );
      }
      if (value.containsKey('placeholders')) {
        final declarations = value['placeholders'];
        if (declarations is! Map<String, dynamic>) {
          throw FormatException(
            'Placeholder declarations must be a mapping in $relative.',
          );
        }
        metadata[message] = {
          for (final entry in declarations.entries)
            entry.key: _placeholder(entry.key, entry.value, relative),
        };
      }
    }

    return _Catalog(relative, locale, messages, metadata);
  }

  static _CatalogDocument _decode(File file, String relative, {int? maxBytes}) {
    final text = _readText(file, relative, maxBytes);
    // The JSON reviver receives every parsed property, while each resulting
    // object keeps one entry per decoded key. Count losses as duplicate keys,
    // including escaped equivalents and duplicates in nested metadata.
    var lostProperties = 0;
    final Object? decoded;
    try {
      decoded = jsonDecode(
        text,
        reviver: (key, value) {
          if (key is String) lostProperties++;
          if (value is Map<String, dynamic>) lostProperties -= value.length;
          return value;
        },
      );
    } on FormatException {
      throw FormatException('Invalid JSON in $relative.');
    }
    if (decoded is! Map<String, dynamic>) {
      throw FormatException('Expected a JSON object in $relative.');
    }
    return (data: decoded, duplicateEntries: lostProperties, text: text);
  }

  static String _readText(File file, String relative, int? maxBytes) {
    final List<int> bytes;
    if (maxBytes == null) {
      bytes = file.readAsBytesSync();
    } else {
      final input = file.openSync();
      try {
        bytes = input.readSync(maxBytes + 1);
      } finally {
        input.closeSync();
      }
      if (bytes.length > maxBytes) {
        throw FormatException('Document exceeds the read limit at $relative.');
      }
    }
    try {
      return utf8.decode(bytes);
    } on FormatException {
      throw FormatException('Invalid UTF-8 in $relative.');
    }
  }

  static Map<String, Object?> _reportDuplicateKeys(
    _CatalogDocument document,
    Map<String, int> properties,
  ) {
    final repeated =
        properties.keys.where((key) => properties[key]! > 1).toList()..sort();
    var topLevelDuplicateEntries = 0;
    for (final key in repeated) {
      topLevelDuplicateEntries += properties[key]! - 1;
    }
    final keys = _reportedKeys(
      repeated.where((key) {
        final name = key.startsWith('@@')
            ? key.substring(2)
            : key.startsWith('@')
            ? key.substring(1)
            : key;
        return _identifier.stringMatch(name) == name;
      }),
    );
    return {
      'duplicate_keys': [
        for (final key in keys) {'key': key, 'occurrences': properties[key]},
      ],
      'nested_duplicate_entries':
          document.duplicateEntries - topLevelDuplicateEntries,
      if (repeated.length > keys.length)
        'keys_omitted': repeated.length - keys.length,
    };
  }

  static Map<String, Object?> _unavailableDuplicateValues(String reason) => {
    'status': 'partial',
    'reason': reason,
  };

  static Map<String, Object?> _duplicateValuesWithRepeatedKeys(
    String relative,
    _CatalogDocument document,
    Map<String, int> properties,
  ) {
    if (properties.entries.any(
      (entry) => entry.value > 1 && !entry.key.startsWith('@'),
    )) {
      return _unavailableDuplicateValues('duplicate_message_keys');
    }
    try {
      return _reportDuplicateValues(_parse(relative, document.data));
    } on FormatException {
      // Retain the duplicate-key findings even if metadata validation fails.
      return _unavailableDuplicateValues('invalid_catalog');
    }
  }

  static Map<String, Object?> _reportDuplicateValues(_Catalog catalog) {
    final byValue = <String, List<String>>{};
    for (final entry in catalog.messages.entries) {
      if (entry.value.trim().isEmpty) continue;
      byValue.putIfAbsent(entry.value, () => []).add(entry.key);
    }
    final duplicates = [
      for (final keys in byValue.values)
        if (keys.length > 1) keys..sort(),
    ]..sort((left, right) => left.first.compareTo(right.first));
    final groups = <Map<String, Object?>>[];
    var remainingKeys = _maxReportedKeys;
    for (final group in duplicates) {
      if (remainingKeys < 2) break;
      final keys = _reportedKeys(group).take(remainingKeys).toList();
      if (keys.length < 2) continue;
      remainingKeys -= keys.length;
      groups.add({
        'keys': keys,
        if (group.length > keys.length)
          'keys_omitted': group.length - keys.length,
      });
    }
    return {
      'status': 'complete',
      'group_count': duplicates.length,
      'groups': groups,
      if (duplicates.length > groups.length)
        'groups_omitted': duplicates.length - groups.length,
    };
  }

  /// Counts property names in an already validated JSON object. JSON decoding
  /// handles escapes in tokens and assures balanced arrays, objects and quotes.
  static Map<String, int> _topLevelKeyCounts(String text) {
    final counts = <String, int>{};
    var depth = 0;
    for (var index = 0; index < text.length; index++) {
      switch (text.codeUnitAt(index)) {
        case 0x7b || 0x5b: // { or [
          depth++;
        case 0x7d || 0x5d: // } or ]
          depth--;
        case 0x22: // A JSON string.
          final start = index;
          while (text.codeUnitAt(++index) != 0x22) {
            if (text.codeUnitAt(index) == 0x5c) index++;
          }
          if (depth != 1) continue;
          var next = index + 1;
          while (next < text.length && text.codeUnitAt(next) <= 0x20) {
            next++;
          }
          if (next < text.length && text.codeUnitAt(next) == 0x3a) {
            final key = jsonDecode(text.substring(start, index + 1)) as String;
            counts.update(key, (count) => count + 1, ifAbsent: () => 1);
          }
      }
    }
    return counts;
  }

  static List<String> _reportedKeys(Iterable<String> keys) => keys
      .where((key) => key.length <= _maxReportedKeyLength)
      .take(_maxReportedKeys)
      .toList();

  static Map<String, String> _placeholder(
    String name,
    Object? value,
    String relative,
  ) {
    if (!_identifier.hasMatch(name) || value is! Map<String, dynamic>) {
      throw FormatException(
        'Each ARB placeholder requires an identifier and metadata mapping in $relative.',
      );
    }
    return {
      for (final field in const ['type', 'format'])
        if (_optionalString(value[field], '$field in $relative')
            case final String attribute)
          field: attribute,
    };
  }

  static String? _optionalString(Object? value, String field) {
    if (value == null) return null;
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('$field must be a nonempty string when provided.');
    }
    return value;
  }

  static String? _untranslatedReason(String source, String target) {
    final text = target.trim();
    if (text.isEmpty) return 'blank';
    return text == source.trim() ? 'identical_to_source' : null;
  }

  static Map<String, Object?> _compare(_Catalog template, _Catalog catalog) {
    var missing = 0;
    var untranslated = 0;
    var obsolete = 0;
    var checked = 0;
    var unchecked = 0;
    var mismatches = 0;
    final findings = <Map<String, Object?>>[];
    for (final key in template.messages.keys.toList()..sort()) {
      final message = catalog.messages[key];
      if (message == null) {
        missing++;
        findings.add(_finding('missing_translation', key, error: true));
        continue;
      }
      final reason = _untranslatedReason(template.messages[key]!, message);
      if (reason != null) {
        untranslated++;
        findings.add({
          ..._finding('untranslated_candidate', key),
          'reason': reason,
        });
      }
      final sourceMetadata = template.placeholders[key];
      final targetMetadata = catalog.placeholders[key];
      if (sourceMetadata != null && targetMetadata != null) {
        checked++;
        final mismatch = _compareMetadata(key, sourceMetadata, targetMetadata);
        if (mismatch != null) {
          mismatches++;
          findings.add(mismatch);
        }
      } else if ((sourceMetadata?.isNotEmpty ?? false) ||
          (targetMetadata?.isNotEmpty ?? false)) {
        unchecked++;
      }
    }
    for (final key in catalog.messages.keys.toList()..sort()) {
      if (!template.messages.containsKey(key)) {
        obsolete++;
        findings.add(_finding('obsolete_key_candidate', key));
      }
    }

    return {
      'path': catalog.path,
      'locale': catalog.locale,
      'status': _status(missing + mismatches, untranslated + obsolete),
      'counts': {
        'messages': catalog.messages.length,
        'present': template.messages.length - missing,
        'missing': missing,
        'untranslated_candidates': untranslated,
        'obsolete_candidates': obsolete,
        'placeholder_metadata_checked': checked,
        'placeholder_metadata_unchecked': unchecked,
        'placeholder_metadata_mismatches': mismatches,
      },
      'findings': findings,
    };
  }

  static Map<String, Object?>? _compareMetadata(
    String key,
    Map<String, Map<String, String>> template,
    Map<String, Map<String, String>> translation,
  ) {
    final missing = template.keys.toSet().difference(translation.keys.toSet());
    final extra = translation.keys.toSet().difference(template.keys.toSet());
    final attributes = <Map<String, String>>[];
    for (final placeholder in template.keys.toList()..sort()) {
      final left = template[placeholder]!;
      final right = translation[placeholder];
      if (right == null) continue;
      for (final field in left.keys) {
        if (right.containsKey(field) && left[field] != right[field]) {
          attributes.add({'placeholder': placeholder, 'attribute': field});
        }
      }
    }

    if (missing.isEmpty && extra.isEmpty && attributes.isEmpty) return null;
    return {
      ..._finding('placeholder_metadata_mismatch', key, error: true),
      'missing_placeholders': missing.toList()..sort(),
      'extra_placeholders': extra.toList()..sort(),
      'attribute_mismatches': attributes,
    };
  }

  static Map<String, Object?> _finding(
    String kind,
    String key, {
    bool error = false,
  }) => {
    'kind': kind,
    'key': key,
    'severity': error ? 'error' : 'warning',
    'status': error ? 'failed' : 'review_required',
  };

  static String _status(int errors, int warnings) {
    if (errors > 0) return 'failed';
    if (warnings > 0) return 'review_required';
    return 'passed';
  }
}

typedef _ArbInventory = ({
  Map<String, String> configuration,
  Map<String, dynamic> options,
  String source,
  List<String> targets,
  List<Map<String, String>> gaps,
});

enum _ConfiguredCheck { missing, duplicates, validate }

typedef _CatalogArguments = Map<String, Map<String, Set<ArbArgumentRole>>>;

typedef _CatalogInspection = ({_Catalog? catalog, Map<String, Object?> report});

typedef _CatalogDocument = ({
  Map<String, dynamic> data,
  int duplicateEntries,
  String text,
});

final class _Catalog {
  const _Catalog(this.path, this.locale, this.messages, this.placeholders);

  final String path;
  final String? locale;
  final Map<String, String> messages;
  final Map<String, Map<String, Map<String, String>>> placeholders;
}
