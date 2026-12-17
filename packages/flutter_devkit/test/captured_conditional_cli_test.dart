import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory project;
  const registry = '.devkit/registry/core';
  const package = 'conditional_fixture';

  File file(String path) => File(p.joinAll([project.path, ...path.split('/')]));

  File write(String path, String contents) {
    final target = file(path);
    target.parent.createSync(recursive: true);
    return target..writeAsStringSync(contents);
  }

  setUp(() {
    project = Directory.systemTemp.createTempSync('devkit-conditional-graph-');
    write('pubspec.yaml', 'name: $package\nenvironment:\n  sdk: ^3.13.0\n');
    write(
      '.dart_tool/package_config.json',
      jsonEncode({
        'configVersion': 2,
        'packages': [
          {
            'name': package,
            'rootUri': '../',
            'packageUri': 'lib/',
            'languageVersion': '3.13',
          },
        ],
      }),
    );
    write('devkit.yaml', '''
schema_version: 1
profile: minimal
infrastructure_roots: [lib/core]
''');
  });
  tearDown(() => project.deleteSync(recursive: true));

  Future<Map<String, dynamic>> run(
    List<String> arguments, {
    int exitCode = 0,
    String? hiddenMarker,
  }) async {
    final output = StringBuffer();
    final errors = StringBuffer();
    final code = await DevKitCli(stdout: output, stderr: errors).run([
      '--project',
      project.path,
      '--json',
      '--offline',
      '--no-ai',
      ...arguments,
    ]);
    expect(errors.toString(), isEmpty);
    final document = jsonDecode(output.toString()) as Map<String, dynamic>;
    expect(code, exitCode, reason: output.toString());
    expect(document['exit_code'], exitCode);
    if (hiddenMarker != null) {
      expect(output.toString(), isNot(contains(hiddenMarker)));
    }
    return document['data'] as Map<String, dynamic>;
  }

  test(
    'retains declared imports and exports after live source changes',
    () async {
      const marker = 'unshared_comparison_literal';
      const source = 'lib/core/entry.dart';
      write(source, '''
import 'default_import.dart'
    if (devkit.fixture.last) 'first_import.dart'
    if (devkit.fixture.first == '$marker') 'package:$package/core/second_import.dart';
export 'package:$package/core/default_export.dart'
    if (dart.library.io) 'io_export.dart';

class Entry extends Dependency {}
''');
      for (final path in ['default_import', 'first_import', 'second_import']) {
        write('lib/core/$path.dart', 'class Dependency {}\n');
      }
      for (final path in ['default_export', 'io_export']) {
        write('lib/core/$path.dart', 'class Exported {}\n');
      }
      final live = await run(['core', 'graph']);
      const capture = ['index', '--rebuild', '--snapshot', 'conditional'];
      final record = file('$registry/conditional.json');
      final preview = await run(['--dry-run', ...capture]);
      expect(record.existsSync(), isFalse);
      final applied = await run(capture);
      expect(applied['sha256'], preview['sha256']);
      final original = record.readAsStringSync();
      expect(original, isNot(contains(marker)));

      const replacement = 'class Replaced {}\n';
      final replacedSource = write(source, replacement);
      await run(['index', '--rebuild', '--snapshot', 'replacement']);
      const invalidConfig = 'profile: [unshared_current_config';
      final config = write('devkit.yaml', invalidConfig);
      final captured = await run([
        'core',
        'graph',
        '--snapshot',
        'conditional',
      ], hiddenMarker: marker);
      expect(captured['conditional_evidence'], 'captured');
      expect(
        captured['conditional_directives'],
        live['conditional_directives'],
      );
      expect(captured['conditional_directives'], [
        {
          'source': source,
          'line': 1,
          'kind': 'import',
          'default_target': 'project:lib/core/default_import.dart',
          'alternatives': [
            {
              'condition': 'devkit.fixture.last',
              'target': 'project:lib/core/first_import.dart',
              'has_comparison': false,
            },
            {
              'condition': 'devkit.fixture.first',
              'target': 'package:$package/core/second_import.dart',
              'has_comparison': true,
            },
          ],
          'evidence': 'declared',
        },
        {
          'source': source,
          'line': 4,
          'kind': 'export',
          'default_target': 'package:$package/core/default_export.dart',
          'alternatives': [
            {
              'condition': 'dart.library.io',
              'target': 'project:lib/core/io_export.dart',
              'has_comparison': false,
            },
          ],
          'evidence': 'declared',
        },
      ]);
      expect(captured['edges'], live['edges']);
      expect(captured['export_edges'], live['export_edges']);
      final diff = await run([
        'core',
        'diff',
        'conditional',
        'replacement',
        '--include-graph',
      ]);
      final graphDiff = diff['graph'] as Map;
      expect(
        graphDiff['conditional_directives'],
        containsPair('status', 'available'),
      );
      expect(
        graphDiff['conditional_directives'],
        containsPair('added', isEmpty),
      );
      expect(
        graphDiff['conditional_directives'],
        containsPair('removed', captured['conditional_directives']),
      );
      expect(record.readAsStringSync(), original);
      expect(replacedSource.readAsStringSync(), replacement);
      expect(config.readAsStringSync(), invalidConfig);
    },
  );

  test('distinguishes an empty capture from missing legacy evidence', () async {
    write('lib/core/plain.dart', 'class Plain {}\n');
    await run(['core', 'index', 'empty', '--include-graph']);
    final current = await run(['core', 'graph', '--snapshot', 'empty']);
    expect(current['conditional_evidence'], 'captured');
    expect(current['conditional_directives'], isEmpty);

    final recorded = file('$registry/empty.json').readAsStringSync();
    final legacy = jsonDecode(recorded) as Map;
    expect(legacy['schema_version'], 2);
    final report = legacy['report'] as Map;
    expect(report.remove('conditional_directives'), isEmpty);
    write('$registry/legacy.json', jsonEncode(legacy));
    final old = await run(['core', 'graph', '--snapshot', 'legacy']);
    expect(old['conditional_evidence'], 'unavailable');
    expect(old['conditional_directives'], isEmpty);
    expect(old['status'], current['status']);
    expect(old['nodes'], current['nodes']);
    expect(old['edges'], current['edges']);
  });

  test('rejects malformed stored declarations with redacted errors', () async {
    write('lib/core/entry.dart', '''
import 'dart:async' if (devkit.fixture.alternate) 'dart:collection';
class Entry {}
''');
    await run(['core', 'index', 'valid', '--include-graph']);
    final record = file('$registry/valid.json');
    final original = record.readAsStringSync();
    const marker = 'unshared_malformed_conditional_value';

    for (final (field, value) in <(String, Object)>[
      ('source', '../$marker.dart'),
      ('condition', '$marker bad condition'),
      ('has_comparison', marker),
    ]) {
      final altered = jsonDecode(original) as Map;
      final report = altered['report'] as Map;
      final declaration =
          (report['conditional_directives'] as List).single as Map;
      final alternative = (declaration['alternatives'] as List).single as Map;
      final target = field == 'source' ? declaration : alternative;
      target[field] = value;
      write('$registry/invalid.json', jsonEncode(altered));
      await run(
        ['core', 'graph', '--snapshot', 'invalid'],
        exitCode: 2,
        hiddenMarker: marker,
      );
    }
    expect(record.readAsStringSync(), original);
  });
}
