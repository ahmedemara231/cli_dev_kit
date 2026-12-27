import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:analyzer/dart/ast/token.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

import 'arb_message_syntax.dart';
import 'localization_usage.dart';
import 'project.dart';

/// The configured Flutter ARB inputs could not be captured completely.
final class LocalizationGenerationIncomplete implements Exception {
  const LocalizationGenerationIncomplete();

  @override
  String toString() => 'The configured Flutter ARB inventory is incomplete.';
}

/// Audits localization catalogs and plans scoped Flutter ARB changes.
final class LocalizationService {
  LocalizationService(this.project);

  final Project project;

  static final _identifier = RegExp(r'^[a-zA-Z_$][a-zA-Z0-9_$]*$');
  static final _accessorName = RegExp(r'^[a-z$][a-zA-Z0-9_$]*$');
  static const _generatedMembers = {
    'delegate',
    'hashCode',
    'localeName',
    'localizationsDelegates',
    'noSuchMethod',
    'of',
    'runtimeType',
    'supportedLocales',
    'toString',
  };
  static final _fileName = RegExp(r'\w+\.arb$');
  static const _maxConfigurationBytes = 64 * 1024;
  static const _maxDirectoryEntries = 1024;
  static const _maxTargets = 64;
  static const _maxCatalogBytes = 1024 * 1024;
  static const _maxCatalogSetBytes = 8 * 1024 * 1024;
  static const _maxJsonDepth = 32;
  static const _maxExpandedKeyUnits = 8 * 1024 * 1024;
  static const _maxReportedKeys = 128;
  static const _maxReportedKeyLength = 256;

  /// Captures the complete bounded input set for a private Flutter generation.
  Future<
    ({
      Map<String, Object?> evidence,
      Map<String, Object?> projectedOptions,
      Map<String, List<int>> catalogs,
      String outputDirectory,
      String outputFile,
      List<String> outputNames,
    })
  >
  captureGeneration() async {
    final _ArbInventory? inventory;
    try {
      inventory = await _discover(requireExactCatalogs: true);
    } on FileSystemException {
      throw const LocalizationGenerationIncomplete();
    }
    if (inventory == null) throw const LocalizationGenerationIncomplete();
    final options = inventory.options;
    final arbDirectory = inventory.configuration['arb_directory']!;
    final outputDirectory = _configuredPath(
      options,
      'output-dir',
      arbDirectory,
      allowRoot: true,
    );
    final outputFile = _generationFileName(
      options['output-localization-file'] ?? 'app_localizations.dart',
      RegExp(r'^[a-z][a-z0-9_]*\.dart$'),
      'output-localization-file',
    );
    final template = _generationFileName(
      options['template-arb-file'] ?? 'app_en.arb',
      _baseLocaleArb,
      'template-arb-file',
    );
    final projectedOptions = _projectGenerationOptions(
      options,
      template,
      outputFile,
    );
    if (inventory.gaps.isNotEmpty) {
      throw const LocalizationGenerationIncomplete();
    }

    ({String path, List<int> bytes})? header;
    if (options.containsKey('header-file')) {
      if (options.containsKey('header')) {
        throw const FormatException('Configure either header or header-file.');
      }
      final relative = _configuredPath(options, 'header-file', '');
      final path = arbDirectory == '.' ? relative : '$arbDirectory/$relative';
      final bytes = _readGenerationHeader(path);
      // Flutter reads header-file as text relative to its ARB directory.
      projectedOptions['header'] = _utf8(bytes, path);
      header = (path: path, bytes: bytes);
    }

    const pubspec = 'pubspec.yaml';
    final pubspecBytes = inventory.configurationPath == pubspec
        ? inventory.configurationBytes
        : _readGenerationPubspec();
    final flutter = decodeProjectYamlObject(
      pubspecBytes,
      pubspec,
      boundExpandedText: true,
    )['flutter'];
    if (flutter is! Map || flutter['generate'] != true) {
      throw const FormatException(
        'Set flutter.generate to true in pubspec.yaml.',
      );
    }
    final catalogs = <String, List<int>>{};
    final sources = <Map<String, String>>[];
    final locales = <String>{};
    var remainingBytes = _maxCatalogSetBytes;
    for (final path in [inventory.source, ...inventory.targets]..sort()) {
      final filename = p.posix.basename(path);
      final locale = _generationLocaleArb.firstMatch(filename)?.group(1);
      if (locale == null) {
        throw const FormatException(
          'Flutter generation preview requires supported language, script or regional ARB filenames.',
        );
      }
      final captured = _captureGenerationArb(path, remainingBytes);
      if ((captured.locale != null && captured.locale != locale) ||
          !locales.add(locale)) {
        throw const FormatException(
          'Each Flutter ARB must have a distinct locale matching its filename.',
        );
      }
      if (path == inventory.source && !captured.hasMessages) {
        throw const LocalizationGenerationIncomplete();
      }
      remainingBytes -= captured.bytes.length;
      catalogs[filename] = captured.bytes;
      sources.add({'path': path, 'sha256': _digest(captured.bytes)});
    }
    // Flutter emits the regional subclasses in their language's Dart file.
    final languages = locales.map((locale) => locale.split('_').first).toSet();
    if (!locales.containsAll(languages)) {
      throw const FormatException(
        'Each script or regional ARB requires its base language catalog.',
      );
    }
    if (projectedOptions['preferred-supported-locales']
        case final List preferred
        when preferred.any((locale) => !locales.contains(locale))) {
      throw const FormatException(
        'Preferred locales must match captured locales.',
      );
    }
    final outputNames = [
      outputFile,
      for (final language in languages)
        '${p.posix.basenameWithoutExtension(outputFile)}_$language.dart',
    ]..sort();
    String? untranslatedReport;
    final configuredReport = options['untranslated-messages-file'];
    if (configuredReport != null && configuredReport != '') {
      final path = _configuredPath(options, 'untranslated-messages-file', '');
      project.resolve(path);
      final key = path.toLowerCase();
      if (key.endsWith('.arb') &&
          p.posix.dirname(key) == arbDirectory.toLowerCase()) {
        throw const FormatException(
          'The untranslated report cannot create an ARB catalog.',
        );
      }
      final generationPaths = [
        inventory.configurationPath,
        pubspec,
        for (final source in sources) source['path']!,
        if (header != null) header.path,
        for (final name in outputNames)
          outputDirectory == '.' ? name : '$outputDirectory/$name',
      ];
      if (generationPaths
          .map((path) => path.toLowerCase())
          .any(
            (path) =>
                path == key ||
                path.startsWith('$key/') ||
                key.startsWith('$path/'),
          )) {
        throw const FormatException(
          'The untranslated report overlaps a localization input or Dart output.',
        );
      }
      untranslatedReport = path;
    }
    return (
      evidence: {
        'configuration_path': inventory.configurationPath,
        'configuration_sha256': _digest(inventory.configurationBytes),
        'pubspec_sha256': _digest(pubspecBytes),
        'pubspec_line_ending': _utf8(pubspecBytes, pubspec).contains('\r\n')
            ? 'crlf'
            : 'lf',
        if (header != null) ...{
          'header_file': header.path,
          'header_file_sha256': _digest(header.bytes),
        },
        if (untranslatedReport != null)
          'untranslated_report_file': untranslatedReport,
        'source_path': inventory.source,
        'catalogs': sources,
        'locales': locales.toList()..sort(),
      },
      projectedOptions: projectedOptions,
      catalogs: catalogs,
      outputDirectory: outputDirectory,
      outputFile: outputFile,
      outputNames: outputNames,
    );
  }

  /// Re-read the exact inputs at the synchronous native replacement boundary.
  /// Full directory inventory is checked separately before and after the edit.
  void verifyGenerationInputs(Map<String, Object?> evidence) {
    const changed = FormatException(
      'Localization inputs changed during refresh.',
    );
    final config = _discoverSource();
    if (config == null ||
        config.configurationPath != evidence['configuration_path'] ||
        _digest(config.configurationBytes) !=
            evidence['configuration_sha256'] ||
        _digest(_readGenerationPubspec()) != evidence['pubspec_sha256']) {
      throw changed;
    }
    if (evidence['header_file'] case final String path
        when _digest(_readGenerationHeader(path)) !=
            evidence['header_file_sha256']) {
      throw changed;
    }
    var remaining = _maxCatalogSetBytes;
    for (final entry in evidence['catalogs'] as List<Map<String, String>>) {
      final path = entry['path']!;
      final bytes = _readBytes(
        _catalogFile(path),
        path,
        remaining < _maxCatalogBytes ? remaining : _maxCatalogBytes,
      );
      if (_digest(bytes) != entry['sha256']) throw changed;
      remaining -= bytes.length;
    }
  }

  // Flutter 3.50.1 gen-l10n recognizes fil and gsw in addition to two-letter languages.
  static const _flutterLanguageCode = r'(?:[a-z]{2}|fil|gsw)';
  static final _generationLocaleArb = RegExp(
    r'^(?:[A-Za-z][A-Za-z0-9]{2,}_)?'
    '($_flutterLanguageCode'
    r'(?:_[A-Z][a-z]{3})?(?:_[A-Z]{2})?)\.arb$',
  );
  static final _baseLocaleArb = RegExp(
    r'^(?:[A-Za-z][A-Za-z0-9]{2,}_)?'
    '($_flutterLanguageCode)'
    r'\.arb$',
  );

  static String _generationFileName(
    Object? value,
    RegExp pattern,
    String option,
  ) {
    if (value is! String || !pattern.hasMatch(value)) {
      throw FormatException('Unsupported generation filename for $option.');
    }
    validateRelativePath(value);
    return value;
  }

  static Map<String, Object?> _projectGenerationOptions(
    Map<String, dynamic> options,
    String template,
    String outputFile,
  ) {
    final result = <String, Object?>{
      'arb-dir': 'lib/input',
      'output-dir': 'lib/generated',
      'template-arb-file': template,
      'output-localization-file': outputFile,
    };
    for (final MapEntry(key: option, value: value) in options.entries) {
      switch (option) {
        case 'arb-dir' ||
            'output-dir' ||
            'template-arb-file' ||
            'output-localization-file' ||
            'header-file' ||
            'untranslated-messages-file':
          break;
        case 'header' when value is String:
        case 'output-class'
            when value is String &&
                RegExp(r'^[A-Z][A-Za-z0-9_]*$').hasMatch(value):
        case 'preferred-supported-locales'
            when value is List && value.every((locale) => locale is String):
          result[option] = value;
        case 'format' ||
                'nullable-getter' ||
                'required-resource-attributes' ||
                'suppress-warnings' ||
                'use-deferred-loading' ||
                'use-escaping' ||
                'use-named-parameters'
            when value is bool:
          result[option] = value;
        case 'relax-syntax' || 'synthetic-package' when value == false:
          result[option] = value;
        default:
          throw const FormatException(
            'Unsupported option in l10n.yaml for isolated generation.',
          );
      }
    }
    return result;
  }

  List<int> _readGenerationPubspec() {
    const pubspec = 'pubspec.yaml';
    final manifest = File(project.resolve(pubspec));
    if (FileSystemEntity.typeSync(manifest.path, followLinks: false) !=
        FileSystemEntityType.file) {
      throw const LocalizationGenerationIncomplete();
    }
    try {
      return _readBytes(manifest, pubspec, maxProjectDocumentBytes);
    } on FileSystemException {
      throw const LocalizationGenerationIncomplete();
    }
  }

  List<int> _readGenerationHeader(String path) {
    final file = File(project.resolve(path));
    if (FileSystemEntity.typeSync(file.path, followLinks: false) !=
        FileSystemEntityType.file) {
      throw const FormatException('Expected a regular Flutter header file.');
    }
    return _readBytes(file, path, _maxConfigurationBytes);
  }

  ({List<int> bytes, String? locale, bool hasMessages}) _captureGenerationArb(
    String path,
    int remainingBytes,
  ) {
    try {
      final bytes = _readBytes(
        _catalogFile(path),
        path,
        remainingBytes < _maxCatalogBytes ? remainingBytes : _maxCatalogBytes,
      );
      final parsed = _parse(path, _decodeAddDocument(bytes, path));
      return (
        bytes: bytes,
        locale: parsed.locale,
        hasMessages: parsed.messages.isNotEmpty,
      );
    } on FormatException {
      throw const LocalizationGenerationIncomplete();
    } on FileSystemException {
      throw const LocalizationGenerationIncomplete();
    }
  }

  /// Builds a reviewable ARB draft from one resolved Flutter string.
  Future<({String text, Map<String, Object?> evidence})> prepareExtraction(
    String key,
    String path,
    int line,
    int column,
  ) async {
    final source = _captureAdditionSource(key);
    final literal = await captureFlutterLiteral(project, path, line, column);
    final placeholders = <String, Map<String, String>>{};
    final message = StringBuffer();
    final textRun = StringBuffer();
    final escaping = _boolOption(source.options, 'use-escaping');
    void writeTextRun() {
      message.write(_extractionText(textRun.toString(), useEscaping: escaping));
      textRun.clear();
    }

    for (final part in literal.parts) {
      if (part.placeholder case final name?) {
        writeTextRun();
        placeholders[name] = const {'type': 'String'};
        message.write('{$name}');
      } else {
        textRun.write(part.text);
      }
    }
    writeTextRun();
    final value = message.toString();
    _validateAddedMessage(value, placeholders, useEscaping: escaping);
    final names = placeholders.keys.toList()..sort();
    final draft = {
      key: value,
      if (names.isNotEmpty ||
          _boolOption(source.options, 'required-resource-attributes'))
        '@$key': {
          if (names.isNotEmpty)
            'placeholders': {
              for (final name in names) name: placeholders[name],
            },
        },
    };
    final text = '${const JsonEncoder.withIndent('  ').convert(draft)}\n';
    final bytes = utf8.encode(text);
    if (bytes.length > _maxCatalogBytes) {
      throw const FormatException('The ARB draft exceeds the read limit.');
    }
    return (
      text: text,
      evidence: {
        'key': key,
        'path': path,
        'line': line,
        'column': column,
        'source_sha256': literal.sourceSha256,
        'configuration_path': source.configurationPath,
        'configuration_sha256': source.configurationDigest,
        'catalog_path': source.path,
        'catalog_sha256': _digest(source.bytes),
        'candidate_sha256': _digest(bytes),
        'placeholders': names,
      },
    );
  }

  static final _literalBrace = RegExp(r'[{}]');

  static String _extractionText(String text, {required bool useEscaping}) {
    final brace = text.indexOf(_literalBrace);
    if (brace < 0) return useEscaping ? text.replaceAll("'", "''") : text;
    if (!useEscaping) {
      throw const FormatException(
        'Literal braces require a manually reviewed ARB candidate.',
      );
    }

    // Flutter inserts an apostrophe when a quoted token starts immediately
    // after another quote. Start this token at a nonquote boundary.
    var start = brace;
    while (start > 0 &&
        (text[start] == "'" ||
            text[start - 1] == "'" ||
            _splitsSurrogatePair(text, start))) {
      start--;
    }
    if (text[start] == "'") {
      throw const FormatException(
        'The literal begins with an ambiguous escaped quote and brace sequence.',
      );
    }
    final prefix = text.substring(0, start).replaceAll("'", "''");
    final quoted = text.substring(start).replaceAll("'", "''");
    return "$prefix'$quoted'";
  }

  static bool _splitsSurrogatePair(String text, int offset) {
    final before = text.codeUnitAt(offset - 1);
    final after = text.codeUnitAt(offset);
    return before >= 0xD800 &&
        before <= 0xDBFF &&
        after >= 0xDC00 &&
        after <= 0xDFFF;
  }

  /// Lists translation work without writing incomplete values into a live ARB.
  Future<({String text, Map<String, Object?> evidence})>
  prepareUntranslatedDraft(String targetPath) async {
    final _ArbInventory? inventory;
    try {
      inventory = await _discover(requireExactCatalogs: true);
    } on LocalizationGenerationIncomplete {
      throw const FormatException('Incomplete ARB catalog inventory.');
    }
    if (inventory == null ||
        inventory.gaps.isNotEmpty ||
        !inventory.targets.contains(targetPath)) {
      throw const FormatException('Select an existing configured target ARB.');
    }
    if (_boolOption(inventory.options, 'relax-syntax')) {
      throw const FormatException('Drafts require strict ARB syntax.');
    }
    final escaping = _boolOption(inventory.options, 'use-escaping');
    final sourcePath = inventory.source;
    final sourceBytes = _readBytes(
      _catalogFile(sourcePath),
      sourcePath,
      _maxCatalogBytes,
    );
    final targetBytes = _readBytes(
      _catalogFile(targetPath),
      targetPath,
      _maxCatalogBytes,
    );
    final source = _parse(
      sourcePath,
      _decodeAddDocument(sourceBytes, sourcePath),
    );
    final target = _parse(
      targetPath,
      _decodeAddDocument(targetBytes, targetPath),
    );
    final locale = target.locale;
    if (locale != null &&
        !RegExp(r'^[a-zA-Z]{2,8}(?:[-_][a-zA-Z0-9]{1,8}){0,3}$')
            .hasMatch(locale)) {
      throw const FormatException('Unsupported target locale identifier.');
    }
    final entries = <Map<String, Object?>>[];
    var remaining = _maxCatalogBytes;
    for (final key in source.messages.keys.toList()..sort()) {
      final translation = target.messages[key];
      if (translation != null && translation.trim().isNotEmpty) continue;
      final placeholders = _sourcePlaceholders(source, key, escaping);
      final entry = {
        'key': key,
        'status': 'untranslated',
        'reason': translation == null ? 'missing' : 'blank',
        'value': null,
        'placeholders': [
          for (final MapEntry(key: name, value: placeholder)
              in placeholders.entries)
            {
              'name': name,
              'type': placeholder.type,
              'roles': placeholder.roles.map((role) => role.name).toList()
                ..sort(),
            },
        ],
      };
      remaining -= utf8.encode(jsonEncode(entry)).length;
      if (remaining < 0) {
        throw const FormatException(
          'The untranslated draft exceeds the size limit.',
        );
      }
      entries.add(entry);
    }
    final draft = {
      'schema_version': 1,
      'scope': 'untranslated_arb_draft',
      'source_path': sourcePath,
      'target_path': targetPath,
      if (locale != null) 'target_locale': locale,
      'entries': entries,
    };
    final text = '${const JsonEncoder.withIndent('  ').convert(draft)}\n';
    final bytes = utf8.encode(text);
    if (bytes.length > _maxCatalogBytes) {
      throw const FormatException(
        'The untranslated draft exceeds the size limit.',
      );
    }
    return (
      text: text,
      evidence: {
        'scope': draft['scope'],
        'source_path': sourcePath,
        'source_sha256': _digest(sourceBytes),
        'target_path': targetPath,
        'target_sha256': _digest(targetBytes),
        'configuration_path': inventory.configurationPath,
        'configuration_sha256': _digest(inventory.configurationBytes),
        'entry_count': entries.length,
        'candidate_sha256': _digest(bytes),
      },
    );
  }

  static Map<String, ({String? type, Set<ArbArgumentRole> roles})>
  _sourcePlaceholders(_Catalog source, String key, bool escaping) {
    final Map<String, Set<ArbArgumentRole>> used;
    try {
      used = readArbArguments(source.messages[key]!, useEscaping: escaping);
    } on ArbSyntaxIssue catch (issue) {
      throw FormatException(
        'Cannot draft ARB placeholders at offset ${issue.offset}: ${issue.reason}.',
      );
    }
    final declared = source.placeholders[key];
    if (declared != null &&
        declared.keys.any((name) => !used.containsKey(name))) {
      throw const FormatException(
        'Unused placeholder declaration in the source message.',
      );
    }
    final placeholders =
        <String, ({String? type, Set<ArbArgumentRole> roles})>{};
    for (final name in used.keys.toList()..sort()) {
      final roles = _typedRoles(used[name]);
      final type = declared?[name]?['type'];
      if (roles.length > 1 ||
          (type != null &&
              !const {
                'Object',
                'String',
                'int',
                'num',
                'double',
                'DateTime',
              }.contains(type)) ||
          !_matchesDeclaredType(roles, type)) {
        throw const FormatException(
          'Unsupported ARB placeholder type or role.',
        );
      }
      placeholders[name] = (type: type, roles: used[name]!);
    }
    return placeholders;
  }

  /// Reviews a supplied translation for a single missing or blank ARB entry.
  Future<
    ({
      Map<String, Object?> evidence,
      List<int> originalBytes,
      List<int> replacementBytes,
    })
  >
  reviewTranslation(String targetPath, String key, String candidatePath) async {
    _requirePublicKey(key);
    final _ArbInventory? inventory;
    try {
      inventory = await _discover(requireExactCatalogs: true);
    } on LocalizationGenerationIncomplete {
      throw const FormatException('Incomplete ARB catalog inventory.');
    }
    if (inventory == null ||
        inventory.gaps.isNotEmpty ||
        !inventory.targets.contains(targetPath)) {
      throw const FormatException('Select an exact configured target ARB.');
    }
    if (_boolOption(inventory.options, 'relax-syntax')) {
      throw const FormatException(
        'Translation review requires strict ARB syntax.',
      );
    }
    final escaping = _boolOption(inventory.options, 'use-escaping');
    final sourcePath = inventory.source;
    final sourceBytes = _readBytes(
      _catalogFile(sourcePath),
      sourcePath,
      _maxCatalogBytes,
    );
    final targetBytes = _readBytes(
      _catalogFile(targetPath),
      targetPath,
      _maxCatalogBytes,
    );
    final source = _parse(
      sourcePath,
      _decodeAddDocument(sourceBytes, sourcePath),
    );
    final targetDocument = _decodeAddDocument(targetBytes, targetPath);
    final target = _parse(targetPath, targetDocument);
    final sourceLocale = _generationLocaleArb
        .firstMatch(p.posix.basename(sourcePath))
        ?.group(1);
    final targetLocale = _generationLocaleArb
        .firstMatch(p.posix.basename(targetPath))
        ?.group(1);
    if (sourceLocale == null ||
        targetLocale == null ||
        sourceLocale == targetLocale ||
        (source.locale != null && source.locale != sourceLocale) ||
        (target.locale != null && target.locale != targetLocale)) {
      throw const FormatException(
        'Source and target ARBs must have distinct locales matching their filenames.',
      );
    }
    final sourceMessage = source.messages[key];
    if (sourceMessage == null) {
      throw const FormatException('The configured source ARB has no such key.');
    }
    final current = target.messages[key];
    if (current != null && current.trim().isNotEmpty) {
      throw const FormatException(
        'The target ARB already has a nonblank value.',
      );
    }
    final metadata = target.placeholders[key];
    if (metadata != null &&
        _compareMetadata(key, source.placeholders[key] ?? const {}, metadata) !=
            null) {
      throw const FormatException(
        'The target ARB has conflicting placeholder metadata.',
      );
    }

    final candidateBytes = _readArbCandidate(
      candidatePath,
      subject: 'translation',
    );
    final draft = _decodeAddDocument(
      candidateBytes,
      'the ARB translation candidate',
    );
    final value = draft[key];
    if (draft.length != 1 || value is! String || value.trim().isEmpty) {
      throw const FormatException(
        'Supply only the selected message key with a nonblank translation string.',
      );
    }
    final placeholders = _sourcePlaceholders(source, key, escaping);
    final Map<String, Set<ArbArgumentRole>> used;
    try {
      used = readArbArguments(value, useEscaping: escaping);
    } on ArbSyntaxIssue catch (issue) {
      throw FormatException(
        'Unsupported or invalid ARB translation syntax at offset ${issue.offset}: ${issue.reason}.',
      );
    }
    if (used.length != placeholders.length ||
        placeholders.entries.any((placeholder) {
          final roles = used[placeholder.key];
          if (roles == null) return true;
          final expected = _typedRoles(placeholder.value.roles);
          final actual = _typedRoles(roles);
          return actual.length != expected.length ||
              !actual.containsAll(expected);
        })) {
      throw const FormatException(
        'The translation must preserve source placeholder names and roles.',
      );
    }

    final replacement = current == null
        ? _insertProperties(targetBytes, {
            key: value,
          }, hasProperties: targetDocument.isNotEmpty)
        : _replaceArbString(
            targetBytes,
            _utf8(targetBytes, targetPath),
            key,
            value,
          );
    if (replacement.length > _maxCatalogBytes) {
      throw const FormatException(
        'The replacement ARB exceeds the read limit.',
      );
    }
    return (
      evidence: {
        'scope': 'reviewed_arb_translation',
        'key': key,
        'source_path': sourcePath,
        'source_sha256': _digest(sourceBytes),
        'target_path': targetPath,
        'target_sha256': _digest(targetBytes),
        'target_locale': targetLocale,
        'target_state': current == null ? 'missing' : 'blank',
        'configuration_path': inventory.configurationPath,
        'configuration_sha256': _digest(inventory.configurationBytes),
        'candidate_path': candidatePath,
        'candidate_sha256': _digest(candidateBytes),
        'replacement_sha256': _digest(replacement),
        'placeholders': placeholders.keys.toList(),
        'identical_to_source': sourceMessage.trim() == value.trim(),
      },
      originalBytes: targetBytes,
      replacementBytes: replacement,
    );
  }

  /// Checks exact inputs again at the synchronous native replacement boundary.
  void verifyTranslationInputs(Map<String, Object?> evidence) {
    const changed = FormatException('Translation inputs changed during apply.');
    final config = _discoverSource();
    if (config == null ||
        config.configurationPath != evidence['configuration_path'] ||
        _digest(config.configurationBytes) !=
            evidence['configuration_sha256'] ||
        config.source != evidence['source_path']) {
      throw changed;
    }
    for (final role in ['source', 'target']) {
      final path = evidence['${role}_path'] as String;
      final bytes = _readBytes(_catalogFile(path), path, _maxCatalogBytes);
      if (_digest(bytes) != evidence['${role}_sha256']) throw changed;
    }
    final candidate = _readArbCandidate(
      evidence['candidate_path'] as String,
      subject: 'translation',
    );
    if (_digest(candidate) != evidence['candidate_sha256']) throw changed;
  }

  /// Captures an exact candidate and prepares a source-only insertion.
  ({
    String sourcePath,
    List<int> baselineBytes,
    List<int> replacementBytes,
    Map<String, Object?> evidence,
  })
  previewAdd(String key, String candidate) {
    final source = _captureAdditionSource(key);
    final options = source.options;

    final candidateBytes = _readArbCandidate(candidate);
    const candidateLabel = 'the ARB addition candidate';
    final draft = _decodeAddDocument(candidateBytes, candidateLabel);
    final metadataKey = '@$key';
    if (!draft.containsKey(key) ||
        draft.keys.any((name) => name != key && name != metadataKey)) {
      throw const FormatException(
        'The ARB addition candidate must contain only the selected message and its optional metadata.',
      );
    }
    if (_boolOption(options, 'required-resource-attributes') &&
        !draft.containsKey(metadataKey)) {
      throw const FormatException(
        'The configured Flutter generator requires message metadata.',
      );
    }
    final parsed = _parse(candidateLabel, draft);
    final metadata = draft[metadataKey] as Map<String, dynamic>?;
    if (metadata?['description'] case final description?
        when description is! String) {
      throw const FormatException('Expected an ARB description string.');
    }
    _validateAddedMessage(
      parsed.messages[key]!,
      parsed.placeholders[key] ?? const {},
      useEscaping: _boolOption(options, 'use-escaping'),
    );

    final replacementBytes = _insertProperties(source.bytes, {
      key: draft[key],
      if (draft.containsKey(metadataKey)) metadataKey: metadata,
    }, hasProperties: source.hasProperties);
    if (replacementBytes.length > _maxCatalogBytes) {
      throw const FormatException(
        'The replacement ARB exceeds the read limit.',
      );
    }
    return (
      sourcePath: source.path,
      baselineBytes: source.bytes,
      replacementBytes: replacementBytes,
      evidence: {
        'key': key,
        'path': source.path,
        'configuration_path': source.configurationPath,
        'configuration_sha256': source.configurationDigest,
        'baseline_sha256': _digest(source.bytes),
        'candidate_sha256': _digest(candidateBytes),
        'replacement_sha256': _digest(replacementBytes),
      },
    );
  }

  ({
    String path,
    String configurationPath,
    String configurationDigest,
    Map<String, dynamic> options,
    List<int> bytes,
    bool hasProperties,
  })
  _captureAdditionSource(String key) {
    _requirePublicKey(key);
    final configured = _discoverSource();
    if (configured == null) {
      throw const FormatException('Flutter ARB configuration was not found.');
    }
    final options = configured.options;
    if (_boolOption(options, 'relax-syntax')) {
      throw const FormatException('Relaxed ARB syntax is unsupported here.');
    }
    final source = configured.source;
    final bytes = _readBytes(_catalogFile(source), source, _maxCatalogBytes);
    final baseline = _decodeAddDocument(bytes, source);
    _parse(source, baseline);
    if (baseline.containsKey(key)) {
      throw const FormatException('The source ARB already contains this key.');
    }
    return (
      path: source,
      configurationPath: configured.configurationPath,
      configurationDigest: _digest(configured.configurationBytes),
      options: options,
      bytes: bytes,
      hasProperties: baseline.isNotEmpty,
    );
  }

  static void _requirePublicKey(String key) {
    if (key.length > _maxReportedKeyLength ||
        !_accessorName.hasMatch(key) ||
        (Keyword.keywords[key]?.isReservedWord ?? false) ||
        _generatedMembers.contains(key)) {
      throw const FormatException('Expected a public Flutter ARB message key.');
    }
  }

  static String _digest(List<int> bytes) => sha256.convert(bytes).toString();

  List<int> _readArbCandidate(String candidate, {String subject = 'addition'}) {
    final label = 'the ARB $subject candidate';
    try {
      if (p.posix.extension(candidate).toLowerCase() != '.json') {
        throw const FormatException();
      }
      final file = File(project.resolve(candidate));
      if (FileSystemEntity.typeSync(file.path, followLinks: false) !=
          FileSystemEntityType.file) {
        throw const FormatException();
      }
      return _readBytes(file, label, _maxCatalogBytes);
    } on FormatException {
      throw FormatException(
        'Expected a bounded regular project-local JSON $subject candidate.',
      );
    } on FileSystemException {
      throw FormatException('Could not read $label.');
    }
  }

  static Map<String, dynamic> _decodeAddDocument(
    List<int> bytes,
    String label,
  ) {
    final document = _decodeCatalogBytes(bytes, label);
    if (document.duplicateEntries != 0) {
      throw FormatException('Duplicate JSON object keys in $label.');
    }
    return document.data;
  }

  static _CatalogDocument _decodeCatalogBytes(List<int> bytes, String label) {
    try {
      return _decodeText(_utf8(bytes, label), label);
    } on StackOverflowError {
      throw FormatException('Document exceeds the structure limit in $label.');
    }
  }

  static void _validateAddedMessage(
    String message,
    Map<String, Map<String, String>> declared, {
    required bool useEscaping,
  }) {
    final Map<String, Set<ArbArgumentRole>> used;
    try {
      used = readArbArguments(message, useEscaping: useEscaping);
    } on ArbSyntaxIssue catch (issue) {
      throw FormatException(
        'Unsupported or invalid ARB message syntax at offset ${issue.offset}: ${issue.reason}.',
      );
    }
    if (used.length != declared.length ||
        used.keys.any((name) => !declared.containsKey(name))) {
      throw const FormatException(
        'Declare exactly the placeholders used by the new ARB message.',
      );
    }
    for (final name in used.keys) {
      if (Keyword.keywords[name]?.isReservedWord ?? false) {
        throw const FormatException('A placeholder uses a reserved Dart name.');
      }
      final roles = _typedRoles(used[name]);
      if (roles.length > 1 ||
          !_matchesDeclaredType(roles, declared[name]?['type'])) {
        throw const FormatException(
          'An ARB placeholder type conflicts with its message role.',
        );
      }
    }
  }

  static List<int> _insertProperties(
    List<int> original,
    Map<String, Object?> properties, {
    required bool hasProperties,
  }) {
    bool whitespace(int byte) =>
        byte == 32 || byte == 9 || byte == 10 || byte == 13;
    // The duplicate-aware decoder already established a valid JSON object.
    var close = original.length - 1;
    while (whitespace(original[close])) {
      close--;
    }
    var insertAt = close;
    while (whitespace(original[insertAt - 1])) {
      insertAt--;
    }
    final lineFeed = original.indexOf(10, insertAt);
    final multiline = lineFeed >= 0 && lineFeed < close;
    final encoded = multiline
        ? const JsonEncoder.withIndent('  ').convert(properties)
        : jsonEncode(properties);
    final body = multiline
        ? encoded
              .substring(1, encoded.length - 2)
              .replaceAll(
                '\n',
                lineFeed > 0 && original[lineFeed - 1] == 13 ? '\r\n' : '\n',
              )
        : encoded.substring(1, encoded.length - 1);
    final delimiter = hasProperties ? (multiline ? ',' : ', ') : '';
    return [
      ...original.take(insertAt),
      ...utf8.encode('$delimiter$body'),
      ...original.skip(insertAt),
    ];
  }

  static List<int> _replaceArbString(
    List<int> original,
    String text,
    String key,
    String value,
  ) {
    for (final property in _topLevelProperties(text)) {
      if (property.name != key) continue;
      final start = property.valueStart;
      final end = _jsonStringEnd(text, start);
      // Offset from the suffix so a UTF-8 BOM remains part of the original prefix.
      final beginByte =
          original.length - utf8.encode(text.substring(start)).length;
      final endByte =
          beginByte + utf8.encode(text.substring(start, end)).length;
      return [
        ...original.take(beginByte),
        ...utf8.encode(jsonEncode(value)),
        ...original.skip(endByte),
      ];
    }
    throw const FormatException(
      'The original translation string could not be located.',
    );
  }

  /// Reports missing message keys in a configured Flutter ARB project.
  /// Optionally reports likely untranslated values for review.
  Future<Map<String, Object?>> missing({
    bool includeUntranslated = false,
    bool includeInherited = false,
  }) => _inspectConfigured(
    _ConfiguredCheck.missing,
    includeUntranslated: includeUntranslated,
    includeInherited: includeInherited,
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
    bool includeInherited = false,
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
        if (includeInherited) 'inheritance': const {'status': 'partial'},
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
    final presence = <String, Uint8List>{};
    final localeByPath = <String, String>{};
    bool reliable = sourceMessages != null && gaps.isEmpty;
    void record(_Catalog? catalog) {
      if (!reliable) return;
      final locale = catalog == null
          ? null
          : _generationLocaleArb
                .firstMatch(p.posix.basename(catalog.path))
                ?.group(1);
      if (catalog == null ||
          locale == null ||
          (catalog.locale != null && catalog.locale != locale) ||
          presence.containsKey(locale) ||
          (catalog.path == inventory.source && locale.contains('_'))) {
        reliable = false;
        return;
      }
      final flags = Uint8List(sourceKeys.length);
      for (var i = 0; i < sourceKeys.length; i++) {
        final value = catalog.messages[sourceKeys[i]];
        if (value != null) flags[i] = value.trim().isEmpty ? _blank : _nonblank;
      }
      presence[locale] = flags;
      localeByPath[catalog.path] = locale;
    }

    if (includeInherited) record(sourceCatalog);
    final targets = <Map<String, Object?>>[];
    for (final path in inventory.targets) {
      final target = _inspectCatalog(
        path,
        duplicates: duplicates,
        includeValues: includeValues,
      );
      if (includeInherited) record(target.catalog);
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

    final inventoryComplete = gaps.isEmpty;
    if (includeInherited) {
      reliable =
          reliable &&
          presence.keys.every(
            (locale) => presence.containsKey(locale.split('_').first),
          );
      if (!reliable) gaps.add({'kind': 'inheritance_inventory_incomplete'});
      for (final report in targets) {
        report['inheritance'] = reliable
            ? _inheritedKeys(
                localeByPath[report['path']]!,
                presence,
                sourceKeys,
              )
            : const {'status': 'partial'};
      }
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
      if (includeInherited)
        'inheritance': {
          'status': reliable ? 'complete' : 'partial',
          'limitation': 'Catalog presence only. Inheritance neither verifies translation quality nor clears direct key gaps.',
        },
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
              inventoryComplete &&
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

  // Keep compact presence flags, never the full target messages across locales.
  // A blank value still defines an override and blocks a more distant parent.
  static const _absent = 0;
  static const _blank = 1;
  static const _nonblank = 2;

  static Map<String, Object?> _inheritedKeys(
    String locale,
    Map<String, Uint8List> presence,
    List<String> keys,
  ) {
    final parts = locale.split('_');
    final parents = [
      if (parts.length == 3) '${parts[0]}_${parts[1]}',
      if (parts.length > 1) parts.first,
    ];
    final own = presence[locale]!;
    var missing = 0;
    var inherited = 0;
    final entries = <Map<String, String>>[];
    for (var index = 0; index < own.length; index++) {
      if (own[index] != _absent) continue;
      missing++;
      for (final parent in parents) {
        final flag = presence[parent]?[index] ?? _absent;
        if (flag == _absent) continue;
        if (flag == _nonblank) {
          inherited++;
          if (entries.length < _maxReportedKeys &&
              keys[index].length <= _maxReportedKeyLength) {
            entries.add({'key': keys[index], 'from_locale': parent});
          }
        }
        break;
      }
    }
    return {
      'status': 'complete',
      'inherited_count': inherited,
      'unresolved_count': missing - inherited,
      'entries': entries,
      if (entries.length < inherited)
        'entries_omitted': inherited - entries.length,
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
        final targetRoles = _typedRoles(message[name]);
        final sourceRoles = _typedRoles(expected?[name]);
        final typedRoles = targetRoles.union(sourceRoles);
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
        } else if (expected?.containsKey(name) == true &&
            (targetRoles.length != sourceRoles.length ||
                !targetRoles.containsAll(sourceRoles))) {
          record(
            key,
            'placeholder_role_changed',
            review: true,
            details: {
              if (name.length <= _maxReportedKeyLength) 'placeholder': name,
              'source_roles': _reportedRoles(sourceRoles),
              'target_roles': _reportedRoles(targetRoles),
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

  static List<String> _reportedRoles(Set<ArbArgumentRole> roles) =>
      roles.isEmpty
      ? [ArbArgumentRole.value.name]
      : (roles.map((role) => role.name).toList()..sort());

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

  ({
    String configurationPath,
    List<int> configurationBytes,
    String directory,
    String source,
    Map<String, dynamic> options,
  })?
  _discoverSource() {
    const configuration = 'l10n.yaml';
    final file = File(project.resolve(configuration));
    final type = FileSystemEntity.typeSync(file.path, followLinks: false);
    final Map<String, dynamic> options;
    final String configurationPath;
    final List<int> configurationBytes;
    if (type == FileSystemEntityType.notFound) {
      configurationPath = 'pubspec.yaml';
      final manifest = File(project.resolve(configurationPath));
      if (FileSystemEntity.typeSync(manifest.path, followLinks: false) !=
          FileSystemEntityType.file) {
        return null;
      }
      configurationBytes = _readBytes(
        manifest,
        configurationPath,
        maxProjectDocumentBytes,
      );
      final flutter = decodeProjectYamlObject(
        configurationBytes,
        configurationPath,
        boundExpandedText: true,
      )['flutter'];
      if (flutter is! Map || flutter['generate'] != true) return null;
      options = const {};
    } else {
      if (type != FileSystemEntityType.file) {
        throw const FormatException('Expected a regular l10n.yaml file.');
      }
      configurationPath = configuration;
      configurationBytes = _readBytes(
        file,
        configurationPath,
        _maxConfigurationBytes,
      );
      final text = _utf8(configurationBytes, configurationPath);
      final yaml = text.trim().isEmpty ? const {} : loadYaml(text);
      if (yaml is! Map) {
        throw const FormatException('Expected a mapping in l10n.yaml.');
      }
      options = normalizeProjectDocument(yaml, boundExpandedText: true);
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
    return (
      configurationPath: configurationPath,
      configurationBytes: configurationBytes,
      directory: directory,
      source: directory == '.' ? template : '$directory/$template',
      options: options,
    );
  }

  Future<_ArbInventory?> _discover({
    bool includeTargets = true,
    bool requireExactCatalogs = false,
  }) async {
    final configured = _discoverSource();
    if (configured == null) return null;
    final (
      :directory,
      :source,
      :options,
      :configurationPath,
      :configurationBytes,
    ) = configured;
    final report = {
      'source': configurationPath == 'pubspec.yaml'
          ? 'pubspec.yaml#flutter.generate'
          : configurationPath,
      'arb_directory': directory,
    };
    final gaps = <Map<String, String>>[];
    final targets = <String>[];
    if (!includeTargets) {
      return (
        configuration: report,
        configurationPath: configurationPath,
        configurationBytes: configurationBytes,
        options: options,
        source: source,
        targets: targets,
        gaps: gaps,
      );
    }
    final String absolute;
    try {
      if (!requireExactCatalogs) project.resolve(source);
      absolute = directory == '.' ? project.path : project.resolve(directory);
    } on FormatException {
      if (requireExactCatalogs) throw const LocalizationGenerationIncomplete();
      rethrow;
    }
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
        var sourceFound = false;
        for (final entry in entries) {
          final name = p.basename(entry.path);
          if (requireExactCatalogs &&
              name.toLowerCase().endsWith('.arb') &&
              !_fileName.hasMatch(name)) {
            gaps.add({'kind': 'unsupported_catalog_filename'});
          }
          if (!_fileName.hasMatch(name)) continue;
          final relative = directory == '.' ? name : '$directory/$name';
          if (relative == source) {
            sourceFound = entry is File;
            continue;
          }
          if (relative.toLowerCase() == source.toLowerCase()) {
            gaps.add({
              'kind': 'template_catalog_case_mismatch',
              'path': relative,
            });
          } else if (entry is Link) {
            gaps.add({'kind': 'linked_catalog_skipped', 'path': relative});
          } else if (entry is File) {
            targets.add(relative);
          } else if (requireExactCatalogs) {
            gaps.add({'kind': 'catalog_unavailable', 'path': relative});
          }
        }
        if (requireExactCatalogs && !sourceFound) {
          gaps.add({'kind': 'source_catalog_unavailable', 'path': source});
        }
        if (targets.length > _maxTargets) {
          targets.removeRange(_maxTargets, targets.length);
          gaps.add({'kind': 'target_catalog_limit', 'path': directory});
        }
      }
    }
    return (
      configuration: report,
      configurationPath: configurationPath,
      configurationBytes: configurationBytes,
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

  ({_CatalogDocument document, String digest, int size}) _readJsonAsset(
    String path,
    int remaining,
  ) {
    if (p.posix.extension(path).toLowerCase() != '.json') {
      throw const FormatException('Specify a project-relative JSON catalog.');
    }
    final file = File(project.resolve(path));
    if (FileSystemEntity.typeSync(file.path, followLinks: false) !=
        FileSystemEntityType.file) {
      throw const FormatException('Expected a regular JSON catalog.');
    }
    final bytes = _readBytes(
      file,
      path,
      remaining < _maxCatalogBytes ? remaining : _maxCatalogBytes,
    );
    return (
      document: _decodeCatalogBytes(bytes, path),
      digest: _digest(bytes),
      size: bytes.length,
    );
  }

  /// Inspects each explicit asset independently, before runtime fallback.
  Map<String, Object?> duplicatesEasyLocalizationJson(
    List<String> paths, {
    bool includeValues = false,
  }) {
    if (paths.isEmpty ||
        paths.length > _maxTargets ||
        paths.map((path) => path.toLowerCase()).toSet().length !=
            paths.length) {
      throw const FormatException(
        'Supply between 1 and 64 distinct JSON catalogs.',
      );
    }
    final catalogs = <Map<String, Object?>>[];
    var remaining = _maxCatalogSetBytes;
    var errors = 0;
    var warnings = 0;
    for (final path in paths) {
      final asset = _readJsonAsset(path, remaining);
      remaining -= asset.size;
      final document = asset.document;
      final repeated = document.duplicateEntries;
      final messages = _easyLocalizationMessages(document.data);
      final locations = repeated == 0
          ? const <Map<String, Object>>[]
          : _duplicateJsonLocations(document.text);
      final values = !includeValues
          ? null
          : repeated == 0
          ? _reportDuplicateValues(messages)
          : _unavailableDuplicateValues('duplicate_keys');
      final groups = values?['group_count'] as int? ?? 0;
      errors += repeated;
      warnings += groups;
      catalogs.add({
        'path': path,
        'sha256': asset.digest,
        'status': _status(repeated, groups),
        'duplicate_entries': repeated,
        'duplicate_keys': locations,
        if (repeated > locations.length)
          'entries_omitted': repeated - locations.length,
        if (includeValues) 'duplicate_values': values,
      });
    }
    return {
      'adapter': 'easy-localization-json',
      'status': _status(errors, warnings),
      'catalogs': catalogs,
      'counts': {
        'catalogs': catalogs.length,
        'errors': errors,
        'warnings': warnings,
      },
    };
  }

  // Inspect only validated JSON. The decoded map has lost repeated members.
  // An offset identifies the precise object even when keys contain dots.
  static List<Map<String, Object>> _duplicateJsonLocations(String text) {
    final locations = <Map<String, Object>>[];
    final objects = <Set<String>>[];
    for (var index = 0; index < text.length; index++) {
      switch (text.codeUnitAt(index)) {
        case 0x7b: // {
          if (objects.length >= _maxJsonDepth) {
            throw const FormatException(
              'JSON catalog exceeds the nesting limit.',
            );
          }
          objects.add(<String>{});
        case 0x7d: // }
          objects.removeLast();
        case 0x22:
          final start = index;
          index = _jsonStringEnd(text, start) - 1;
          final property = _jsonProperty(text, start, index + 1);
          if (property == null) continue;
          final key = property.name;
          if (!objects.last.add(key) && key.length <= _maxReportedKeyLength) {
            locations.add({'key': key, 'offset_utf16': start});
          }
      }
      if (locations.length == _maxReportedKeys) break;
    }
    return locations;
  }

  /// Compares the declared string leaves of explicit Easy Localization assets.
  Map<String, Object?> auditEasyLocalizationJson(
    String source,
    List<String> targets, {
    bool checkPlaceholders = false,
  }) {
    if (targets.isEmpty || targets.length > _maxTargets) {
      throw const FormatException(
        'Supply between 1 and 64 target JSON catalogs.',
      );
    }
    final names = [
      source,
      ...targets,
    ].map((path) => path.toLowerCase()).toSet();
    if (names.length != targets.length + 1) {
      throw const FormatException(
        'Supply distinct source and target catalogs.',
      );
    }
    var remaining = _maxCatalogSetBytes;
    ({Map<String, String> messages, String digest}) read(String path) {
      final asset = _readJsonAsset(path, remaining);
      remaining -= asset.size;
      if (asset.document.duplicateEntries != 0) {
        throw FormatException('Duplicate JSON object keys in $path.');
      }
      return (
        messages: _easyLocalizationMessages(asset.document.data),
        digest: asset.digest,
      );
    }

    final template = read(source);
    if (template.messages.isEmpty) {
      throw const FormatException('The source JSON catalog has no messages.');
    }
    final sourceKeys = template.messages.keys.toList()..sort();
    final sourcePlaceholders = {
      if (checkPlaceholders)
        for (final entry in template.messages.entries)
          if (entry.value.trim().isNotEmpty)
            entry.key: _easyLocalizationPlaceholders(entry.value),
    };
    var errors = 0;
    var warnings = 0;
    var totalMismatches = 0;
    final reports = <Map<String, Object?>>[];
    for (final path in targets) {
      final target = read(path);
      final findings = <Map<String, Object?>>[];
      var missing = 0;
      var untranslated = 0;
      var obsolete = 0;
      var comparisons = 0;
      var mismatches = 0;
      void record(
        String key,
        String kind, {
        String? reason,
        bool error = false,
        Map<String, Object?> details = const {},
      }) {
        if (findings.length < _maxReportedKeys &&
            key.length <= _maxReportedKeyLength) {
          findings.add({
            ..._finding(kind, key, error: error),
            if (reason != null) 'reason': reason,
            ...details,
          });
        }
      }

      for (final key in sourceKeys) {
        final value = target.messages[key];
        if (value == null) {
          missing++;
          record(key, 'missing_translation', error: true);
          continue;
        }
        if (_untranslatedReason(template.messages[key]!, value)
            case final reason?) {
          untranslated++;
          record(key, 'untranslated_candidate', reason: reason);
        }
        final expected = sourcePlaceholders[key];
        if (expected != null && value.trim().isNotEmpty) {
          comparisons++;
          final actual = _easyLocalizationPlaceholders(value);
          final missingNames = expected.named.difference(actual.named);
          final addedNames = actual.named.difference(expected.named);
          if (actual.positional != expected.positional ||
              missingNames.isNotEmpty ||
              addedNames.isNotEmpty) {
            mismatches++;
            record(
              key,
              'placeholder_mismatch',
              details: {
                'source_positional': expected.positional,
                'target_positional': actual.positional,
                'missing_named_count': missingNames.length,
                'added_named_count': addedNames.length,
                'missing_named': _reportedKeys(missingNames.toList()..sort())
                    .take(8)
                    .toList(),
                'added_named': _reportedKeys(addedNames.toList()..sort())
                    .take(8)
                    .toList(),
              },
            );
          }
        }
      }
      for (final key in target.messages.keys.toList()..sort()) {
        if (!template.messages.containsKey(key)) {
          obsolete++;
          record(key, 'obsolete_key_candidate');
        }
      }
      final advisory = untranslated + obsolete + mismatches;
      errors += missing;
      warnings += advisory;
      totalMismatches += mismatches;
      reports.add({
        'path': path,
        'sha256': target.digest,
        'status': _status(missing, advisory),
        'counts': {
          'messages': target.messages.length,
          'present': sourceKeys.length - missing,
          'missing': missing,
          'untranslated_candidates': untranslated,
          'obsolete_candidates': obsolete,
          if (checkPlaceholders) ...{
            'placeholder_comparisons': comparisons,
            'placeholder_mismatches': mismatches,
          },
        },
        'findings': findings,
        if (findings.length < missing + advisory)
          'findings_omitted': missing + advisory - findings.length,
      });
    }
    return {
      'adapter': 'easy-localization-json',
      'status': _status(errors, warnings),
      'source': {
        'path': source,
        'sha256': template.digest,
        'message_count': sourceKeys.length,
      },
      'targets': reports,
      'counts': {
        'targets': reports.length,
        'errors': errors,
        'warnings': warnings,
        if (checkPlaceholders) 'placeholder_mismatches': totalMismatches,
      },
      'limitations': [
        'Declared asset strings only. Runtime fallbacks, plural or gender calls, parameters and translation quality require separate verification.',
        'Blank and source-identical strings are candidates for human review.',
        if (checkPlaceholders) 'Placeholder evidence compares positional counts and simple named identifiers in shared nonblank strings.',
      ],
    };
  }

  static final _easyPlaceholder = RegExp(r'\{([A-Za-z_][A-Za-z0-9_]*)?\}');

  static ({int positional, Set<String> named}) _easyLocalizationPlaceholders(
    String text,
  ) {
    var positional = 0;
    final named = <String>{};
    for (final match in _easyPlaceholder.allMatches(text)) {
      if (match.group(1) case final String name) {
        named.add(name);
      } else {
        positional++;
      }
    }
    return (positional: positional, named: named);
  }

  static Map<String, String> _easyLocalizationMessages(
    Map<String, dynamic> data,
  ) {
    final messages = <String, String>{};
    final exact = <String, String>{};
    // A short asset can repeat the same long prefix in thousands of paths.
    var remainingKeyUnits = _maxExpandedKeyUnits;
    void collect(Map<String, dynamic> branch, String prefix, int depth) {
      if (depth > _maxJsonDepth) {
        throw const FormatException('JSON catalog exceeds the nesting limit.');
      }
      for (final MapEntry(:key, :value) in branch.entries) {
        final dotted = key.contains('.');
        if (key.isEmpty ||
            (dotted && (prefix.isNotEmpty || value is! String))) {
          throw const FormatException(
            'Invalid key structure in nested JSON catalog.',
          );
        }
        remainingKeyUnits -=
            key.length + (prefix.isEmpty ? 0 : prefix.length + 1);
        if (remainingKeyUnits < 0) {
          throw const FormatException(
            'Expanded JSON keys exceed the catalog limit.',
          );
        }
        final path = prefix.isEmpty ? key : '$prefix.$key';
        switch (value) {
          case final String text:
            (dotted ? exact : messages)[path] = text;
          case final Map<String, dynamic> nested:
            collect(nested, path, depth + 1);
          default:
            throw const FormatException('JSON catalog leaves must be strings.');
        }
      }
    }

    collect(data, '', 0);
    // The standard adapter tries an exact root key before nested lookup.
    return messages..addAll(exact);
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
            'duplicate_values': _reportDuplicateValues(catalog.messages),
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

  static _CatalogDocument _decode(
    File file,
    String relative, {
    int? maxBytes,
  }) => _decodeText(
    _utf8(_readBytes(file, relative, maxBytes), relative),
    relative,
  );

  static _CatalogDocument _decodeText(String text, String relative) {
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

  static List<int> _readBytes(File file, String relative, int? maxBytes) {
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
    return bytes;
  }

  static String _utf8(List<int> bytes, String relative) {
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
      return _reportDuplicateValues(_parse(relative, document.data).messages);
    } on FormatException {
      // Retain the duplicate-key findings even if metadata validation fails.
      return _unavailableDuplicateValues('invalid_catalog');
    }
  }

  static Map<String, Object?> _reportDuplicateValues(
    Map<String, String> messages,
  ) {
    final byValue = <String, List<String>>{};
    for (final entry in messages.entries) {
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

  static Map<String, int> _topLevelKeyCounts(String text) {
    final counts = <String, int>{};
    for (final property in _topLevelProperties(text)) {
      counts.update(property.name, (count) => count + 1, ifAbsent: () => 1);
    }
    return counts;
  }

  /// Locates property names and value starts in an already validated object.
  static Iterable<({String name, int valueStart})> _topLevelProperties(
    String text,
  ) sync* {
    var depth = 0;
    for (var index = 0; index < text.length; index++) {
      switch (text.codeUnitAt(index)) {
        case 0x7b || 0x5b: // { or [
          depth++;
        case 0x7d || 0x5d: // } or ]
          depth--;
        case 0x22: // A JSON string.
          final start = index;
          index = _jsonStringEnd(text, start) - 1;
          if (depth != 1) continue;
          final property = _jsonProperty(text, start, index + 1);
          if (property != null) yield property;
      }
    }
  }

  // The caller supplies the span of a string in an already parsed document.
  static ({String name, int valueStart})? _jsonProperty(
    String text,
    int start,
    int end,
  ) {
    var next = end;
    while (next < text.length && text.codeUnitAt(next) <= 0x20) {
      next++;
    }
    if (next == text.length || text.codeUnitAt(next) != 0x3a) return null;
    next++;
    while (text.codeUnitAt(next) <= 0x20) {
      next++;
    }
    final name = jsonDecode(text.substring(start, end)) as String;
    return (name: name, valueStart: next);
  }

  static int _jsonStringEnd(String text, int quote) {
    var index = quote + 1;
    while (text.codeUnitAt(index) != 0x22) {
      if (text.codeUnitAt(index) == 0x5c) index++;
      index++;
    }
    return index + 1;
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
  String configurationPath,
  List<int> configurationBytes,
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
