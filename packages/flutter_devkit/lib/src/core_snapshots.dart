import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import 'project.dart';

/// Prepares and compares immutable snapshots of resolved core contracts.
final class CoreSnapshots {
  CoreSnapshots(this.project);

  final Project project;

  static const _directory = '.devkit/registry/core';
  static final _identifier = RegExp(
    r'^(?:[a-z][a-z0-9]*(?:_[a-z0-9]+)*|[0-9a-f]{64})$',
  );

  Map<String, String> create(String id, Map<String, Object?> report) {
    final path = _path(id);
    final snapshot = {'schema_version': 1, 'report': report};
    late final String contents;
    try {
      contents = const JsonEncoder.withIndent('  ').convert(snapshot);
    } on JsonUnsupportedObjectError {
      throw const FormatException(
        'Core snapshot data must be JSON compatible.',
      );
    }
    _decode(utf8.encode(contents), id);
    return {path: '$contents\n'};
  }

  List<String> list() {
    final directory = Directory(project.resolve(_directory));
    if (!directory.existsSync()) return [];
    return [
      for (final file in directory.listSync(followLinks: false))
        if (file is File && p.extension(file.path) == '.json')
          if (p.basenameWithoutExtension(file.path) case final id
              when _identifier.hasMatch(id))
            id,
    ]..sort();
  }

  Map<String, Object?> diff(String before, String after) {
    final earlier = _read(before);
    final later = _read(after);
    final symbols = _compare(
      earlier.symbols,
      later.symbols,
      ignoredFields: const {'line'},
    );
    final roles = _compare(earlier.roles, later.roles);
    final modifiedSymbols = {
      ...symbols.added,
      ...symbols.removed,
      ...symbols.changed.keys,
    };
    final affectedRoles = {
      ...roles.added,
      ...roles.removed,
      ...roles.changed.keys,
      for (final snapshot in [earlier, later])
        for (final entry in snapshot.roles.entries)
          if ((entry.value['candidates'] as List).any(modifiedSymbols.contains))
            entry.key,
    }.toList()..sort();
    return {
      'before': {'id': before, 'sha256': earlier.sha256},
      'after': {'id': after, 'sha256': later.sha256},
      'symbols': symbols.toJson(),
      'roles': roles.toJson(),
      'affected_roles': affectedRoles,
      'roots_changed': !_same('roots', earlier.roots, later.roots),
      'finding_counts': {
        'before': earlier.findings.length,
        'after': later.findings.length,
      },
      'limitations': [
        'Comparison covers captured declarations and role mappings.',
        'Removed IDs can reflect analysis gaps, root changes, or a declaration move.',
        'Usage impact and source compatibility require separate evidence.',
        ...{...earlier.limitations, ...later.limitations},
      ],
    };
  }

  _Snapshot _read(String id) {
    final path = project.resolve(_path(id));
    final file = File(path);
    if (!file.existsSync()) {
      throw FormatException('Core snapshot does not exist: $id.');
    }
    return _decode(file.readAsBytesSync(), id);
  }

  String _path(String id) {
    if (!_identifier.hasMatch(id)) {
      throw const FormatException(
        'Core snapshot IDs must be lower snake case or 64 lowercase hex digits.',
      );
    }
    final path = '$_directory/$id.json';
    validateRelativePath(path);
    return path;
  }
}

typedef _Row = Map<String, Object?>;

final class _Snapshot {
  _Snapshot({
    required this.sha256,
    required this.roots,
    required this.symbols,
    required this.roles,
    required this.findings,
    required this.limitations,
  });

  final String sha256;
  final List<String> roots;
  final Map<String, _Row> symbols;
  final Map<String, _Row> roles;
  final List<_Row> findings;
  final List<String> limitations;
}

_Snapshot _decode(List<int> bytes, String id) {
  late final Object? decoded;
  try {
    decoded = jsonDecode(utf8.decode(bytes));
  } on FormatException {
    throw FormatException('Invalid core snapshot JSON: $id.');
  }
  if (decoded is! Map<String, Object?>) {
    throw FormatException('Invalid core snapshot object: $id.');
  }
  if (decoded['schema_version'] is! int || decoded['schema_version'] != 1) {
    throw FormatException('Unsupported core snapshot schema: $id.');
  }
  final report = decoded['report'];
  if (report is! Map<String, Object?>) {
    throw FormatException('Core snapshot is missing its report: $id.');
  }

  final symbols = _indexRows(report['symbols'], 'id', 'symbols');
  for (final row in symbols.values) {
    _validateSignature(row);
    for (final key in ['library_uri', 'source']) {
      _nonempty(row[key], 'symbols.$key');
    }
    validateRelativePath(row['source']! as String);
    _strings(row['import_uris'], 'symbols.import_uris');
  }

  final roles = _indexRows(report['roles'], 'role', 'roles');
  for (final row in roles.values) {
    _nonempty(row['symbol'], 'roles.symbol');
    final candidates = _strings(row['candidates'], 'roles.candidates');
    if (candidates.toSet().length != candidates.length ||
        candidates.any((id) => !symbols.containsKey(id))) {
      throw const FormatException('Invalid core snapshot role candidates.');
    }
    final status = row['status'];
    final contract = row['contract_id'];
    final validStatus = switch (status) {
      'resolved' => candidates.length == 1 && contract == candidates.single,
      'not_importable' => candidates.length == 1 && contract == null,
      'ambiguous' => candidates.length > 1 && contract == null,
      'missing' => candidates.isEmpty && contract == null,
      _ => false,
    };
    if (!validStatus) {
      throw const FormatException('Invalid core snapshot role resolution.');
    }
  }

  return _Snapshot(
    sha256: sha256.convert(bytes).toString(),
    roots: _strings(report['roots'], 'roots'),
    symbols: symbols,
    roles: roles,
    findings: _rows(report['findings'], 'findings'),
    limitations: _strings(report['limitations'], 'limitations'),
  );
}

void _validateSignature(_Row row) {
  _nonempty(row['name'], 'signature.name');
  _nonempty(row['kind'], 'signature.kind');
  for (final key in [
    'methods',
    'constructors',
    'fields',
    'getters',
    'setters',
  ]) {
    if (!row.containsKey(key)) continue;
    for (final member in _rows(row[key], 'signature.$key')) {
      _validateSignature(member);
    }
  }
  for (final key in ['parameters', 'type_parameters']) {
    if (!row.containsKey(key)) continue;
    for (final parameter in _rows(row[key], 'signature.$key')) {
      _nonempty(parameter['name'], '$key.name');
      if (key == 'parameters') _nonempty(parameter['type'], '$key.type');
    }
  }
}

List<String> _strings(Object? value, String field) {
  if (value is! List) {
    throw FormatException('Expected a core snapshot string list: $field.');
  }
  return [for (final item in value) _nonempty(item, field)];
}

String _nonempty(Object? value, String field) {
  if (value is String && value.trim().isNotEmpty) return value;
  throw FormatException('Expected a core snapshot string: $field.');
}

List<_Row> _rows(Object? value, String field) {
  if (value is! List || value.any((item) => item is! _Row)) {
    throw FormatException('Expected a core snapshot object list: $field.');
  }
  return value.cast<_Row>();
}

Map<String, _Row> _indexRows(Object? value, String key, String field) {
  final index = <String, _Row>{};
  for (final row in _rows(value, field)) {
    final id = _nonempty(row[key], '$field.$key');
    if (index.containsKey(id)) {
      throw FormatException('Duplicate identifier in core snapshot $field.');
    }
    index[id] = row;
  }
  return index;
}

final class _Difference {
  _Difference(this.added, this.removed, this.changed);

  final List<String> added;
  final List<String> removed;
  final Map<String, List<String>> changed;

  Map<String, Object?> toJson() => {
    'added': added,
    'removed': removed,
    'changed': [
      for (final entry in changed.entries)
        {'id': entry.key, 'fields': entry.value},
    ],
  };
}

_Difference _compare(
  Map<String, _Row> before,
  Map<String, _Row> after, {
  Set<String> ignoredFields = const {},
}) {
  final ids = {...before.keys, ...after.keys}.toList()..sort();
  final added = <String>[];
  final removed = <String>[];
  final changed = <String, List<String>>{};
  for (final id in ids) {
    final earlier = before[id];
    final later = after[id];
    if (earlier == null) {
      added.add(id);
    } else if (later == null) {
      removed.add(id);
    } else {
      final keys = {...earlier.keys, ...later.keys}.difference(ignoredFields);
      final fields = [
        for (final key in keys)
          if (earlier.containsKey(key) != later.containsKey(key) ||
              !_same(key, earlier[key], later[key]))
            key,
      ]..sort();
      if (fields.isNotEmpty) changed[id] = fields;
    }
  }
  return _Difference(added, removed, changed);
}

const _unorderedFields = {
  'candidates',
  'constructors',
  'fields',
  'getters',
  'import_uris',
  'interfaces',
  'library_dependencies',
  'methods',
  'roots',
  'setters',
};

bool _same(String key, Object? before, Object? after) =>
    jsonEncode(_canonical(before, key)) == jsonEncode(_canonical(after, key));

Object? _canonical(Object? value, String field) {
  if (value is _Row) {
    return <String, Object?>{
      for (final key in value.keys.toList()..sort())
        key: _canonical(value[key], key),
    };
  }
  if (value is List) {
    final items = [for (final item in value) _canonical(item, '')];
    if (_unorderedFields.contains(field)) {
      items.sort((a, b) => jsonEncode(a).compareTo(jsonEncode(b)));
    }
    return items;
  }
  return value;
}
