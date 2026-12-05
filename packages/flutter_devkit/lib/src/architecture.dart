import 'dart:io';

import 'package:path/path.dart' as p;

import 'guidance.dart';
import 'infrastructure.dart';
import 'profiles.dart';
import 'project.dart';
import 'security.dart';

/// Describes local architecture evidence available to a project reviewer.
final class ArchitectureService {
  ArchitectureService(this.project);

  final Project project;

  static const _limit = 128;
  static final _packageName = RegExp(r'^[a-z_][a-z0-9_]{0,63}$');
  static final _identifier = RegExp(r'^[A-Za-z0-9_$][A-Za-z0-9_.$-]{0,127}$');

  Future<Map<String, Object?>> discover() async {
    final findings = <Map<String, Object?>>[];
    final candidates = project.infrastructureCandidates();
    final pubspec = _pubspec(findings);
    final config = _config(findings);
    final roots = _paths(config, 'infrastructure_roots', findings);
    final protected = _paths(config, 'protected_paths', findings);
    final rules = _ruleIds(config, findings);
    final core = await _coreEvidence(config, roots, findings);

    return {
      'observed': {
        'library_roots': [
          for (final path in ['lib', 'lib/src'])
            if (_isDirectory(path)) path,
        ],
        'infrastructure_candidates': candidates,
        if (pubspec != null) 'pubspec': pubspec,
        'configured_roots': roots,
        'protected_paths': protected,
        'configured_rule_ids': rules,
        ...core,
      },
      'inferred_conventions': [
        if (candidates.isNotEmpty)
          {
            'kind': 'infrastructure_directory_names',
            'paths': candidates,
            'interpretation': 'These directory names may indicate shared code.',
          },
      ],
      'findings': [
        ...findings.take(findings.length > _limit ? _limit - 1 : _limit),
        if (findings.length > _limit) _finding('project', 'findings_truncated'),
      ],
      'limitations': [
        'Layout checks cover lib, lib/src and common infrastructure directory names.',
        'Dependency names describe declarations in pubspec.yaml.',
        'Symbol and role evidence uses the existing configured local infrastructure discovery.',
        'Rule identifiers represent configured definitions. Rule execution and architecture approval require separate evidence.',
        'Each report section has a $_limit-entry limit. Identifier and path checks may omit unsafe values.',
      ],
    };
  }

  bool _isDirectory(String path) {
    try {
      return FileSystemEntity.typeSync(
            project.resolve(path),
            followLinks: false,
          ) ==
          FileSystemEntityType.directory;
    } on FormatException {
      return false;
    }
  }

  Map<String, Object?>? _pubspec(List<Map<String, Object?>> findings) {
    const source = 'pubspec.yaml';
    final document = _readDocument(source, 'pubspec', findings, readYamlObject);
    if (document == null) return null;
    final name = document['name'];
    final validName = _safeName(name, _packageName);
    if (!validName) findings.add(_finding(source, 'invalid_package_name'));
    return {
      if (validName) 'name': name,
      'dependency_names': _dependencies(document, 'dependencies', findings),
      'dev_dependency_names': _dependencies(
        document,
        'dev_dependencies',
        findings,
      ),
      'dependency_override_names': _dependencies(
        document,
        'dependency_overrides',
        findings,
      ),
    };
  }

  List<String> _dependencies(
    Map<String, dynamic> document,
    String field,
    List<Map<String, Object?>> findings,
  ) {
    const source = 'pubspec.yaml';
    if (!document.containsKey(field)) return [];
    final entries = document[field];
    if (entries is! Map) {
      findings.add({
        ..._finding(source, 'invalid_dependency_mapping'),
        'field': field,
      });
      return [];
    }
    final names =
        entries.keys
            .where((name) => _safeName(name, _packageName))
            .cast<String>()
            .toList()
          ..sort();
    if (names.length < entries.length) {
      findings.add({
        ..._finding(source, 'dependency_names_omitted'),
        'field': field,
      });
    }
    return _bounded(names, source, field, findings);
  }

  Map<String, dynamic> _config(List<Map<String, Object?>> findings) {
    final document = _readDocument(
      configurationFile,
      'configuration',
      findings,
      (_) => project.config(),
    );
    if (document == null) return {};
    try {
      return ProfileCatalog(project).effectiveConfig(document);
    } on Exception catch (error) {
      if (!_isDocumentError(error)) rethrow;
      findings.add(_finding(configurationFile, 'invalid_profile'));
      return document;
    }
  }

  Map<String, dynamic>? _readDocument(
    String source,
    String category,
    List<Map<String, Object?>> findings,
    Map<String, dynamic> Function(File) read,
  ) {
    final path = p.join(project.path, source);
    final type = FileSystemEntity.typeSync(path, followLinks: false);
    if (type == FileSystemEntityType.notFound) {
      findings.add(_finding(source, 'missing_$category', severity: 'info'));
      return null;
    }
    if (type == FileSystemEntityType.file) {
      try {
        return read(File(path));
      } on Exception catch (error) {
        if (!_isDocumentError(error)) rethrow;
      }
    }
    findings.add(_finding(source, 'invalid_$category'));
    return null;
  }

  List<String> _paths(
    Map<String, dynamic> config,
    String field,
    List<Map<String, Object?>> findings,
  ) {
    final paths = stringList(config[field], field).toSet();
    final safe = paths.where(_safePath).toList()..sort();
    if (safe.length < paths.length) {
      findings.add({
        ..._finding(configurationFile, 'paths_omitted'),
        'field': field,
      });
    }
    return _bounded(safe, configurationFile, field, findings);
  }

  List<String> _ruleIds(
    Map<String, dynamic> config,
    List<Map<String, Object?>> findings,
  ) {
    try {
      final rules = GuidanceService(project.root, config).listRules();
      final ids =
          rules
              .map((rule) => rule['id'])
              .where((id) => _safeName(id, _identifier))
              .cast<String>()
              .toList()
            ..sort();
      if (ids.length < rules.length) {
        findings.add(_finding(configurationFile, 'rule_ids_omitted'));
      }
      return _bounded(ids, configurationFile, 'configured_rule_ids', findings);
    } on FormatException {
      findings.add(_finding(configurationFile, 'invalid_rules'));
      return [];
    }
  }

  Future<Map<String, Object?>> _coreEvidence(
    Map<String, dynamic> config,
    List<String> roots,
    List<Map<String, Object?>> findings,
  ) async {
    const section = 'configured_infrastructure';
    final Map<String, Object?> evidence;
    try {
      evidence = await InfrastructureService(project, {
        ...config,
        'infrastructure_roots': roots,
      }).discover();
    } on Exception catch (error) {
      if (!_isDocumentError(error)) rethrow;
      findings.add(_finding(section, 'infrastructure_unavailable'));
      return {'symbols': <Object>[], 'roles': <Object>[]};
    }

    for (final finding
        in (evidence['findings'] as List).cast<Map<String, Object?>>()) {
      final source = finding['source'];
      findings.add({
        ..._finding(
          _safePath(source) ? source as String : section,
          finding['status'] as String,
        ),
        if (finding['codes'] case final List<String> codes)
          'codes': codes.take(_limit).toList(),
      });
    }

    final symbols = <Map<String, Object?>>[];
    final origins = <Object?, Map<String, Object?>>{};
    for (final symbol
        in (evidence['symbols'] as List).cast<Map<String, Object?>>()) {
      if (!_safeName(symbol['name'], _identifier) ||
          !_safePath(symbol['source'])) {
        continue;
      }
      final origin = {'source': symbol['source'], 'line': symbol['line']};
      symbols.add({'name': symbol['name'], 'kind': symbol['kind'], ...origin});
      origins[symbol['id']] = origin;
    }

    final roles = <Map<String, Object?>>[];
    for (final role
        in (evidence['roles'] as List).cast<Map<String, Object?>>()) {
      final name = role['role'];
      final symbol = role['symbol'];
      final status = role['status'] as String;
      if (status != 'resolved') {
        findings.add({
          ..._finding(section, 'role_$status'),
          if (_safeName(name, _identifier)) 'role': name,
        });
      }
      if (_safeName(name, _identifier) && _safeName(symbol, _identifier)) {
        roles.add({
          'role': name,
          'symbol': symbol,
          'status': status,
          ...?origins[role['contract_id']],
        });
      }
    }
    return {
      'symbols': _bounded(symbols, section, 'symbols', findings),
      'roles': _bounded(roles, section, 'roles', findings),
    };
  }

  static List<T> _bounded<T>(
    List<T> entries,
    String source,
    String field,
    List<Map<String, Object?>> findings,
  ) {
    if (entries.length <= _limit) return entries;
    findings.add({
      ..._finding(source, 'entries_truncated'),
      'field': field,
      'limit': _limit,
    });
    return entries.take(_limit).toList();
  }

  static Map<String, Object?> _finding(
    String source,
    String status, {
    String severity = 'warning',
  }) => {'source': source, 'status': status, 'severity': severity};

  static bool _isDocumentError(Exception error) =>
      error is FormatException || error is FileSystemException;

  static bool _safeName(Object? value, RegExp pattern) =>
      value is String &&
      pattern.matchAsPrefix(value)?.end == value.length &&
      secretFindings(value, '').isEmpty;

  static bool _safePath(Object? value) {
    if (value is! String ||
        value.length > 512 ||
        secretFindings(value, '').isNotEmpty) {
      return false;
    }
    try {
      validateRelativePath(value);
      return true;
    } on FormatException {
      return false;
    }
  }
}
