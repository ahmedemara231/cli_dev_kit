import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

import 'changes.dart';
import 'exclusive_file_publication.dart';
import 'features.dart';
import 'generation.dart';
import 'guidance.dart';
import 'profiles.dart';
import 'project.dart';
import 'rule_catalog.dart';
import 'security.dart';

/// Plans append-only imports and queries project-local architecture decisions.
final class DecisionService {
  DecisionService(this.project);

  final Project project;

  static const _directory = '.devkit/decisions';
  static const publicationLockPath = '.devkit/locks/decision-add.lock';
  // Match the shared readYamlObject size limit for stored documents.
  static const _maxDocumentBytes = 16 * 1024 * 1024;

  /// Returns the normalized create-only file plan for a version 1 manifest.
  Map<String, String> add(String relativeSource) {
    final decision = _read(relativeSource);
    final decisions = _stored();
    if (decisions.containsKey(decision.id)) {
      throw FormatException('Decision ${decision.id} already exists.');
    }
    project.resolve(decision.path);
    decisions[decision.id] = decision;
    _supersession(decisions);
    final content =
        '${const JsonEncoder.withIndent('  ').convert(decision.document)}\n';
    if (content.length > _maxDocumentBytes ||
        utf8.encode(content).length > _maxDocumentBytes) {
      throw const FormatException(
        'Normalized ADR exceeds the document size limit.',
      );
    }
    return {decision.path: content};
  }

  /// Checks scope for a publication preview without reserving the lock.
  Map<String, String> previewPublication(
    String relativeSource, {
    required List<String> protectedPaths,
  }) {
    final plan = add(relativeSource);
    _preflightPublication(plan.keys.single, protectedPaths);
    return plan;
  }

  /// Publishes one record after revalidating the input and catalog under a lock.
  ({String path, String sha256}) publish(
    String relativeSource, {
    required List<String> Function() protectedPaths,
  }) {
    if (!isExclusiveFilePublicationSupported) {
      throw const FileSystemException(
        'Decision publication requires native create-only file support.',
      );
    }
    final baseline = previewPublication(
      relativeSource,
      protectedPaths: protectedPaths(),
    ).entries.single;
    final lockPath = project.resolve(publicationLockPath);
    Directory(p.dirname(lockPath)).createSync(recursive: true);
    final lock = File(project.resolve(publicationLockPath));
    final type = FileSystemEntity.typeSync(lock.path, followLinks: false);
    if (type != FileSystemEntityType.notFound &&
        type != FileSystemEntityType.file) {
      throw const FormatException(
        'Expected a regular decision publication lock.',
      );
    }
    final handle = lock.openSync(mode: FileMode.append);
    try {
      try {
        handle.lockSync(FileLock.exclusive);
      } on FileSystemException {
        throw const FileSystemException(
          'Decision publication is locked or locking is unavailable.',
        );
      }
      final current = add(relativeSource).entries.single;
      if (current.key != baseline.key || current.value != baseline.value) {
        throw const FormatException(
          'Decision source changed before publication.',
        );
      }
      final target = _preflightPublication(current.key, protectedPaths());
      final bytes = utf8.encode(current.value);
      _publishRecord(target, bytes);
      return (path: current.key, sha256: sha256.convert(bytes).toString());
    } finally {
      handle.closeSync();
    }
  }

  String _preflightPublication(String relative, List<String> protected) {
    final lock = publicationLockPath.toLowerCase();
    if (protected.any((path) {
      final key = path.toLowerCase();
      return lock == key || lock.startsWith('$key/');
    })) {
      throw const FormatException(
        'Decision publication lock overlaps a protected path.',
      );
    }
    final writer = CreateFiles(project, protectedPaths: protected);
    writer.preflight([relative]);
    return project.resolve(relative);
  }

  void _publishRecord(String target, List<int> bytes) {
    final directory = Directory(p.dirname(target));
    directory.createSync(recursive: true);
    // A sibling stage inherits the same filesystem permissions as a new
    // catalog entry. The filename is outside the ADR catalog's file filter.
    final random = Random.secure();
    final suffix = List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    final record = File(p.join(directory.path, '.publish-$suffix'));
    var created = false;
    try {
      record.createSync(exclusive: true);
      created = true;
      record.writeAsBytesSync(bytes, flush: true);
      publishExclusiveFile(record.path, target);
    } finally {
      try {
        if (created) record.deleteSync();
      } on FileSystemException {
        // An interrupted or failed cleanup leaves an uncatalogued stage.
      }
    }
  }

  /// Lists decision metadata in ascending ID order.
  List<Map<String, Object?>> list() {
    final decisions = _stored();
    final successors = _supersession(decisions);
    return [
      for (final decision in decisions.values)
        decision.summary(successors[decision.id]),
    ];
  }

  /// Finds case-insensitive literal matches in decision text and references.
  List<Map<String, Object?>> search(String query) {
    final term = query.trim().toLowerCase();
    if (term.isEmpty) {
      throw const FormatException('Decision search requires a nonempty query.');
    }
    final decisions = _stored();
    final successors = _supersession(decisions);
    return [
      for (final decision in decisions.values)
        if (decision.matches(term, successors[decision.id]))
          decision.summary(successors[decision.id]),
    ];
  }

  /// Reads a decision and its effective lifecycle status.
  Map<String, Object?> inspect(String id, {bool verifyLinks = false}) {
    _Decision.checkId(id, 'Decision ID');
    final decisions = _stored();
    final decision = decisions[id];
    if (decision == null) throw FormatException('Decision $id was not found.');
    final successors = _supersession(decisions);
    return {
      ...decision.document,
      ...decision.summary(successors[id]),
      if (verifyLinks) 'link_verification': _verifyLinks(decision, decisions),
    };
  }

  Map<String, Object?> _verifyLinks(
    _Decision decision,
    Map<String, _Decision> records,
  ) {
    final features = FeatureService(project);
    late final config = _effectiveConfig();
    late final guidance = config == null
        ? null
        : GuidanceService(project.root, config);
    late final ruleStatuses = guidance?.ruleReferenceStatuses(
      decision.links['rules']!,
    );
    late final skillStatuses = guidance?.skillReferenceStatuses(
      decision.links['skills']!,
    );
    late final templateEvidence = _templateReferenceEvidence(
      config,
      decision.links['templates']!,
    );
    final references = <Map<String, String>>[
      for (final id in decision.document['related'] as List<String>)
        {
          'kind': 'related',
          'reference': id,
          if (records[id] case final record?) ...{
            'status': 'resolved',
            'path': record.path,
          } else
            'status': 'missing',
        },
      for (final entry in decision.links.entries)
        for (final reference in entry.value)
          {
            'kind': entry.key,
            'reference': reference,
            if (entry.key == 'features')
              ...features.referenceEvidence(reference)
            else if (entry.key == 'rules') ...{
              'status': ruleStatuses?[reference] ?? 'unavailable_catalog',
              'source': 'effective_rule_catalog',
              if (ruleStatuses?[reference] == 'resolved')
                ...RuleCatalog.activeProvenance(config!, reference),
            } else if (entry.key == 'skills') ...{
              'status': skillStatuses?[reference] ?? 'unavailable_catalog',
              'source': 'active_skill_catalog',
            } else if (entry.key == 'templates') ...{
              if (templateEvidence?[reference] case final evidence?)
                ...evidence
              else ...{
                'status': 'unavailable_catalog',
                'source': 'effective_generator_catalog',
              },
            } else
              'status': 'unsupported',
          },
    ];
    return {
      'status': references.every((item) => item['status'] == 'resolved')
          ? 'complete'
          : 'partial',
      'references': references,
    };
  }

  Map<String, dynamic>? _effectiveConfig() {
    try {
      return ProfileCatalog(project).effectiveConfig(project.config());
    } on FormatException {
      return null;
    } on FileSystemException {
      return null;
    }
  }

  Map<String, Map<String, String>>? _templateReferenceEvidence(
    Map<String, dynamic>? config,
    List<String> references,
  ) {
    if (config == null) return null;
    try {
      final catalog = GenerationService(project.root, config);
      final generatorIds = {
        for (final reference in references)
          if (GenerationService.logicalTemplateId(reference) case final id?)
            reference: id,
      };
      final statuses = catalog.templateReferenceStatuses([
        for (final reference in references)
          if (!generatorIds.containsKey(reference)) reference,
      ]);
      return {
        for (final reference in references)
          reference: switch (generatorIds[reference]) {
            final id? => catalog.logicalTemplateReferenceEvidence(id),
            null => {
              'status': statuses[reference]!,
              'source': 'effective_generator_catalog',
            },
          },
      };
    } on FormatException {
      return null;
    }
  }

  /// Selects effective accepted decisions with an exact feature reference.
  ({
    int recordsRead,
    List<Map<String, Object?>> decisions,
    List<Map<String, Object?>> rejectedDecisions,
  })
  forFeature(String feature, {bool planning = false}) {
    if (validateRelativePath(feature).length != 2) {
      throw const FormatException('A feature reference must use scope/name.');
    }
    final records = _stored();
    final successors = _supersession(records);
    return (
      recordsRead: records.length,
      decisions: [
        for (final decision in records.values)
          if (decision.status == 'accepted' &&
              !successors.containsKey(decision.id) &&
              decision.linksFeature(feature))
            {
              ...decision.document,
              ...decision.summary(null),
              if (planning)
                'link_verification': _verifyLinks(decision, records),
            },
      ],
      rejectedDecisions: [
        if (planning)
          for (final decision in records.values)
            if (decision.status == 'rejected' && decision.linksFeature(feature))
              {...decision.document, ...decision.summary(null)},
      ],
    );
  }

  Map<String, _Decision> _stored() {
    final directory = project.resolve(_directory);
    switch (FileSystemEntity.typeSync(directory, followLinks: false)) {
      case FileSystemEntityType.notFound:
        return {};
      case FileSystemEntityType.directory:
        break;
      default:
        throw const FormatException('Expected an ADR manifest directory.');
    }
    final manifests =
        Directory(directory)
            .listSync(followLinks: false)
            .map((entry) => p.basename(entry.path))
            .where(
              (name) => const {
                '.yaml',
                '.yml',
              }.contains(p.extension(name).toLowerCase()),
            )
            .toList()
          ..sort((first, second) {
            final width = first.length.compareTo(second.length);
            return width == 0 ? first.compareTo(second) : width;
          });
    return {
      for (final name in manifests)
        _Decision.checkId(p.basenameWithoutExtension(name), 'ADR filename'):
            _readManifest(name),
    };
  }

  _Decision _readManifest(String name) {
    if (!name.endsWith('.yaml')) {
      throw const FormatException(
        'ADR filenames must use the .yaml extension.',
      );
    }
    final path = '$_directory/$name';
    final decision = _read(path, stored: true);
    if (decision.path != path) {
      throw FormatException('Stored decision ID must match its path: $path.');
    }
    return decision;
  }

  _Decision _read(String relativePath, {bool stored = false}) {
    _Decision.text(relativePath, 'ADR source path');
    final source = project.resolve(relativePath);
    try {
      final document = readYamlObject(File(source));
      _checkExpandedText(document);
      return _Decision.parse(project, document, stored: stored);
    } on YamlException {
      throw FormatException('Invalid ADR YAML in $relativePath.');
    } on FormatException catch (error) {
      throw FormatException('${error.message} (in $relativePath)');
    }
  }

  static void _checkExpandedText(Map<String, dynamic> document) {
    // YAML aliases can repeat a large string without taking more source bytes.
    var remaining = _maxDocumentBytes;
    void count(Object? value) {
      switch (value) {
        case String():
          remaining -= value.length;
          if (remaining < 0) {
            throw const FormatException(
              'Expanded ADR text exceeds the document size limit.',
            );
          }
        case Map():
          for (final entry in value.entries) {
            count(entry.key);
            count(entry.value);
          }
        case List():
          for (final item in value) {
            count(item);
          }
      }
    }

    count(document);
  }

  static Map<String, String> _supersession(Map<String, _Decision> decisions) {
    final successors = <String, String>{};
    for (final decision in decisions.values) {
      for (final priorId in decision.supersedes) {
        final prior = decisions[priorId];
        if (prior == null || prior.status != 'accepted') {
          throw FormatException(
            '${decision.id} supersedes $priorId, which must be an existing '
            'accepted decision.',
          );
        }
        if (decision.date.compareTo(prior.date) < 0) {
          throw FormatException(
            '${decision.id} is dated before the decision it supersedes, '
            '$priorId.',
          );
        }
        final existing = successors[priorId];
        if (existing != null) {
          throw FormatException(
            '$priorId is superseded by both $existing and ${decision.id}.',
          );
        }
        successors[priorId] = decision.id;
      }
    }
    final checked = <String>{};
    for (final id in successors.keys) {
      final chain = <String>{};
      String? current = id;
      while (current != null && !checked.contains(current)) {
        if (!chain.add(current)) {
          throw FormatException(
            'ADR supersession contains a cycle at $current.',
          );
        }
        current = successors[current];
      }
      checked.addAll(chain);
    }
    return successors;
  }
}

final class _Decision {
  _Decision(this.document);

  factory _Decision.parse(
    Project project,
    Map<String, dynamic> input, {
    required bool stored,
  }) {
    const fields = {
      'schema_version',
      'id',
      'title',
      'date',
      'status',
      'context',
      'decision',
      'rationale',
      'alternatives',
      'related',
      'supersedes',
      'links',
    };
    if (input.keys.any((key) => !fields.contains(key))) {
      throw const FormatException('Unsupported fields in decision manifest.');
    }
    final version = input['schema_version'];
    if (version is! int || version != 1) {
      throw const FormatException('Expected ADR schema_version: 1.');
    }
    final id = checkId(input['id'], 'Decision ID');
    final date = input['date'];
    final parsedDate = date is String && _date.hasMatch(date)
        ? DateTime.tryParse('${date}T00:00:00Z')
        : null;
    if (parsedDate == null ||
        !parsedDate.toIso8601String().startsWith('${date}T')) {
      throw const FormatException(
        'Decision date must be a valid YYYY-MM-DD date.',
      );
    }
    final status = input['status'];
    if (!const {'proposed', 'accepted', 'rejected'}.contains(status)) {
      throw const FormatException(
        'Decision status must be proposed, accepted, or rejected.',
      );
    }
    final alternatives = input['alternatives'];
    if (alternatives is! List) {
      throw const FormatException('alternatives must be a list of strings.');
    }
    final supersedes = _ids(input['supersedes'], 'supersedes', id);
    if (supersedes.isNotEmpty && status != 'accepted') {
      throw const FormatException(
        'Only accepted decisions can supersede an ADR.',
      );
    }
    return _Decision({
      'schema_version': version,
      'id': id,
      'title': text(input['title'], 'title'),
      'date': date,
      'status': status,
      'context': text(input['context'], 'context'),
      'decision': text(input['decision'], 'decision'),
      'rationale': text(input['rationale'], 'rationale'),
      'alternatives': [
        for (final value in alternatives) text(value, 'alternatives'),
      ],
      'related': _ids(input['related'], 'related', id),
      'supersedes': supersedes,
      'links': _links(project, input['links'], stored: stored),
    });
  }

  final Map<String, Object?> document;

  String get id => document['id'] as String;
  String get status => document['status'] as String;
  String get date => document['date'] as String;
  List<String> get supersedes => document['supersedes'] as List<String>;
  Map<String, List<String>> get links =>
      document['links'] as Map<String, List<String>>;
  String get path => '${DecisionService._directory}/$id.yaml';
  bool linksFeature(String feature) =>
      links['features']?.contains(feature) ?? false;

  Map<String, Object?> summary(String? successor) => {
    'id': id,
    'title': document['title'],
    'date': date,
    'status': successor == null ? status : 'superseded',
    if (successor != null) 'recorded_status': status,
    if (successor != null) 'superseded_by': successor,
    'path': path,
  };

  bool matches(String term, String? successor) => [
    id,
    status,
    date,
    for (final field in ['title', 'context', 'decision', 'rationale'])
      document[field] as String,
    ...document['alternatives'] as List<String>,
    ...document['related'] as List<String>,
    ...supersedes,
    for (final refs in (document['links'] as Map<String, List<String>>).values)
      ...refs,
    if (successor != null) ...['superseded', successor],
  ].any((value) => value.toLowerCase().contains(term));

  static final _id = RegExp(r'^ADR-(?:00[1-9]|0[1-9][0-9]|[1-9][0-9]{2,})$');
  static final _date = RegExp(r'^[0-9]{4}-[0-9]{2}-[0-9]{2}$');
  static final _credential = RegExp(
    r'\b(?:gh[pousr]_[a-z0-9_]{20,}|github_pat_[a-z0-9_]{20,}|'
    r'xox[baprs]-[a-z0-9-]{12,}|figd_[a-z0-9_-]{20,}|sk-[a-z0-9_-]{20,})\b|'
    r'\bbearer\s+[a-z0-9_./+~-]{20,}|'
    r'\b(?:password|api[_ -]?key|(?:access|refresh|api)[_ -]?token|client[_ -]?secret)'
    r'''\s*[:=]\s*["']?[^\s"',;]{4,}|https?://[^/:\s@]+:[^/\s@]+@''',
    caseSensitive: false,
  );

  static String checkId(Object? input, String field) {
    if (input is! String || !_id.hasMatch(input)) {
      throw FormatException(
        '$field must use the ADR-NNN format (e.g. ADR-001).',
      );
    }
    return input;
  }

  static String text(Object? input, String field) {
    if (input is! String || input.trim().isEmpty) {
      throw FormatException('$field must contain nonempty text.');
    }
    if (_credential.hasMatch(input) ||
        secretFindings(input, field).isNotEmpty) {
      throw FormatException('$field contains a possible live credential.');
    }
    return input;
  }

  static List<String> _ids(Object? input, String field, String id) {
    final seen = <String>{};
    for (final entry in stringList(input, field)) {
      final reference = checkId(entry, field);
      if (reference == id || !seen.add(reference)) {
        throw FormatException(
          '$field must contain distinct IDs other than $id.',
        );
      }
    }
    return seen.toList();
  }

  static Map<String, List<String>> _links(
    Project project,
    Object? input, {
    required bool stored,
  }) {
    const kinds = ['rules', 'skills', 'templates', 'features'];
    if (input == null) return {};
    if (input is! Map || input.keys.any((key) => !kinds.contains(key))) {
      throw const FormatException(
        'links must map rule, skill, template or feature categories to lists.',
      );
    }
    return {
      for (final kind in kinds)
        if (input.containsKey(kind))
          kind: _references(input[kind], 'links.$kind', (reference) {
            if (kind == 'templates' &&
                GenerationService.logicalTemplateId(reference) != null) {
              return;
            }
            // Stored paths identify catalog entries even when the target
            // later becomes unsafe. The catalog reports that evidence.
            if (stored && (kind == 'skills' || kind == 'templates')) {
              validateRelativePath(reference);
            } else {
              project.resolve(reference);
            }
          }),
    };
  }

  static List<String> _references(
    Object? input,
    String field,
    void Function(String) checkPath,
  ) {
    if (input is! List) {
      throw FormatException('$field must be a list of references.');
    }
    final seen = <String>{};
    final references = <String>[];
    for (final entry in input) {
      final reference = text(entry, field);
      if (reference != reference.trim() || !seen.add(reference)) {
        throw FormatException(
          '$field must contain distinct unpadded references.',
        );
      }
      checkPath(reference);
      references.add(reference);
    }
    return references;
  }
}
