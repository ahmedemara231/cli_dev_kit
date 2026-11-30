import 'package:flutter_devkit/src/dependency_impact.dart';
import 'package:test/test.dart';

const _target = 'package:demo/core/target.dart';
const _reader = 'package:demo/core/reader.dart';
const _writer = 'package:demo/core/writer.dart';
const _feature = 'package:demo/core/feature.dart';
const _other = 'package:demo/core/other.dart';
const _external = 'package:external/api.dart';

Map<String, Object?> _declaration(
  String library,
  String name, {
  List<String> imports = const [],
  String? source,
}) => {
  'id': '$library#$name',
  'name': name,
  'library_uri': library,
  'source': source ?? 'lib/core/${library.split('/').last}',
  'library_dependencies': imports,
};

Map<String, Object?> _report(
  List<Map<String, Object?>> symbols, {
  List<Map<String, Object?>> findings = const [],
}) => {
  'roots': ['lib/core'],
  'symbols': symbols,
  'findings': findings,
};

Map<String, Object?> _node(String id) => {
  'id': id,
  'sources': ['lib/core/${id.split('/').last}'],
};

void main() {
  test('separates direct and indirect importers in stable library order', () {
    final declarations = [
      _declaration(_target, 'Store'),
      _declaration(_reader, 'Reader', imports: [_target, _target, _external]),
      _declaration(_writer, 'Writer', imports: [_target, _reader]),
      _declaration(_feature, 'Feature', imports: [_writer]),
      _declaration(_other, 'Other', imports: ['dart:core']),
    ];
    final findings = [
      {'source': 'lib/core/incomplete.dart', 'status': 'analysis_errors'},
    ];

    final impact = DependencyImpact.fromInfrastructure(
      _report(declarations, findings: findings),
      'Store',
    );
    expect(impact['status'], 'resolved');
    expect(impact['symbol'], {
      'id': '$_target#Store',
      'name': 'Store',
      'library_uri': _target,
      'source': 'lib/core/target.dart',
    });
    expect(impact['direct'], [_node(_reader), _node(_writer)]);
    expect(impact['transitive'], [_node(_feature)]);
    expect(impact['roots'], ['lib/core']);
    expect(impact['findings'], findings);
    expect(impact['outside_scope'], [
      {'from': _reader, 'to': _external},
    ]);
    expect(
      DependencyImpact.fromInfrastructure(
        _report(declarations.reversed.toList(), findings: findings),
        'Store',
      ),
      impact,
    );
  });

  test('qualified IDs disambiguate identical symbol names', () {
    final report = _report([
      _declaration(_target, 'Store'),
      _declaration(_writer, 'Store', imports: [_target]),
    ]);
    final ambiguous = DependencyImpact.fromInfrastructure(report, 'Store');
    expect(ambiguous['status'], 'ambiguous');
    expect((ambiguous['candidates'] as List).map((row) => (row as Map)['id']), [
      '$_target#Store',
      '$_writer#Store',
    ]);
    expect(ambiguous['direct'], isEmpty);
    expect(ambiguous['transitive'], isEmpty);

    final selected = DependencyImpact.fromInfrastructure(
      report,
      '$_target#Store',
    );
    expect(selected['status'], 'resolved');
    expect(selected['direct'], [_node(_writer)]);
    expect(selected['transitive'], isEmpty);
  });

  test('preserves multiple source candidates for a reused URI', () {
    final report = _report([
      _declaration(_target, 'Store', source: 'packages/z/lib/target.dart'),
      _declaration(_target, 'Store', source: 'packages/a/lib/target.dart'),
    ]);
    final impact = DependencyImpact.fromInfrastructure(
      report,
      '$_target#Store',
    );
    expect(impact['status'], 'ambiguous');
    expect(
      (impact['candidates'] as List).map((row) => (row as Map)['source']),
      ['packages/a/lib/target.dart', 'packages/z/lib/target.dart'],
    );
  });

  test(
    'cycles and self-imports cannot add the target or duplicate libraries',
    () {
      final impact = DependencyImpact.fromInfrastructure(
        _report([
          _declaration(_target, 'Store', imports: [_target, _reader]),
          _declaration(_reader, 'Reader', imports: [_target, _writer]),
          _declaration(_writer, 'Writer', imports: [_reader, _feature]),
          _declaration(_feature, 'Feature', imports: [_writer]),
        ]),
        'Store',
      );
      expect(impact['direct'], [_node(_reader)]);
      expect(impact['transitive'], [_node(_feature), _node(_writer)]);
    },
  );

  test('keeps missing-symbol evidence inside the indexed scope', () {
    final report = _report([
      _declaration(_target, 'Store', imports: [_external]),
    ]);
    final missing = DependencyImpact.fromInfrastructure(report, 'store');
    expect(missing['status'], 'missing');
    expect(missing['candidates'], isEmpty);
    expect(missing['direct'], isEmpty);
    expect(missing['transitive'], isEmpty);
    expect(missing['outside_scope'], isEmpty);
    expect(missing['limitations'], isNotEmpty);

    final found = DependencyImpact.fromInfrastructure(report, 'Store');
    expect(found['outside_scope'], [
      {'from': _target, 'to': _external},
    ]);
    expect(found['direct'], isEmpty);
    expect(found['transitive'], isEmpty);
    expect(
      () => DependencyImpact.fromInfrastructure(report, '  '),
      throwsFormatException,
    );
  });
}
