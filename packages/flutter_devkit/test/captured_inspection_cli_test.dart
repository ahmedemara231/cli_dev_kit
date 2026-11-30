import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory project;
  const registry = '.devkit/registry/core';
  const package = 'captured_fixture';

  File write(String path, String contents) {
    final file = File(p.joinAll([project.path, ...path.split('/')]));
    file.parent.createSync(recursive: true);
    return file..writeAsStringSync(contents);
  }

  void configure(String roots) => write('devkit.yaml', '''
schema_version: 1
profile: minimal
infrastructure_roots: [$roots]
''');

  setUp(() {
    project = Directory.systemTemp.createTempSync('devkit-captured-inspect-');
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
    configure('lib/core');
  });
  tearDown(() => project.deleteSync(recursive: true));

  Future<Map<String, dynamic>> run(List<String> arguments, int exitCode) async {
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
    return document;
  }

  Future<Map<String, dynamic>> inspect(
    String selector,
    String query,
    String snapshot,
    int exitCode,
  ) async {
    final result = await run([
      'inspect',
      selector,
      query,
      '--snapshot',
      snapshot,
    ], exitCode);
    return result['data'] as Map<String, dynamic>;
  }

  test(
    'uses captured declarations after live source and config change',
    () async {
      const library = 'package:$package/core/model.dart';
      const factory = 'package:$package/core/factory.dart';
      const member = 'unsharedMember';
      write('lib/core/model.dart', "part 'model_part.dart';\n");
      final source = write('lib/core/model_part.dart', '''
part of 'model.dart';

class Stored { void $member() {} }
''');
      write('lib/core/factory.dart', '''
void Stored() {}
int get count => 0;
set count(int value) {}
''');
      await run(['index', '--rebuild', '--snapshot', 'recorded'], 0);
      final record = File(p.join(project.path, registry, 'recorded.json'));
      final before = record.readAsBytesSync();
      expect(utf8.decode(before), contains(member));

      source.deleteSync();
      const config = 'profile: [unshared_current_configuration';
      final modifiedConfig = write('devkit.yaml', config);

      final result = await inspect('class', '$library#Stored', 'recorded', 0);
      expect(result['status'], 'resolved');
      expect(result['match'], 'resolved');
      expect(result['kind_filter'], 'class');
      expect(result['snapshot'], containsPair('id', 'recorded'));
      expect(result['snapshot'], containsPair('schema_version', 2));
      expect(
        result['snapshot'],
        containsPair('sha256', sha256.convert(before).toString()),
      );
      expect(result['coverage'], {
        'status': 'available',
        'scope': 'captured_infrastructure_roots',
        'roots': ['lib/core'],
        'finding_counts': isEmpty,
      });
      expect(result['candidates'], [
        {
          'id': '$library#Stored',
          'name': 'Stored',
          'kind': 'class',
          'library_uri': library,
          'source': 'lib/core/model_part.dart',
          'line': 3,
        },
      ]);
      expect(jsonEncode(result), isNot(contains(member)));
      expect(jsonEncode(result), isNot(contains(project.path)));

      final ambiguous = await inspect('symbol', 'Stored', 'recorded', 4);
      expect(ambiguous['match'], 'ambiguous');
      expect(
        (ambiguous['candidates'] as List).map((row) => (row as Map)['id']),
        ['$factory#Stored', '$library#Stored'],
      );
      final missing = await inspect('class', '$factory#Stored', 'recorded', 5);
      expect(missing['match'], 'missing');
      expect(missing['candidates'], isEmpty);

      final accessors = await inspect('symbol', 'count', 'recorded', 4);
      expect(accessors['match'], 'ambiguous');
      expect(
        (accessors['candidates'] as List).map((row) => (row as Map)['id']),
        ['$factory#count', '$factory#count='],
      );
      for (final (id, kind) in [('count', 'getter'), ('count=', 'setter')]) {
        final accessor = await inspect('symbol', '$factory#$id', 'recorded', 0);
        expect(accessor['match'], 'resolved');
        expect(
          (accessor['candidates'] as List).single,
          containsPair('kind', kind),
        );
      }
      expect(record.readAsBytesSync(), before);
      expect(modifiedConfig.readAsStringSync(), config);
      expect(source.existsSync(), isFalse);
    },
  );

  test(
    'retains partial graph coverage and accepts a legacy contract record',
    () async {
      configure('lib/core, lib/missing');
      write('lib/core/known.dart', 'class Known {}\n');
      await run(['core', 'index', 'partial', '--include-graph'], 4);
      configure('lib/core');
      await run(['core', 'index', 'legacy'], 0);

      final partial = await inspect('class', 'Known', 'partial', 4);
      expect(partial['status'], 'partial');
      expect(partial['match'], 'resolved');
      expect(partial['candidates'], hasLength(1));
      expect(partial['coverage'], {
        'status': 'partial',
        'scope': 'captured_infrastructure_roots',
        'roots': ['lib/core', 'lib/missing'],
        'finding_counts': {'missing_root': 1},
      });
      final missing = await inspect('symbol', 'Missing', 'partial', 4);
      expect(missing['status'], 'partial');
      expect(missing['match'], 'missing');
      expect(missing['candidates'], isEmpty);

      final legacy = await inspect('symbol', 'Known', 'legacy', 4);
      expect(legacy['status'], 'unavailable');
      expect(legacy['match'], 'not_evaluated');
      expect(legacy['candidates'], isEmpty);
      expect(legacy['snapshot'], containsPair('id', 'legacy'));
      expect(legacy['snapshot'], containsPair('schema_version', 1));
    },
  );

  test(
    'rejects malformed captured metadata without echoing file values',
    () async {
      write('lib/core/known.dart', 'class Known {}\n');
      await run(['index', '--rebuild', '--snapshot', 'recorded'], 0);
      expect(
        (await inspect('symbol', 'Known', 'recorded', 0))['match'],
        'resolved',
      );
      final record = File(p.join(project.path, registry, 'recorded.json'));
      final original = record.readAsStringSync();
      const marker = 'unshared_snapshot_payload';

      for (final (field, value) in <(String, Object)>[
        ('source', '../$marker.dart'),
        ('source', 'lib/core/$marker.dart'),
        ('line', -1),
      ]) {
        final document = jsonDecode(original) as Map;
        final report = document['report'] as Map;
        final symbol = (report['symbols'] as List).single as Map;
        symbol[field] = value;
        write('$registry/modified.json', jsonEncode(document));

        final output = await run([
          'inspect',
          'symbol',
          'Known',
          '--snapshot',
          'modified',
        ], 2);
        expect(jsonEncode(output), isNot(contains(marker)));
      }

      final unknownFinding = jsonDecode(original) as Map;
      final report = unknownFinding['report'] as Map;
      report['findings'] = [
        {'source': 'lib/core/$marker.dart', 'status': marker},
      ];
      write('$registry/unknown_finding.json', jsonEncode(unknownFinding));
      final partial = await inspect('symbol', 'Known', 'unknown_finding', 4);
      expect(partial['status'], 'partial');
      expect(partial['match'], 'resolved');
      expect((partial['coverage'] as Map)['finding_counts'], {
        'unknown_finding': 1,
      });
      expect(jsonEncode(partial), isNot(contains(marker)));
      expect(record.readAsStringSync(), original);
    },
  );
}
