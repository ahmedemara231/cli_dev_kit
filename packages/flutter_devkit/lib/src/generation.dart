import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as path;
import 'package:yaml/yaml.dart';

import 'guidance.dart';
import 'mason_source.dart';
import 'project.dart'
    show
        Project,
        configurationFile,
        maxProjectDocumentBytes,
        profileIdentifierPattern,
        validateRelativePath;
import 'security.dart' show containsRecognizedCredential;
import 'semantic_version.dart';

/// Resolves project-local generators into a plan of relative Dart paths.
///
/// The caller owns path policy, Dart formatting, dry runs, and writes. This
/// service neither runs template hooks nor writes project files.
final class GenerationService {
  GenerationService(this.root, Map<String, dynamic> config)
    : _config = config,
      profile = _profileName(config['profile']),
      _custom = _customDefinitions(config['generators']) {
    final bindings = config['generator_role_bindings'];
    if (bindings is Map) {
      for (final entry in _custom.entries) {
        final roles = bindings[entry.key];
        if (roles is Map &&
            entry.value.requiredWhen.keys.any(roles.containsKey)) {
          throw const FormatException(
            'A conditional generator input cannot also be supplied by a core role.',
          );
        }
      }
    }
  }

  static final _identifier = RegExp(r'^[a-z][a-z0-9]*(?:_[a-z0-9]+)*$');
  static final _placeholder = RegExp(r'\{\{\s*([a-z][a-z0-9_]*)\s*\}\}');
  static final _unsafePathCharacters = RegExp(r'[\x00-\x1f<>:"\\|?*]');
  static final _windowsDevice = RegExp(
    r'^(?:con|prn|aux|nul|com[1-9¹²³]|lpt[1-9¹²³])(?:\.|$)',
    caseSensitive: false,
  );
  static const _standardVariables = {
    'name',
    'class_name',
    'camel_name',
    'feature_path',
  };
  static const _maxTemplateBytes = 16 * 1024 * 1024;

  final Directory root;
  final Map<String, dynamic> _config;
  late final _guidance = GuidanceService(root, _config);
  final String profile;
  final Map<String, _Definition> _custom;

  /// Includes configured entries that are currently missing dependencies.
  bool hasDefinition(String type) =>
      _custom.containsKey(type) ||
      (profile == 'minimal' && _builtIn.containsKey(type));

  /// Lists compatible minimal generators and the project's custom generators.
  List<String> get types {
    late final project = _dependencies();
    late final platforms = Project.observedPlatforms(root);
    late final references = _guidance.ruleReferenceStatuses(
      {for (final definition in _custom.values) ...definition.ruleIds}.toList(),
    );
    final names = <String>{
      for (final entry in _custom.entries)
        if (entry.value.supportsProfile(profile) &&
            entry.value.ruleIds.every((id) => references[id] == 'resolved') &&
            entry.value.requiredPlatforms.every(
              (name) => platforms.contains(name),
            ) &&
            entry.value.requiredDependencies.every(
              (name) => project.hasRuntime(name),
            ))
          entry.key,
    };
    if (profile == 'minimal') {
      names.addAll(
        _builtIn.entries
            .where(
              (entry) =>
                  !_custom.containsKey(entry.key) &&
                  entry.value.isCompatible(project),
            )
            .map((entry) => entry.key),
      );
    }
    return names.toList()..sort();
  }

  /// Lists effective custom template metadata in generator name order.
  List<Map<String, Object?>> listCustomTemplates() {
    final generators = _custom.keys.toList()..sort();
    final statuses = templateReferenceStatuses([
      for (final definition in _custom.values)
        if (definition.template case final reference?) reference,
    ]);
    return [
      for (final generator in generators)
        _customTemplateEntry(generator, _custom[generator]!, statuses),
    ];
  }

  /// Describes inputs without substituting values or resolving project symbols.
  /// Only validation reads template files. Binding declarations take precedence.
  Map<String, Object?> inspectCustomGenerator(
    String generator,
    Map<String, Map<String, String>> bindings, {
    bool validate = false,
  }) {
    final template = inspectCustomTemplate(generator, validate: validate);
    final definition = _custom[generator]!;
    final inputs = definition.variables.keys.toList()..sort();
    final extra =
        bindings.keys
            .where((key) => !definition.variables.containsKey(key))
            .toList()
          ..sort();
    final required = definition.requiredDependencies;
    final dependencies = required.isEmpty
        ? _ProjectDependencies.none
        : _dependencies();
    final missing = required
        .where((name) => !dependencies.hasRuntime(name))
        .toList();
    final checks = _ruleReferences(definition.preChecks);
    final postChecks = _ruleReferences(definition.postChecks);
    final profileCompatible = definition.supportsProfile(profile);
    final missingPlatforms = _missingPlatforms(definition);
    final available = const {
      'configured',
      'resolved',
    }.contains(template['status']);
    return {
      'status':
          available &&
              checks.values.every((state) => state == 'resolved') &&
              postChecks.values.every((state) => state == 'resolved') &&
              profileCompatible &&
              missingPlatforms.isEmpty &&
              missing.isEmpty &&
              extra.isEmpty
          ? 'inspected'
          : 'partial',
      'template': template,
      'output': definition.output,
      'naming': definition.naming,
      'inputs': [
        for (final name in inputs)
          {
            'name': name,
            if (bindings.containsKey(name)) ...{
              'source': 'core_role',
              ...bindings[name]!,
            } else if (definition.requiredWhen[name] case final condition?) ...{
              'source': 'conditional',
              'required_when_input': condition.input,
            } else
              'source': definition.variables[name] == null
                  ? 'required'
                  : 'default',
          },
      ],
      if (validate) 'invalid_path_patterns': _invalidPathPatterns(definition),
      'undeclared_bindings': extra,
      'required_dependencies': required,
      'missing_dependencies': missing,
      if (postChecks.isNotEmpty) 'post_checks': postChecks,
      if (checks.isNotEmpty) ...{
        'pre_checks': checks,
        if (validate) 'pre_check_results': _checkResults(_guidance, checks),
      },
      if (definition.compatibleProfiles.isNotEmpty) ...{
        'compatible_profiles': definition.compatibleProfiles,
        'profile_compatible': profileCompatible,
      },
      if (definition.requiredPlatforms.isNotEmpty) ...{
        'required_platforms': definition.requiredPlatforms,
        'missing_platforms': missingPlatforms,
      },
    };
  }

  // Check literal constraints without substituting user values. A placeholder
  // can supply the file extension, so a dynamic suffix needs a concrete make.
  static List<String> _invalidPathPatterns(_Definition definition) {
    final invalid = <String>[];
    for (final (field, pattern) in [
      ('output', definition.output),
      ('naming', definition.naming),
    ]) {
      try {
        final parts = _pathSegments(pattern.replaceAll(_placeholder, 'x'));
        if (field != 'naming') continue;
        final placeholders = _placeholder.allMatches(pattern);
        final canEndInDart =
            pattern.endsWith('.dart') ||
            (placeholders.isNotEmpty &&
                '.dart'.endsWith(pattern.substring(placeholders.last.end)));
        if (parts.length != 1 ||
            placeholders.any((match) => match[1] == 'feature_path') ||
            !canEndInDart) {
          invalid.add(field);
        }
      } on FormatException {
        invalid.add(field);
      }
    }
    return invalid;
  }

  /// Inspects one exact custom template, optionally validating placeholders.
  Map<String, Object?> inspectCustomTemplate(
    String generator, {
    bool validate = false,
  }) {
    final definition = _custom[generator];
    if (definition == null) {
      throw const FormatException('Unknown custom template generator.');
    }
    final reference = definition.template;
    final entries = reference == null
        ? const <String, String>{}
        : templateReferenceStatuses([reference]);
    final metadata = _customTemplateEntry(generator, definition, entries);
    return {
      ...metadata,
      if (validate)
        'validation': _validateTemplate(
          definition,
          metadata['status'] as String,
        ),
    };
  }

  static Map<String, Object?> _customTemplateEntry(
    String generator,
    _Definition definition,
    Map<String, String> statuses,
  ) {
    final reference = definition.template;
    final status = reference == null ? 'configured' : statuses[reference]!;
    return {
      'generator': generator,
      'source': reference == null ? 'inline' : 'file',
      'status': status,
      if (definition.mason) 'template_engine': 'mason',
      if (definition.pin case final pin?) ...{
        'template_version': pin.version,
        'template_sha256': pin.digest,
      },
      if (reference != null && status != 'invalid_scope') 'path': reference,
    };
  }

  Map<String, Object?> _validateTemplate(
    _Definition definition,
    String status,
  ) {
    final (source, sourceIssue) = _validationSource(definition, status);
    if (source == null) {
      return {
        'status': switch (sourceIssue) {
          'invalid_utf8' || 'template_digest_mismatch' => 'invalid',
          _ => 'unavailable',
        },
        'issues': [
          {'kind': sourceIssue, 'field': 'source'},
        ],
      };
    }
    final issues = _placeholderIssues(definition, source);
    return {'status': issues.isEmpty ? 'valid' : 'invalid', 'issues': issues};
  }

  static List<Map<String, Object?>> _placeholderIssues(
    _Definition definition,
    String source,
  ) {
    final allowed = {..._standardVariables, ...definition.variables.keys};
    final issues = <Map<String, Object?>>[
      if (source.trim().isEmpty) {'kind': 'empty_source', 'field': 'source'},
    ];
    for (final (field, value) in [
      if (!definition.mason) ('source', source),
      ('output', definition.output),
      ('naming', definition.naming),
    ]) {
      var recognized = 0;
      var unknown = 0;
      for (final match in _placeholder.allMatches(value)) {
        recognized++;
        if (!allowed.contains(match.group(1))) unknown++;
      }
      final malformed = _malformedPlaceholderCount(value, recognized);
      if (malformed != 0) {
        issues.add({
          'kind': 'malformed_placeholder',
          'field': field,
          'count': malformed,
        });
      }
      if (unknown > 0) {
        issues.add({
          'kind': 'unknown_placeholder',
          'field': field,
          'count': unknown,
        });
      }
    }
    if (definition.mason) {
      try {
        MasonSource.parse(
          source,
          allowed: allowed,
          inputs: definition.variables,
        );
      } on FormatException {
        issues.add({'kind': 'invalid_mason_template', 'field': 'source'});
      }
    }
    return issues;
  }

  (String?, String?) _validationSource(_Definition definition, String status) {
    if (definition.content case final source?) {
      if (source.length > _maxTemplateBytes) return (null, 'source_too_large');
      final bytes = utf8.encode(source);
      if (bytes.length > _maxTemplateBytes) return (null, 'source_too_large');
      if (!definition.matchesPin(bytes)) {
        return (null, 'template_digest_mismatch');
      }
      return (source, null);
    }
    if (status != 'resolved') return (null, 'source_unavailable');
    final (snapshot, issue) = _readBoundedTemplate(
      _pathSegments(definition.template!),
      definition: definition,
    );
    return (snapshot?.text, issue);
  }

  (({String text, List<int> bytes})?, String?) _readBoundedTemplate(
    List<String> segments, {
    _Definition? definition,
  }) {
    try {
      final target = _templateTarget(segments, exactEntries: {});
      if (target.filePath == null) return (null, 'source_unavailable');
      final input = File(target.filePath!).openSync();
      try {
        final bytes = input.readSync(_maxTemplateBytes + 1);
        if (bytes.length > _maxTemplateBytes) return (null, 'source_too_large');
        if (definition != null && !definition.matchesPin(bytes)) {
          return (null, 'template_digest_mismatch');
        }
        return ((text: utf8.decode(bytes), bytes: bytes), null);
      } finally {
        input.closeSync();
      }
    } on FileSystemException {
      return (null, 'unreadable_source');
    } on FormatException {
      return (null, 'invalid_utf8');
    }
  }

  /// Packages one explicitly selected template as data, without executing it.
  Map<String, String> createGenerator(
    String type,
    String destination, {
    required String template,
    required String output,
    required String naming,
    required List<String> inputs,
    required List<String> dependencies,
    String? templateVersion,
    String? templateEngine,
    List<String> compatibleProfiles = const [],
    List<String> requiredPlatforms = const [],
    List<String> preChecks = const [],
    List<String> postChecks = const [],
  }) {
    final target = validateRelativePath(destination);
    final source = validateRelativePath(template);
    if (target.first.toLowerCase() == '.devkit' ||
        source.first.toLowerCase() == '.devkit' ||
        const {
          configurationFile,
          'pubspec.yaml',
        }.contains(destination.toLowerCase()) ||
        !const {
          '.yaml',
          '.yml',
          '.json',
        }.contains(path.posix.extension(destination).toLowerCase())) {
      throw const FormatException(
        'Choose an independent YAML or JSON generator file outside managed storage.',
      );
    }
    _customName(type);
    if (inputs.toSet().length != inputs.length) {
      throw const FormatException('Declare each generator input once.');
    }
    final (snapshot, issue) = _readBoundedTemplate(_pathSegments(template));
    final text = snapshot?.text;
    if (text == null) {
      throw FormatException('Cannot capture the selected template ($issue).');
    }
    final document = {
      'schema_version': 1,
      'generators': {
        type: {
          'content': text,
          if (templateEngine != null) 'template_engine': templateEngine,
          if (templateVersion != null) ...{
            'template_version': templateVersion,
            'template_sha256': sha256.convert(utf8.encode(text)).toString(),
          },
          'output': output,
          'naming': naming,
          if (inputs.isNotEmpty)
            'variables': {
              for (final name in inputs.toList()..sort()) name: null,
            },
          if (compatibleProfiles.isNotEmpty)
            'compatible_profiles': compatibleProfiles.toList()..sort(),
          if (preChecks.isNotEmpty) 'pre_checks': preChecks.toList()..sort(),
          if (postChecks.isNotEmpty) 'post_checks': postChecks.toList()..sort(),
          if (requiredPlatforms.isNotEmpty)
            'required_platforms': requiredPlatforms.toList()..sort(),
          if (dependencies.isNotEmpty)
            'required_dependencies': dependencies.toList()..sort(),
        },
      },
    };
    validatePortableGenerator(document);
    final encoded = '${const JsonEncoder.withIndent('  ').convert(document)}\n';
    if (utf8.encode(encoded).length > maxProjectDocumentBytes) {
      throw const FormatException(
        'Generator definition exceeds the document size limit.',
      );
    }
    return {destination: encoded};
  }

  /// Reject invalid catalog sources before installation and on every load.
  /// Caller-supplied inputs, role resolution and staged Dart still require make.
  void validateCatalogTemplates() {
    for (final definition in _custom.values) {
      final content = definition.content;
      if (content == null) {
        throw const FormatException('Catalog templates must be inline.');
      }
      definition.checkInlinePin();
      if (_invalidPathPatterns(definition).isNotEmpty ||
          _placeholderIssues(definition, content).isNotEmpty) {
        throw const FormatException(
          'Invalid catalog generator template or path pattern.',
        );
      }
    }
  }

  /// Validate a portable inline definition without requiring the destination
  /// project to have installed its runtime dependencies yet.
  static String validatePortableGenerator(Map<String, dynamic> document) {
    final entries = document['generators'];
    if (document.length != 2 ||
        document['schema_version'] is! int ||
        document['schema_version'] != 1 ||
        entries is! Map ||
        entries.length != 1) {
      throw const FormatException(
        'Expected a schema 1 document with one generator.',
      );
    }
    final type = _customName(entries.keys.single);
    final raw = entries.values.single;
    if (raw is! Map ||
        raw.containsKey('template') ||
        raw['content'] is! String) {
      throw const FormatException(
        'A portable generator requires inline content.',
      );
    }
    final definition = _customDefinition(type, raw);
    final text = definition.content!;
    if ([
      text,
      definition.output,
      definition.naming,
      ...definition.variables.values.whereType<String>(),
      for (final condition in definition.requiredWhen.values) condition.equals,
    ].any(containsRecognizedCredential)) {
      throw const FormatException('Generator may contain credentials.');
    }
    definition.checkInlinePin();
    if (text.trim().isEmpty ||
        _invalidPathPatterns(definition).isNotEmpty ||
        _placeholderIssues(definition, text).isNotEmpty) {
      throw const FormatException(
        'Invalid generator content, path pattern or placeholder.',
      );
    }
    return type;
  }

  /// Plans a template from explicitly selected Dart source and literal values.
  Map<String, String> extractTemplate(
    String source,
    String output,
    Map<String, String> replacements,
  ) => planTemplateExtraction(source, output, replacements).files;

  /// Hash the same bounded bytes used to extract the template. The UTF-8
  /// decoder discards a leading byte-order mark, but review must detect it.
  ({Map<String, String> files, String sourceSha256}) planTemplateExtraction(
    String source,
    String output,
    Map<String, String> replacements,
  ) {
    if (containsRecognizedCredential(source) ||
        containsRecognizedCredential(output)) {
      throw const FormatException('Choose paths without credentials.');
    }
    validateRelativePath(source);
    final destination = validateRelativePath(output);
    if (destination.any((part) => part.startsWith('.')) ||
        const {
          configurationFile,
          'pubspec.yaml',
        }.contains(output.toLowerCase())) {
      throw const FormatException('Choose an ordinary template destination.');
    }
    final segments = _pathSegments(source);
    _pathSegments(output);
    if (!source.endsWith('.dart') || output.toLowerCase().endsWith('.dart')) {
      throw const FormatException(
        'Choose Dart source and a non-Dart template output file.',
      );
    }
    final (snapshot, issue) = _readBoundedTemplate(segments);
    if (snapshot == null) {
      throw FormatException('Cannot read selected Dart source ($issue).');
    }
    final text = snapshot.text;
    if (text.contains('{{') || containsRecognizedCredential(text)) {
      throw const FormatException(
        'Selected source contains template syntax or possible credentials.',
      );
    }

    return (
      files: extractTemplates({output: text}, replacements),
      sourceSha256: sha256.convert(snapshot.bytes).toString(),
    );
  }

  /// Replace literals across previously captured, screened Dart sources.
  /// Require an explicit replacement in every selected document so unrelated
  /// files cannot silently pass through as unchanged templates.
  static Map<String, String> extractTemplates(
    Map<String, String> sourcesByOutput,
    Map<String, String> replacements,
  ) {
    if (replacements.isEmpty) {
      throw const FormatException('Select at least one literal replacement.');
    }
    final variablesByLiteral = <String, String>{};
    for (final MapEntry(key: name, value: literal) in replacements.entries) {
      if (!_identifier.hasMatch(name) ||
          containsRecognizedCredential(name) ||
          literal.isEmpty ||
          variablesByLiteral.containsKey(literal)) {
        throw const FormatException(
          'Use valid template variable names and distinct nonempty literals.',
        );
      }
      variablesByLiteral[literal] = name;
    }
    final literals = variablesByLiteral.keys.toList()
      ..sort((first, second) => second.length.compareTo(first.length));
    final pattern = RegExp(literals.map(RegExp.escape).join('|'));
    final matched = <String>{};
    final results = <String, String>{};
    var remaining = _maxTemplateBytes;
    for (final MapEntry(key: output, value: text) in sourcesByOutput.entries) {
      final draft = StringBuffer();
      var offset = 0;
      for (final match in pattern.allMatches(text)) {
        final literal = match.group(0)!;
        final name = variablesByLiteral[literal]!;
        draft
          ..write(text.substring(offset, match.start))
          ..write('{{$name}}');
        if (draft.length > remaining) {
          throw const FormatException('Extracted template exceeds 16 MiB.');
        }
        matched.add(literal);
        offset = match.end;
      }
      if (offset == 0) {
        throw const FormatException(
          'Each selected file needs a replacement. Exclude unrelated files explicitly.',
        );
      }
      draft.write(text.substring(offset));
      final content = draft.toString();
      remaining -= content.length > remaining
          ? content.length
          : utf8.encode(content).length;
      if (remaining < 0) {
        throw const FormatException('Extracted templates exceed 16 MiB.');
      }
      if (_renderText(content, replacements) != text) {
        throw const FormatException('Ambiguous replacement boundaries.');
      }
      results[output] = content;
    }
    if (matched.length != variablesByLiteral.length) {
      throw const FormatException(
        'At least one selected literal has no replacement site.',
      );
    }
    return results;
  }

  /// Checks exact configured template file paths without opening the files.
  Map<String, String> templateReferenceStatuses(List<String> paths) {
    final registered = _custom.values
        .map((item) => item.template)
        .whereType<String>()
        .toSet();
    final entries = <String, Set<String>>{};
    final results = <String, String>{};
    for (final reference in paths.toSet()) {
      final List<String> segments;
      try {
        validateRelativePath(reference);
        segments = _pathSegments(reference);
      } on FormatException {
        results[reference] = 'invalid_scope';
        continue;
      }
      if (!registered.contains(reference)) {
        results[reference] = 'unregistered';
        continue;
      }
      try {
        results[reference] = _templateTarget(
          segments,
          exactEntries: entries,
        ).status;
      } on FileSystemException {
        results[reference] = 'invalid_record';
      }
    }
    return results;
  }

  /// Parses an exact generator reference separately from a legacy file path.
  static String? logicalTemplateId(String reference) {
    const prefix = 'generator:';
    if (!reference.startsWith(prefix)) return null;
    final id = reference.substring(prefix.length);
    if (_identifier.stringMatch(id) != id || id == 'list') {
      throw const FormatException(
        'Expected generator: followed by an exact generator ID.',
      );
    }
    return id;
  }

  /// Reports which template the effective generator selects without rendering it.
  Map<String, String> logicalTemplateReferenceEvidence(String id) {
    final evidence = {'source': 'effective_generator_catalog', 'generator': id};
    if (_custom[id] case final definition?) {
      final reference = definition.template;
      if (!_availableCustomTemplate(definition)) {
        return {
          ...evidence,
          'template_source': reference == null ? 'inline' : 'file',
          'status': 'unavailable',
        };
      }
      if (reference == null) {
        return {...evidence, 'template_source': 'inline', 'status': 'resolved'};
      }
      final status = templateReferenceStatuses([reference])[reference]!;
      return {
        ...evidence,
        'template_source': 'file',
        'status': status,
        if (status == 'resolved' || status == 'missing') 'path': reference,
      };
    }
    final builtIn = _builtIn[id];
    if (builtIn == null) return {...evidence, 'status': 'unregistered'};
    return {
      ...evidence,
      'template_source': 'built-in',
      'status': _availableBuiltInTemplate(builtIn) ? 'resolved' : 'unavailable',
    };
  }

  bool _availableCustomTemplate(_Definition definition) {
    try {
      if (!definition.supportsProfile(profile) ||
          _missingPlatforms(definition).isNotEmpty) {
        return false;
      }
      if (_ruleReferences(definition.ruleIds.toList()).values
          .any((state) => state != 'resolved')) {
        return false;
      }
      if (definition.requiredDependencies.isEmpty) return true;
      return definition.requiredDependencies.every(_dependencies().hasRuntime);
    } on FormatException {
      return false;
    } on FileSystemException {
      return false;
    }
  }

  bool _availableBuiltInTemplate(_BuiltIn builtIn) {
    if (profile != 'minimal') return false;
    try {
      return builtIn.isCompatible(
        builtIn.requiresDependencies
            ? _dependencies()
            : _ProjectDependencies.none,
      );
    } on FormatException {
      return false;
    } on FileSystemException {
      return false;
    }
  }

  Map<String, String> _ruleReferences(List<String> ids) =>
      ids.isEmpty ? const {} : _guidance.ruleReferenceStatuses(ids);

  /// Only the formatted output tree is visible to post-render validators.
  void Function(Directory)? stageValidator(String type) {
    final ids = _custom[type]?.postChecks;
    if (ids == null || ids.isEmpty) return null;
    return (stage) {
      final guidance = GuidanceService(stage, _config);
      _requirePassing('post-check', guidance, ids);
    };
  }

  static void _requirePassing(
    String phase,
    GuidanceService guidance,
    List<String> ids,
  ) {
    final results = _checkResults(
      guidance,
      guidance.ruleReferenceStatuses(ids),
    );
    for (final entry in results.entries) {
      if (entry.value != 'passed') {
        throw FormatException(
          'Generator $phase "${entry.key}" did not pass (${entry.value}).',
        );
      }
    }
  }

  // Report only an ID and outcome. Findings may contain private project paths.
  static Map<String, String> _checkResults(
    GuidanceService guidance,
    Map<String, String> references,
  ) {
    final results = <String, String>{};
    for (final MapEntry(key: id, value: status) in references.entries) {
      if (status != 'resolved') {
        results[id] = status;
        continue;
      }
      try {
        results[id] = guidance.explainRule(id)['evaluation'] as String;
      } on FileSystemException {
        results[id] = 'unavailable';
      } on FormatException {
        results[id] = 'invalid_record';
      }
    }
    return results;
  }

  List<String> _missingPlatforms(_Definition definition) {
    if (definition.requiredPlatforms.isEmpty) return const [];
    final platforms = Project.observedPlatforms(root);
    return definition.requiredPlatforms
        .where((name) => !platforms.contains(name))
        .toList();
  }

  /// Check compatibility before core discovery and again when rendering.
  void checkRequirements(String type) {
    final definition = _custom[type];
    if (definition == null) return;
    if (!definition.supportsProfile(profile)) {
      throw FormatException(
        'Generator "$type" is unavailable in profile "$profile".',
      );
    }
    final platforms = _missingPlatforms(definition);
    if (platforms.isNotEmpty) {
      throw FormatException(
        'Generator "$type" requires platform directories: ${platforms.join(', ')}.',
      );
    }
    final required = definition.requiredDependencies;
    if (required.isEmpty) return;
    final dependencies = _dependencies();
    final missing = required.where((name) => !dependencies.hasRuntime(name));
    if (missing.isNotEmpty) {
      throw FormatException(
        'Generator "$type" requires runtime dependencies in pubspec.yaml: ${missing.join(', ')}.',
      );
    }
  }

  /// Renders a generator for a snake_case [name].
  ///
  /// A custom definition can supply inline `content` or a project-relative
  /// `template` file along with `output` and optional `naming` and `variables`.
  /// A null variable value declares a required argument. String values declare
  /// defaults. The placeholders are substituted once.
  Map<String, String> render(
    String type,
    String name, {
    Map<String, String> variables = const {},
  }) {
    if (!_identifier.hasMatch(name)) {
      throw FormatException('Expected a lower_snake_case name, got "$name".');
    }
    final className = name
        .split('_')
        .map((word) => '${word[0].toUpperCase()}${word.substring(1)}')
        .join();
    final values = <String, String>{
      'name': name,
      'class_name': className,
      'camel_name': '${className[0].toLowerCase()}${className.substring(1)}',
      'feature_path': 'lib/features/$name',
    };
    final definition = _custom[type];
    if (definition != null) {
      checkRequirements(type);
      if (definition.preChecks.isNotEmpty) {
        _requirePassing('pre-check', _guidance, definition.preChecks);
      }
      return _renderDefinition(definition, values, variables);
    }
    final builtIn = profile == 'minimal' ? _builtIn[type] : null;
    if (builtIn == null) {
      throw FormatException(
        'Generator "$type" is unavailable in profile "$profile". '
        'Choose a listed generator or configure a compatible template.',
      );
    }
    final project = builtIn.requiresDependencies
        ? _dependencies()
        : _ProjectDependencies.none;
    if (!builtIn.isCompatible(project)) {
      throw FormatException(
        'Generator "$type" requires ${builtIn.requirement} in pubspec.yaml.',
      );
    }
    final effectiveVariables = Map<String, String>.of(variables);
    if (type == 'enum') {
      effectiveVariables['values'] = _enumValues(variables['values']);
    }
    if (type == 'extension') {
      final target = variables['target_type'] ?? _coreTypes[name];
      if (target == null ||
          !RegExp(r'^[A-Za-z][A-Za-z0-9]*$').hasMatch(target)) {
        throw const FormatException(
          'Use a supported core type name or pass target_type as a Dart type '
          'identifier. Use a custom generator for additional imports.',
        );
      }
      effectiveVariables['target_type'] = target;
    }
    values['test_package'] = project.testPackage ?? 'test';
    values['material_package'] = project.runtime.containsKey('material_ui')
        ? 'material_ui/material_ui.dart'
        : 'flutter/material.dart';
    return _renderDefinition(builtIn.definition, values, effectiveVariables);
  }

  Map<String, String> _renderDefinition(
    _Definition definition,
    Map<String, String> values,
    Map<String, String> variables,
  ) {
    for (final key in variables.keys) {
      if (!definition.variables.containsKey(key)) {
        throw FormatException('Unknown generator variable "$key".');
      }
    }
    for (final entry in definition.variables.entries) {
      final value = variables[entry.key] ?? entry.value;
      if (value == null) {
        throw FormatException('Required generator variable "${entry.key}".');
      }
      values[entry.key] = value;
    }
    // Resolve all selectors first. A selector can have a default or a core
    // binding, but cannot itself depend on another conditional input.
    for (final MapEntry(key: name, value: condition)
        in definition.requiredWhen.entries) {
      final selected = values[condition.input] == condition.equals;
      final supplied = variables[name];
      if (selected && (supplied == null || supplied.trim().isEmpty)) {
        throw FormatException(
          'Required conditional generator variable "$name".',
        );
      }
      if (!selected && supplied != null) {
        throw FormatException(
          'Inactive conditional generator variable "$name".',
        );
      }
    }
    final output = _renderText(definition.output, values);
    final filename = _renderText(definition.naming, values);
    final fileSegments = _pathSegments(filename);
    if (fileSegments.length != 1 || !filename.endsWith('.dart')) {
      throw const FormatException(
        'Generator naming must yield a Dart file name.',
      );
    }
    final destination = [..._pathSegments(output), filename].join('/');
    // Recheck and render one bounded snapshot, even after a successful preview.
    final (source, issue) = _validationSource(definition, 'resolved');
    if (source == null) {
      throw FormatException('Cannot render template ($issue).');
    }
    final content = definition.mason
        ? MasonSource.parse(
            source,
            allowed: values.keys.toSet(),
            inputs: definition.variables,
          ).render(values)
        : _renderText(source, values);
    if (content.trim().isEmpty) {
      throw const FormatException(
        'A generator must produce non-empty Dart code.',
      );
    }
    return {destination: content};
  }

  ({String status, String? filePath}) _templateTarget(
    List<String> segments, {
    Map<String, Set<String>>? exactEntries,
  }) {
    var absolutePath = root.absolute.path;
    for (var index = 0; index < segments.length; index++) {
      final segment = segments[index];
      final child = path.join(absolutePath, segment);
      final type = FileSystemEntity.typeSync(child, followLinks: false);
      if (type == FileSystemEntityType.notFound) {
        return (status: 'missing', filePath: null);
      }
      if (exactEntries != null) {
        final names = exactEntries.putIfAbsent(
          absolutePath,
          () =>
              Directory(absolutePath)
                  .listSync(followLinks: false)
                  .map((entry) => path.basename(entry.path))
                  .toSet(),
        );
        if (!names.contains(segment)) {
          return (status: 'missing', filePath: null);
        }
      }
      final expected = index == segments.length - 1
          ? FileSystemEntityType.file
          : FileSystemEntityType.directory;
      if (type != expected) {
        return (status: 'invalid_record', filePath: null);
      }
      absolutePath = child;
    }
    return (status: 'resolved', filePath: absolutePath);
  }

  _ProjectDependencies _dependencies() {
    final file = File(path.join(root.absolute.path, 'pubspec.yaml'));
    final kind = FileSystemEntity.typeSync(file.path, followLinks: false);
    if (kind == FileSystemEntityType.notFound) {
      return _ProjectDependencies.none;
    }
    if (kind != FileSystemEntityType.file) {
      throw const FormatException(
        'pubspec.yaml must be a regular project file.',
      );
    }
    final Object? document;
    try {
      document = loadYaml(file.readAsStringSync());
    } on YamlException {
      throw const FormatException('pubspec.yaml contains invalid YAML.');
    }
    if (document is! Map) {
      throw const FormatException('pubspec.yaml must be a YAML mapping.');
    }
    return _ProjectDependencies(
      _dependencyMap(document['dependencies']),
      _dependencyMap(document['dev_dependencies']),
    );
  }

  static Map<Object?, Object?> _dependencyMap(Object? value) {
    if (value == null) return const {};
    if (value is Map) return value;
    throw const FormatException('pubspec dependencies must be a YAML mapping.');
  }

  static String _profileName(Object? value) {
    if (value == null) return 'minimal';
    if (value is String && value.isNotEmpty) return value;
    throw const FormatException('profile must be a non-empty string.');
  }

  static Map<String, _Definition> _customDefinitions(Object? value) {
    if (value == null) return const {};
    if (value is! Map) {
      throw const FormatException('generators must be a YAML mapping.');
    }
    return {
      for (final entry in value.entries)
        _customName(entry.key): _customDefinition(
          entry.key as String,
          entry.value,
        ),
    };
  }

  static String _customName(Object? key) {
    if (key is String && _identifier.hasMatch(key) && key != 'list') return key;
    throw FormatException('Invalid or reserved generator type "$key".');
  }

  static _Definition _customDefinition(String type, Object? value) {
    const fields = {
      'content',
      'template',
      'template_engine',
      'template_version',
      'template_sha256',
      'output',
      'naming',
      'variables',
      'required_when',
      'required_dependencies',
      'compatible_profiles',
      'required_platforms',
      'pre_checks',
      'post_checks',
    };
    if (value is! Map) {
      throw FormatException('Generator "$type" must be a YAML mapping.');
    }
    for (final key in value.keys) {
      if (!fields.contains(key)) {
        throw FormatException('Unsupported field "$key" in generator "$type".');
      }
    }
    final content = value['content'];
    final template = value['template'];
    final invalidTemplate = content == null
        ? template is! String
        : template != null || content is! String;
    if (invalidTemplate) {
      throw FormatException(
        'Generator "$type" requires exactly one string content or template.',
      );
    }
    final output = value['output'];
    final naming = value.containsKey('naming')
        ? value['naming']
        : '{{name}}_$type.dart';
    if (output is! String || naming is! String) {
      throw FormatException(
        'Generator "$type" needs a string output and, if given, a string naming pattern.',
      );
    }
    if (value.containsKey('template_engine') &&
        value['template_engine'] != 'mason') {
      throw const FormatException('Unsupported template_engine.');
    }
    final variables = _customVariables(value['variables']);
    return _Definition(
      output: output,
      naming: naming,
      content: content as String?,
      template: template as String?,
      pin: _templatePin(value),
      mason: value['template_engine'] == 'mason',
      preChecks: _constraints(value, 'pre_checks', _safeRuleId),
      postChecks: _constraints(value, 'post_checks', _safeRuleId),
      compatibleProfiles: _constraints(
        value,
        'compatible_profiles',
        (id) =>
            profileIdentifierPattern.stringMatch(id) == id &&
            !containsRecognizedCredential(id),
      ),
      requiredPlatforms: _constraints(
        value,
        'required_platforms',
        Project.platformNames.contains,
      ),
      variables: variables,
      requiredWhen: value.containsKey('required_when')
          ? _requiredWhen(value['required_when'], variables)
          : const {},
      requiredDependencies: value.containsKey('required_dependencies')
          ? _requiredDependencies(value['required_dependencies'])
          : const [],
    );
  }

  static bool _safeRuleId(String id) =>
      GuidanceService.isRuleId(id) && !containsRecognizedCredential(id);

  static List<String> _constraints(
    Map<dynamic, dynamic> definition,
    String field,
    bool Function(String) valid,
  ) {
    if (!definition.containsKey(field)) return const [];
    final value = definition[field];
    final names = <String>{};
    if (value is! List ||
        value.isEmpty ||
        value.length > 128 ||
        value.any(
          (name) => name is! String || !valid(name) || !names.add(name),
        )) {
      throw FormatException(
        'Expected 1 to 128 unique valid identifiers in $field.',
      );
    }
    return names.toList()..sort();
  }

  static _TemplatePin? _templatePin(Map<dynamic, dynamic> definition) {
    if (!definition.containsKey('template_version') &&
        !definition.containsKey('template_sha256')) {
      return null;
    }
    final version = definition['template_version'];
    final digest = definition['template_sha256'];
    if (version is! String ||
        version.length > 256 ||
        !isExactSemanticVersion(version) ||
        containsRecognizedCredential(version) ||
        digest is! String ||
        !RegExp(r'^[0-9a-f]{64}(?![\s\S])').hasMatch(digest)) {
      throw const FormatException(
        'Use an exact template_version with a lowercase SHA-256 template_sha256.',
      );
    }
    return (version: version, digest: digest);
  }

  static Map<String, _InputCondition> _requiredWhen(
    Object? value,
    Map<String, String?> variables,
  ) {
    if (value is! Map || value.isEmpty) {
      throw const FormatException('Expected a nonempty required_when mapping.');
    }
    final conditions = <String, _InputCondition>{};
    for (final MapEntry(key: name, value: condition) in value.entries) {
      if (name is! String || variables[name] == null) {
        throw const FormatException(
          'Each required_when target needs a declared string fallback.',
        );
      }
      if (condition
          case {'input': final String input, 'equals': final String equals}
          when condition.length == 2 &&
              variables.containsKey(input) &&
              !value.containsKey(input) &&
              equals.trim().isNotEmpty) {
        conditions[name] = (input: input, equals: equals);
      } else {
        throw const FormatException(
          'Use a declared unconditional input and a nonblank equals string in required_when.',
        );
      }
    }
    return conditions;
  }

  static List<String> _requiredDependencies(Object? value) {
    if (value is! List || value.isEmpty || value.length > 128) {
      throw const FormatException('Expected 1 to 128 required_dependencies.');
    }
    final names = <String>{};
    final packageName = RegExp(r'^[a-z_][a-z0-9_]*$');
    for (final name in value) {
      if (name is! String ||
          name.length > 255 ||
          !packageName.hasMatch(name) ||
          !names.add(name)) {
        throw const FormatException(
          'Expected unique package names in required_dependencies.',
        );
      }
    }
    return names.toList()..sort();
  }

  static Map<String, String?> _customVariables(Object? value) {
    if (value == null) return const {};
    if (value is! Map) {
      throw const FormatException(
        'Generator variables must be a YAML mapping.',
      );
    }
    final variables = <String, String?>{};
    for (final entry in value.entries) {
      final key = entry.key;
      final defaultValue = entry.value;
      if (key is! String ||
          !_identifier.hasMatch(key) ||
          _standardVariables.contains(key) ||
          (defaultValue != null && defaultValue is! String)) {
        throw FormatException('Invalid generator variable "$key".');
      }
      variables[key] = defaultValue as String?;
    }
    return variables;
  }

  static String _renderText(String source, Map<String, String> values) {
    if (_malformedPlaceholderCount(
          source,
          _placeholder.allMatches(source).length,
        ) !=
        0) {
      throw const FormatException(
        'Malformed or unsupported generator placeholder.',
      );
    }
    return source.replaceAllMapped(_placeholder, (match) {
      final key = match.group(1)!;
      final value = values[key];
      if (value == null) {
        throw FormatException('Unknown generator placeholder "$key".');
      }
      return value;
    });
  }

  static int _malformedPlaceholderCount(String source, int recognized) =>
      '{{'.allMatches(source).length - recognized;

  static List<String> _pathSegments(String value) {
    final segments = value.split('/');
    if (segments.any(
      (segment) =>
          segment.isEmpty ||
          segment == '.' ||
          segment == '..' ||
          segment.endsWith('.') ||
          segment.trim() != segment ||
          _unsafePathCharacters.hasMatch(segment) ||
          _windowsDevice.hasMatch(segment),
    )) {
      throw FormatException(
        'Expected a portable project-relative path, got "$value".',
      );
    }
    return segments;
  }

  static String _enumValues(String? value) {
    if (value == null) {
      throw const FormatException(
        'Supply explicit enum values via the values variable.',
      );
    }
    final values = value.split(',').map((value) => value.trim()).toList();
    final dartName = RegExp(r'^[a-z][A-Za-z0-9]*$');
    if (values.any(
          (value) => !dartName.hasMatch(value) || _enumReserved.contains(value),
        ) ||
        values.toSet().length != values.length) {
      throw const FormatException(
        'Enum values must be unique Dart lowerCamelCase identifiers.',
      );
    }
    return values.join(', ');
  }

  static const _coreTypes = {
    'bool': 'bool',
    'date_time': 'DateTime',
    'double': 'double',
    'duration': 'Duration',
    'int': 'int',
    'num': 'num',
    'object': 'Object',
    'string': 'String',
    'uri': 'Uri',
  };

  // Includes reserved Dart tokens and names provided by the enum interface.
  static const _enumReserved = {
    'abstract',
    'as',
    'assert',
    'async',
    'await',
    'base',
    'break',
    'case',
    'catch',
    'class',
    'const',
    'continue',
    'covariant',
    'default',
    'deferred',
    'do',
    'dynamic',
    'else',
    'enum',
    'export',
    'extends',
    'extension',
    'external',
    'factory',
    'false',
    'final',
    'finally',
    'for',
    'get',
    'hide',
    'if',
    'implements',
    'import',
    'in',
    'index',
    'interface',
    'is',
    'late',
    'library',
    'mixin',
    'name',
    'new',
    'null',
    'of',
    'on',
    'operator',
    'part',
    'required',
    'rethrow',
    'return',
    'sealed',
    'set',
    'show',
    'static',
    'super',
    'switch',
    'sync',
    'this',
    'throw',
    'true',
    'try',
    'type',
    'typedef',
    'var',
    'values',
    'void',
    'when',
    'while',
    'with',
    'yield',
    'hashCode',
    'runtimeType',
    'toString',
    'noSuchMethod',
  };
}

typedef _TemplatePin = ({String version, String digest});
typedef _InputCondition = ({String input, String equals});

final class _Definition {
  const _Definition({
    required this.output,
    required this.naming,
    this.content,
    this.template,
    this.pin,
    this.mason = false,
    this.variables = const {},
    this.requiredWhen = const {},
    this.requiredDependencies = const [],
    this.compatibleProfiles = const [],
    this.requiredPlatforms = const [],
    this.preChecks = const [],
    this.postChecks = const [],
  });

  final String output;
  final String naming;
  final String? content;
  final String? template;
  final _TemplatePin? pin;
  final bool mason;
  final Map<String, String?> variables;
  final Map<String, _InputCondition> requiredWhen;
  final List<String> requiredDependencies;
  final List<String> compatibleProfiles;
  final List<String> requiredPlatforms;
  final List<String> preChecks;
  final List<String> postChecks;

  Iterable<String> get ruleIds => preChecks.followedBy(postChecks);

  bool supportsProfile(String profile) =>
      compatibleProfiles.isEmpty || compatibleProfiles.contains(profile);

  bool matchesPin(List<int> bytes) =>
      pin == null || sha256.convert(bytes).toString() == pin!.digest;

  void checkInlinePin() {
    if (pin != null && content != null && !matchesPin(utf8.encode(content!))) {
      throw const FormatException(
        'Template digest does not match inline content.',
      );
    }
  }
}

final class _ProjectDependencies {
  const _ProjectDependencies(this.runtime, this.development);

  static const none = _ProjectDependencies({}, {});

  final Map<Object?, Object?> runtime;
  final Map<Object?, Object?> development;

  bool hasRuntime(String name) {
    if (name == 'flutter') return flutter;
    if (!runtime.containsKey(name)) return false;
    // A bare package key is Pub shorthand for an unconstrained dependency.
    final value = runtime[name];
    return value == null || value is String || value is Map;
  }

  bool get flutter {
    final dependency = runtime['flutter'];
    return dependency is Map && dependency['sdk'] == 'flutter';
  }

  String? get testPackage {
    if (runtime.containsKey('test') || development.containsKey('test')) {
      return 'test';
    }
    final dependency = development['flutter_test'] ?? runtime['flutter_test'];
    return dependency is Map && dependency['sdk'] == 'flutter'
        ? 'flutter_test'
        : null;
  }
}

enum _Dependency {
  flutter('a Flutter SDK dependency'),
  test('a test or Flutter SDK flutter_test dependency');

  const _Dependency(this.description);

  final String description;
}

final class _BuiltIn {
  const _BuiltIn(this.definition, [this.dependency]);

  final _Definition definition;
  final _Dependency? dependency;

  bool get requiresDependencies => dependency != null;
  String get requirement => dependency!.description;

  bool isCompatible(_ProjectDependencies project) => switch (dependency) {
    _Dependency.flutter => project.flutter,
    _Dependency.test => project.testPackage != null,
    null => true,
  };
}

_BuiltIn _dart(
  String type,
  String body, {
  Map<String, String?> variables = const {},
}) => _BuiltIn(
  _Definition(
    output: 'lib/$type',
    naming: '{{name}}_$type.dart',
    content: body,
    variables: variables,
  ),
);

_BuiltIn _flutter(String type, String body, {String? output, String? naming}) =>
    _BuiltIn(
      _Definition(
        output: output ?? 'lib/$type',
        naming: naming ?? '{{name}}_$type.dart',
        content: "import 'package:{{material_package}}';\n\n$body",
      ),
      _Dependency.flutter,
    );

final _builtIn = <String, _BuiltIn>{
  'model': _dart('model', r'''
final class {{class_name}}Model {
  const {{class_name}}Model({required this.id});

  factory {{class_name}}Model.fromJson(Map<String, Object?> json) {
    final id = json['id'];
    if (id is! String) {
      throw const FormatException('Expected a string id.');
    }
    return {{class_name}}Model(id: id);
  }

  final String id;

  Map<String, Object?> toJson() => {'id': id};
}
'''),
  'entity': _dart('entity', r'''
final class {{class_name}}Entity {
  const {{class_name}}Entity({required this.id});

  final String id;

  @override
  bool operator ==(Object other) =>
      other is {{class_name}}Entity && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
'''),
  'repository': _dart('repository', r'''
abstract interface class {{class_name}}Repository<T> {
  Future<T?> findById(String id);
  Future<void> save(T value);
}
'''),
  'datasource': _dart('datasource', r'''
abstract interface class {{class_name}}Datasource {
  Future<Map<String, Object?>?> read(String id);
  Future<void> write(String id, Map<String, Object?> data);
}
'''),
  'service': _dart('service', r'''
final class {{class_name}}Service<T> {
  const {{class_name}}Service(this._load);

  final Future<T> Function() _load;

  Future<T> load() => _load();
}
'''),
  'usecase': _dart('usecase', r'''
final class {{class_name}}UseCase<Input, Output> {
  const {{class_name}}UseCase(this._execute);

  final Future<Output> Function(Input input) _execute;

  Future<Output> call(Input input) => _execute(input);
}
'''),
  'enum': _dart(
    'enum',
    r'''
enum {{class_name}}Value { {{values}} }
''',
    variables: {'values': null},
  ),
  'extension': _dart(
    'extension',
    r'''
extension {{class_name}}Extension on {{target_type}} {
  R mapValue<R>(R Function({{target_type}} value) convert) => convert(this);
}
''',
    variables: {'target_type': null},
  ),
  'mixin': _dart('mixin', r'''
mixin {{class_name}}Mixin {
  String? requiredText(String? value) {
    return value == null || value.trim().isEmpty ? 'Enter a value.' : null;
  }
}
'''),
  'interface': _dart('interface', r'''
abstract interface class {{class_name}}Interface<Input, Output> {
  Future<Output> execute(Input input);
}
'''),
  'mapper': _dart('mapper', r'''
final class {{class_name}}Mapper<Input, Output> {
  const {{class_name}}Mapper({required this.decode, required this.encode});

  final Output Function(Input value) decode;
  final Input Function(Output value) encode;
}
'''),
  'validator': _dart('validator', r'''
final class {{class_name}}Validator {
  const {{class_name}}Validator({
    required this.isValid,
    required this.errorMessage,
  });

  final bool Function(String value) isValid;
  final String errorMessage;

  String? call(String? input) {
    final value = input?.trim() ?? '';
    return value.isNotEmpty && isValid(value) ? null : errorMessage;
  }
}
'''),
  'exception': _dart('exception', r'''
final class {{class_name}}Exception implements Exception {
  const {{class_name}}Exception(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => '{{class_name}}Exception: $message';
}
'''),
  'failure': _dart('failure', r'''
final class {{class_name}}Failure {
  const {{class_name}}Failure(this.message, {this.cause});

  final String message;
  final Object? cause;
}
'''),
  'screen': _flutter('screen', _screenTemplate),
  'feature': _flutter(
    'feature',
    _screenTemplate,
    output: '{{feature_path}}',
    naming: '{{name}}_screen.dart',
  ),
  'widget': _flutter('widget', r'''
class {{class_name}}Widget extends StatelessWidget {
  const {{class_name}}Widget({
    required this.label,
    required this.onPressed,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(onPressed: onPressed, child: Text(label));
  }
}
'''),
  'route': _flutter('route', r'''
Route<T> build{{class_name}}Route<T>(WidgetBuilder builder) {
  return MaterialPageRoute<T>(builder: builder);
}
'''),
  'dialog': _flutter('dialog', r'''
Future<bool> show{{class_name}}Dialog({
  required BuildContext context,
  required String title,
  required String message,
  required String confirmLabel,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}
'''),
  'form': _flutter('form', r'''
class {{class_name}}Form extends StatefulWidget {
  const {{class_name}}Form({
    required this.label,
    required this.submitLabel,
    required this.onSubmit,
    required this.validator,
    this.initialValue,
    super.key,
  });

  final String label;
  final String submitLabel;
  final ValueChanged<String> onSubmit;
  final FormFieldValidator<String> validator;
  final String? initialValue;

  @override
  State<{{class_name}}Form> createState() => _{{class_name}}FormState();
}

class _{{class_name}}FormState extends State<{{class_name}}Form> {
  final _form = GlobalKey<FormState>();
  final _field = GlobalKey<FormFieldState<String>>();

  void _submit() {
    if (_form.currentState?.validate() ?? false) {
      widget.onSubmit(_field.currentState?.value ?? '');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            key: _field,
            initialValue: widget.initialValue,
            decoration: InputDecoration(labelText: widget.label),
            validator: widget.validator,
            onFieldSubmitted: (_) => _submit(),
          ),
          FilledButton(onPressed: _submit, child: Text(widget.submitLabel)),
        ],
      ),
    );
  }
}
'''),
  'test': _BuiltIn(
    _Definition(
      output: 'test',
      naming: '{{name}}_test.dart',
      content: r'''
import 'package:{{test_package}}/{{test_package}}.dart';

void main() {
  test(
    '{{name}}',
    () => fail('Replace this scaffold with assertions from the feature spec.'),
    skip: 'Feature behavior and acceptance assertions still need to be defined.',
  );
}
''',
    ),
    _Dependency.test,
  ),
};

const _screenTemplate = r'''
class {{class_name}}Screen extends StatelessWidget {
  const {{class_name}}Screen({
    required this.title,
    required this.body,
    super.key,
  });

  final String title;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    return Scaffold(appBar: AppBar(title: Text(title)), body: body);
  }
}
''';
