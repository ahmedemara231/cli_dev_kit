import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/dependency_graph.dart';
import 'package:flutter_devkit/src/infrastructure.dart';
import 'package:flutter_devkit/src/project.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

Map<String, Object?> report(
  List<Map<String, Object?>> symbols, {
  List<String> roots = const ['lib/core'],
  List<Map<String, Object?>> findings = const [],
}) => {'roots': roots, 'symbols': symbols, 'findings': findings};

Map<String, Object?> declaration(
  String library,
  List<String> imports, {
  String? source,
  List<String>? exports,
}) => {
  'library_uri': library,
  'source': source ?? 'lib/${library.split('/').last}',
  'library_dependencies': imports,
  if (exports != null) 'library_exports': exports,
};

Map<String, String> edge(String from, String to) => {'from': from, 'to': to};

void main() {
  test('deduplicates edges and finds strongly connected groups in order', () {
    const a = 'package:demo/a.dart';
    const b = 'package:demo/b.dart';
    const c = 'package:demo/c.dart';
    const d = 'package:demo/d.dart';
    const e = 'package:demo/e.dart';
    const f = 'package:demo/f.dart';
    const isolated = 'project:lib/isolated.dart';
    const external = 'package:external/helper.dart';
    const sdk = 'dart:core';
    final symbols = [
      declaration(isolated, []),
      declaration(f, [f, f]),
      declaration(e, [d]),
      declaration(d, [e]),
      declaration(c, [sdk, a, external]),
      declaration(b, [c]),
      declaration(a, [d, b, b]),
      declaration(a, [sdk, b], source: 'lib/parts/a_part.dart'),
      declaration(a, [b]),
    ];

    final graph = DependencyGraph.fromInfrastructure(report(symbols));

    expect(graph['nodes'], [
      {
        'id': a,
        'sources': ['lib/a.dart', 'lib/parts/a_part.dart'],
      },
      for (final id in [b, c, d, e, f, isolated])
        {
          'id': id,
          'sources': ['lib/${id.split('/').last}'],
        },
    ]);
    expect(graph['edges'], [
      edge(a, b),
      edge(a, d),
      edge(b, c),
      edge(c, a),
      edge(d, e),
      edge(e, d),
      edge(f, f),
    ]);
    expect(graph['outside_scope'], [
      edge(a, sdk),
      edge(c, sdk),
      edge(c, external),
    ]);
    expect(graph['export_edges'], isEmpty);
    expect(graph['outside_scope_exports'], isEmpty);
    expect(graph['conditional_directives'], isEmpty);
    expect(graph['cycles'], [
      [a, b, c],
      [d, e],
      [f],
    ]);
    expect(
      DependencyGraph.fromInfrastructure(report(symbols.reversed.toList())),
      graph,
    );
  });

  test('preserves discovery findings with an empty configured scope', () {
    const findings = [
      {
        'source': 'lib/unresolved.dart',
        'status': 'analysis_errors',
        'codes': ['uri_does_not_exist'],
      },
    ];
    final graph = DependencyGraph.fromInfrastructure(
      report([], roots: [], findings: findings),
    );

    for (final section in [
      'roots',
      'nodes',
      'edges',
      'outside_scope',
      'export_edges',
      'outside_scope_exports',
      'conditional_directives',
      'cycles',
    ]) {
      expect(graph[section], isEmpty);
    }
    expect(graph['findings'], findings);
    expect(graph['limitations'], isNotEmpty);
  });

  test('prefers current library units over legacy declaration rows', () {
    const stale = 'package:demo/stale.dart';
    const actual = 'package:demo/current.dart';
    final legacy = report([
      declaration(stale, ['dart:core']),
    ]);
    final current = {
      ...legacy,
      'library_units': [
        declaration(actual, ['dart:core']),
      ],
    };

    final graph = DependencyGraph.fromInfrastructure(current);
    expect(graph['nodes'], [
      {
        'id': actual,
        'sources': ['lib/current.dart'],
      },
    ]);
    expect(graph['outside_scope'], [edge(actual, 'dart:core')]);
    expect(
      DependencyGraph.fromInfrastructure({
        ...current,
        'library_units': [],
      })['nodes'],
      isEmpty,
    );
    expect(
      () => DependencyGraph.fromInfrastructure({
        ...current,
        'library_units': [declaration(actual, [], source: '../outside.dart')],
      }),
      throwsFormatException,
    );
  });

  test(
    'separates export edges and finds cycles spanning imports and exports',
    () {
      const a = 'package:demo/a.dart';
      const b = 'package:demo/b.dart';
      const external = 'package:external/helper.dart';
      final evidence = {
        ...report([]),
        'library_units': [
          declaration(b, [], exports: [external, a, a]),
          declaration(a, [b], exports: [b]),
        ],
      };

      final graph = DependencyGraph.fromInfrastructure(evidence);
      expect(graph['edges'], [edge(a, b)]);
      expect(graph['outside_scope'], isEmpty);
      expect(graph['export_edges'], [edge(a, b), edge(b, a)]);
      expect(graph['outside_scope_exports'], [edge(b, external)]);
      expect(graph['cycles'], [
        [a, b],
      ]);
      expect(
        () => DependencyGraph.fromInfrastructure({
          ...evidence,
          'library_units': [
            declaration(a, [], exports: ['file:///outside.dart']),
          ],
        }),
        throwsFormatException,
      );
    },
  );

  test('derives a graph from an actual resolved scoped project', () async {
    final root = Directory.systemTemp.createTempSync('devkit library graph ');
    addTearDown(() => root.deleteSync(recursive: true));

    void write(String path, String text) {
      final file = File(p.joinAll([root.path, ...path.split('/')]));
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(text);
    }

    write('pubspec.yaml', 'name: demo\nenvironment:\n  sdk: ^3.13.0\n');
    write(
      '.dart_tool/package_config.json',
      jsonEncode({
        'configVersion': 2,
        'packages': [
          {
            'name': 'demo',
            'rootUri': '../',
            'packageUri': 'lib/',
            'languageVersion': '3.13',
          },
        ],
      }),
    );
    write('lib/core/a.dart', '''
import 'b.dart';
import '../auxiliary/helper.dart';
part 'a_part.dart';
class A { B? b; Helper? helper; }
''');
    write('lib/core/a_part.dart', "part of 'a.dart';\n");
    write('lib/core/b.dart', '''
import 'a.dart';
class B { A? a; }
''');
    write('lib/core/barrel.dart', '''
export 'package:demo/core/b.dart'
    if (devkit.fixture.alt) 'dart:math'
    if (devkit.fixture.choice == 'fixture_only_comparison') '../auxiliary/alternate.dart'
    show B;
export '../auxiliary/helper.dart';
''');
    write('lib/core/empty.dart', '');
    write('lib/core/private.dart', '''
import 'b.dart';
class _Private { final B b; _Private(this.b); }
''');
    write('lib/auxiliary/helper.dart', 'class Helper {}\n');
    write('lib/auxiliary/alternate.dart', 'class B {}\n');
    write(
      'lib/core/unresolved.dart',
      "import 'missing.dart';\nclass Unresolved {}\n",
    );
    write('lib/core/unsafe.dart', '''
import 'b.dart' if (devkit.fixture.unsafe) '../../../outside.dart';
''');
    write('test/reporter_test.dart', '''
import 'dart:async' if (devkit.fixture.async) 'dart:collection';
import 'package:demo/core/a.dart';
import 'test_helper.dart'
    if (devkit.fixture.tool == 'fixture_only_comparison') '../tool/alternate.dart'
    if (devkit.fixture.package) 'package:demo/core/b.dart';
import '../tool/support.dart';

class ReporterTest {
  A? feature;
  TestHelper? helper;
  ToolSupport? tool;
  Stream<int>? events;
}
''');
    write('test/test_helper.dart', 'class TestHelper {}\n');
    write('tool/support.dart', 'class ToolSupport {}\n');
    write('tool/alternate.dart', 'class TestHelper {}\n');
    final project = Project.find(path: root.path);
    final source = await InfrastructureService(project, {
      'infrastructure_roots': ['lib/missing_root', 'lib/core', 'test'],
    }).discover();
    final graph = DependencyGraph.fromInfrastructure(source);
    const a = 'package:demo/core/a.dart';
    const b = 'package:demo/core/b.dart';
    const barrel = 'package:demo/core/barrel.dart';
    const empty = 'package:demo/core/empty.dart';
    const private = 'package:demo/core/private.dart';
    const helper = 'package:demo/auxiliary/helper.dart';
    const reporterTest = 'project:test/reporter_test.dart';
    const testHelper = 'project:test/test_helper.dart';
    const toolSupport = 'project:tool/support.dart';

    final units = (source['library_units'] as List).cast<Map>();
    expect(
      units.map((unit) => (unit['source'], unit['library_uri'])),
      unorderedEquals([
        ('lib/core/a.dart', a),
        ('lib/core/a_part.dart', a),
        ('lib/core/b.dart', b),
        ('lib/core/barrel.dart', barrel),
        ('lib/core/empty.dart', empty),
        ('lib/core/private.dart', private),
        ('test/reporter_test.dart', reporterTest),
        ('test/test_helper.dart', testHelper),
      ]),
    );
    expect(
      units.singleWhere(
        (unit) => unit['library_uri'] == private,
      )['library_dependencies'],
      contains(b),
    );
    expect(
      units.singleWhere(
        (unit) => unit['library_uri'] == barrel,
      )['library_exports'],
      [helper, b],
    );
    expect(
      units.singleWhere(
        (unit) => unit['library_uri'] == reporterTest,
      )['library_dependencies'],
      ['dart:async', 'dart:core', a, testHelper, toolSupport],
    );
    final symbols = (source['symbols'] as List).cast<Map>();
    expect(symbols.map((symbol) => symbol['id']), [
      '$a#A',
      '$b#B',
      '$reporterTest#ReporterTest',
      '$testHelper#TestHelper',
    ]);
    expect(
      symbols.singleWhere(
        (symbol) => symbol['id'] == '$reporterTest#ReporterTest',
      )['library_dependencies'],
      ['dart:async', 'dart:core', a],
    );
    expect(graph['roots'], ['lib/core', 'lib/missing_root', 'test']);
    expect(graph['nodes'], [
      {
        'id': a,
        'sources': ['lib/core/a.dart', 'lib/core/a_part.dart'],
      },
      {
        'id': b,
        'sources': ['lib/core/b.dart'],
      },
      {
        'id': barrel,
        'sources': ['lib/core/barrel.dart'],
      },
      {
        'id': empty,
        'sources': ['lib/core/empty.dart'],
      },
      {
        'id': private,
        'sources': ['lib/core/private.dart'],
      },
      {
        'id': reporterTest,
        'sources': ['test/reporter_test.dart'],
      },
      {
        'id': testHelper,
        'sources': ['test/test_helper.dart'],
      },
    ]);
    expect(graph['edges'], [
      edge(a, b),
      edge(b, a),
      edge(private, b),
      edge(reporterTest, a),
      edge(reporterTest, testHelper),
    ]);
    expect(graph['outside_scope'], [
      edge(a, 'dart:core'),
      edge(a, helper),
      edge(b, 'dart:core'),
      edge(barrel, 'dart:core'),
      edge(empty, 'dart:core'),
      edge(private, 'dart:core'),
      edge(reporterTest, 'dart:async'),
      edge(reporterTest, 'dart:core'),
      edge(reporterTest, toolSupport),
      edge(testHelper, 'dart:core'),
    ]);
    expect(graph['export_edges'], [edge(barrel, b)]);
    expect(graph['outside_scope_exports'], [edge(barrel, helper)]);
    expect(graph['conditional_directives'], [
      {
        'source': 'lib/core/barrel.dart',
        'line': 1,
        'kind': 'export',
        'default_target': b,
        'alternatives': [
          {
            'condition': 'devkit.fixture.alt',
            'target': 'dart:math',
            'has_comparison': false,
          },
          {
            'condition': 'devkit.fixture.choice',
            'target': 'project:lib/auxiliary/alternate.dart',
            'has_comparison': true,
          },
        ],
        'evidence': 'declared',
      },
      {
        'source': 'test/reporter_test.dart',
        'line': 1,
        'kind': 'import',
        'default_target': 'dart:async',
        'alternatives': [
          {
            'condition': 'devkit.fixture.async',
            'target': 'dart:collection',
            'has_comparison': false,
          },
        ],
        'evidence': 'declared',
      },
      {
        'source': 'test/reporter_test.dart',
        'line': 3,
        'kind': 'import',
        'default_target': testHelper,
        'alternatives': [
          {
            'condition': 'devkit.fixture.tool',
            'target': 'project:tool/alternate.dart',
            'has_comparison': true,
          },
          {
            'condition': 'devkit.fixture.package',
            'target': b,
            'has_comparison': false,
          },
        ],
        'evidence': 'declared',
      },
    ]);
    expect(graph['cycles'], [
      [a, b],
    ]);
    expect(graph['findings'], [
      {'source': 'lib/missing_root', 'status': 'missing_root'},
      {
        'source': 'lib/core/unresolved.dart',
        'status': 'analysis_errors',
        'codes': ['uri_does_not_exist'],
      },
      {'source': 'lib/core/unsafe.dart', 'status': 'out_of_scope_directive'},
    ]);
    expect(jsonEncode(graph), isNot(contains(p.basename(root.path))));
    expect(jsonEncode(graph), isNot(contains('fixture_only_comparison')));
  });
}
