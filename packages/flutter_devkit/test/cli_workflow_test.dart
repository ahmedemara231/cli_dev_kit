import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory directory;
  const indexRegistry = '.devkit/registry/index';
  const coreRegistry = '.devkit/registry/core';
  const featureCatalog = '.devkit/features';

  setUp(() => directory = Directory.systemTemp.createTempSync('devkit-flow-'));
  tearDown(() => directory.deleteSync(recursive: true));

  File write(String relative, String contents) {
    final file = File(p.joinAll([directory.path, ...relative.split('/')]));
    file.parent.createSync(recursive: true);
    return file..writeAsStringSync(contents);
  }

  Future<Map<String, dynamic>> cli(
    List<String> command,
    int expected, {
    String? hiddenMarker,
  }) async {
    final output = StringBuffer();
    final errors = StringBuffer();
    final code = await DevKitCli(stdout: output, stderr: errors).run([
      '--project',
      directory.path,
      if (!command.contains('--json')) '--json',
      '--offline',
      '--no-ai',
      ...command,
    ]);
    expect(errors.toString(), isEmpty);
    final document = jsonDecode(output.toString()) as Map<String, dynamic>;
    expect(code, expected, reason: document.toString());
    expect(document['exit_code'], expected);
    if (hiddenMarker != null) {
      expect(document.toString(), isNot(contains(hiddenMarker)));
    }
    return document['data'] as Map<String, dynamic>;
  }

  void configureIndex(List<String> roots) {
    write('devkit.yaml', '''
schema_version: 1
profile: minimal
infrastructure_roots: [${roots.join(', ')}]
''');
  }

  void configurePackage(String name) {
    write('pubspec.yaml', 'name: $name\nenvironment:\n  sdk: ^3.13.0\n');
    write(
      '.dart_tool/package_config.json',
      jsonEncode({
        'configVersion': 2,
        'packages': [
          {
            'name': name,
            'rootUri': '../',
            'packageUri': 'lib/',
            'languageVersion': '3.13',
          },
        ],
      }),
    );
  }

  Map<String, Object?> fingerprint(String path, String contents) {
    final bytes = utf8.encode(contents);
    return {
      'path': path,
      'status': 'fingerprinted',
      'sha256': sha256.convert(bytes).toString(),
      'bytes': bytes.length,
    };
  }

  Map<String, Object?> inspectionCandidate({
    required String name,
    required String library,
    required String source,
    required int line,
    String kind = 'class',
  }) => {
    'id': '$library#$name',
    'name': name,
    'kind': kind,
    'library_uri': library,
    'source': source,
    'line': line,
  };

  File indexSnapshot(String id) => File(
    p.joinAll([directory.path, ...indexRegistry.split('/'), '$id.json']),
  );

  Future<void> expectIndexSnapshot(
    String id,
    Map<String, dynamic> inventory,
    String digest, {
    int expected = 0,
  }) async {
    final inspected = await cli(['index', 'inspect', id], expected);
    for (final field in [
      'status',
      'paths',
      'roots',
      'scope_findings',
      'source_scope',
      'limits',
    ]) {
      expect(inspected[field], inventory[field], reason: field);
    }
    expect(inspected['snapshot'], {
      'id': id,
      'sha256': digest,
      'schema_version': 1,
    });
  }

  test('inspects resolved project counts inside normalized roots', () async {
    configurePackage('inspection_fixture');
    final config = write('devkit.yaml', '''
schema_version: 1
profile: minimal
infrastructure_roots: [test/support, lib/core/nested, lib/core, lib/core]
infrastructure_roles:
  service_contract:
    symbol: ServiceContract
    library_uri: 'package:inspection_fixture/core/service.dart'
''');
    const marker = 'unshared_project_source';
    const service =
        '''
part 'nested/service_part.dart';
class ServiceContract {
  String detail() => '$marker';
}
class _PrivateContract {}
''';
    final source = write('lib/core/service.dart', service);
    write('lib/core/nested/service_part.dart', '''
part of '../service.dart';
class PartContract {}
''');
    write('lib/core/nested/empty.dart', '// No declarations.\n');
    write('test/support/helper.dart', 'bool support() => true;\n');
    write('lib/core_extra/outside.dart', 'class Outside {}\n');
    write('lib/other.dart', 'class OutsidePackageRoot {}\n');
    write('test/unconfigured.dart', 'class OutsideTestRoot {}\n');

    final configBytes = config.readAsBytesSync();
    final report = await cli(
      ['inspect', 'project'],
      0,
      hiddenMarker: directory.path,
    );
    expect(report['status'], 'available');
    expect(report['scope'], 'configured_infrastructure_roots');
    expect(report['roots'], ['lib/core', 'lib/core/nested', 'test/support']);
    expect(report['counts'], {
      'libraries': 3,
      'source_files': 4,
      'public_declarations': 3,
      'roles': 1,
    });
    expect(report['finding_counts'], isEmpty);
    expect(report['limitations'], isNotEmpty);
    final rendered = jsonEncode(report);
    for (final hidden in [
      marker,
      'ServiceContract',
      'service.dart',
      'Outside',
    ]) {
      expect(rendered, isNot(contains(hidden)));
    }
    expect(source.readAsStringSync(), service);
    expect(config.readAsBytesSync(), configBytes);
  });

  test(
    'keeps resolved project counts alongside grouped coverage gaps',
    () async {
      configurePackage('partial_inspection_fixture');
      configureIndex(['lib/missing', 'lib/core']);
      write('lib/core/known.dart', 'class Known {}\n');
      const marker = 'unshared_invalid_source';
      write(
        'lib/core/broken.dart',
        "import 'absent.dart';\nclass Broken {}\n// $marker\n",
      );
      write('lib/core/other_broken.dart', 'int broken() => false;\n');
      write('lib/core_extra/outside.dart', 'int outside() => false;\n');

      final report = await cli(
        ['inspect', 'project'],
        4,
        hiddenMarker: directory.path,
      );
      expect(report['status'], 'partial');
      expect(report['scope'], 'configured_infrastructure_roots');
      expect(report['roots'], ['lib/core', 'lib/missing']);
      expect(report['counts'], {
        'libraries': 1,
        'source_files': 1,
        'public_declarations': 1,
        'roles': 0,
      });
      expect(report['finding_counts'], {
        'analysis_errors': 2,
        'missing_root': 1,
      });
      expect(report['limitations'], isNotEmpty);
      final rendered = jsonEncode(report);
      for (final hidden in [marker, 'broken.dart', 'uri_does_not_exist']) {
        expect(rendered, isNot(contains(hidden)));
      }
    },
  );

  test('reports project inspection unavailable for missing or invalid configuration', () async {
    const command = ['inspect', 'project'];
    final missing = await cli(command, 4, hiddenMarker: directory.path);
    expect(missing['status'], 'unavailable');
    expect(missing['scope'], 'configured_infrastructure_roots');
    expect(missing['roots'], isEmpty);
    expect(missing['counts'], {
      'libraries': 0,
      'source_files': 0,
      'public_declarations': 0,
      'roles': 0,
    });
    expect(missing['limitations'], isNotEmpty);

    const marker = 'unshared_malformed_config';
    write('devkit.yaml', 'profile: [$marker\n');
    final malformed = await cli(command, 4, hiddenMarker: marker);
    expect(malformed['status'], 'unavailable');
    expect(malformed['counts'], missing['counts']);

    final unsafe = p.join(directory.path, 'unsafe_absolute_scope');
    write('devkit.yaml', '''
schema_version: 1
profile: minimal
infrastructure_roots: [${jsonEncode(unsafe)}]
''');
    final invalid = await cli(command, 4, hiddenMarker: directory.path);
    expect(invalid['status'], 'unavailable');
    expect(invalid['roots'], isEmpty);
    expect(invalid['counts'], missing['counts']);
  });

  test(
    'inspects exact symbol identities and sorts duplicate candidates by ID',
    () async {
      configurePackage('symbol_fixture');
      configureIndex(['lib/core', 'lib/core']);
      const marker = 'unshared_symbol_source';
      const part =
          '''
part of 'z.dart';

class Shared {
  String detail() => '$marker';
}
''';
      final source = write('lib/core/a_part.dart', part);
      write('lib/core/z.dart', "part 'a_part.dart';\n");
      write('lib/core/b.dart', '// Another declaration.\nclass Shared {}\n');
      write('lib/core_extra/c.dart', 'class Shared {}\n');
      const bLibrary = 'package:symbol_fixture/core/b.dart';
      const zLibrary = 'package:symbol_fixture/core/z.dart';
      final first = inspectionCandidate(
        name: 'Shared',
        library: bLibrary,
        source: 'lib/core/b.dart',
        line: 2,
      );
      final second = inspectionCandidate(
        name: 'Shared',
        library: zLibrary,
        source: 'lib/core/a_part.dart',
        line: 3,
      );
      final ambiguous = await cli(
        ['inspect', 'symbol', 'Shared'],
        4,
        hiddenMarker: directory.path,
      );
      expect(ambiguous['status'], 'ambiguous');
      expect(ambiguous['match'], 'ambiguous');
      expect(ambiguous['query'], 'Shared');
      expect(ambiguous, isNot(contains('kind_filter')));
      expect(ambiguous['coverage'], {
        'status': 'available',
        'scope': 'configured_infrastructure_roots',
        'roots': ['lib/core'],
        'finding_counts': <String, int>{},
      });
      expect(ambiguous['candidates'], [first, second]);
      expect(ambiguous['limitations'], isNotEmpty);
      expect(jsonEncode(ambiguous), isNot(contains(marker)));

      final qualified = await cli(
        ['inspect', 'symbol', '$zLibrary#Shared'],
        0,
        hiddenMarker: marker,
      );
      expect(qualified['status'], 'resolved');
      expect(qualified['match'], 'resolved');
      expect(qualified['query'], '$zLibrary#Shared');
      expect(qualified['coverage'], ambiguous['coverage']);
      expect(qualified['candidates'], [second]);
      expect(source.readAsStringSync(), part);

      final inexact = await cli(['inspect', 'symbol', 'shared'], 5);
      expect(inexact['status'], 'missing');
      expect(inexact['match'], 'missing');
      expect(inexact['candidates'], isEmpty);
    },
  );

  Map<String, String> projectDigests() => {
    for (final file in directory.listSync(recursive: true).whereType<File>())
      file.path: sha256.convert(file.readAsBytesSync()).toString(),
  };

  test('core inspect reports exact contracts and scoped role choices without writes', () async {
    configurePackage('sample');
    write('devkit.yaml', '''
schema_version: 1
profile: minimal
infrastructure_roots: [lib/src]
infrastructure_roles:
  selected:
    symbol: Store
    library_uri: package:sample/main.dart
    required_methods: [read]
  undecided: {symbol: Store}
  unrelated: {symbol: Other}
''');
    write('lib/src/a.dart', '''
class Store {
  String read({required int key}) => 'hidden_body';
  void _secret() {}
}
class Other {}
''');
    write('lib/src/b.dart', 'class Store {}');
    write('lib/main.dart', "export 'src/a.dart';");
    write('lib/alternate.dart', "export 'src/a.dart' show Store;");
    final before = projectDigests();
    const id = 'package:sample/src/a.dart#Store';
    final ambiguous = await cli(
      ['core', 'inspect', 'Store', '--json'],
      4,
      hiddenMarker: 'hidden_body',
    );
    expect(ambiguous['match'], 'ambiguous');
    expect((ambiguous['candidates'] as List).map((s) => s['id']), [
      id,
      'package:sample/src/b.dart#Store',
    ]);
    final found = await cli(
      ['core', 'inspect', id],
      0,
      hiddenMarker: directory.path,
    );
    expect(found['match'], 'resolved');
    final candidate = (found['candidates'] as List).single as Map;
    expect(candidate['protected'], isTrue);
    expect(candidate['source'], 'lib/src/a.dart');
    expect(candidate['visibility'], 'public_declaration');
    expect(candidate['import_uris'], [
      'package:sample/alternate.dart',
      'package:sample/main.dart',
    ]);
    final method = (candidate['methods'] as List).single as Map;
    expect(method['name'], 'read');
    expect(method['return_type'], 'String');
    final parameter = (method['parameters'] as List).single as Map;
    expect(parameter['type'], 'int');
    expect(parameter['named'], isTrue);
    expect(parameter['required'], isTrue);
    final roles = (found['roles'] as List).cast<Map>();
    expect(roles.map((row) => row['role']), ['selected', 'undecided']);
    expect(roles.first['selected_import'], 'package:sample/main.dart');
    expect(roles.last['status'], 'ambiguous');
    expect(jsonEncode(found), isNot(contains('_secret')));
    final missing = await cli(['core', 'inspect', 'store'], 5);
    expect(missing['match'], 'missing');
    expect(missing['roles'], isEmpty);
    expect(projectDigests(), before);
  });

  test(
    'core inspect preserves partial coverage and rejects malformed queries',
    () async {
      configurePackage('sample');
      configureIndex(['lib/core', 'lib/missing']);
      write('lib/core/a.dart', 'class Item {}');
      final partial = await cli(['core', 'inspect', 'Item'], 4);
      expect(partial['status'], 'partial');
      expect(partial['match'], 'resolved');
      expect(partial['coverage']['finding_counts'], {'missing_root': 1});
      write('devkit.yaml', 'profile: [private_config');
      final unavailable = await cli(
        ['core', 'inspect', 'Item'],
        4,
        hiddenMarker: 'private_config',
      );
      expect(unavailable['match'], 'not_evaluated');
      expect(unavailable['roles'], isEmpty);
      for (final args in [
        <String>[],
        [' '],
        ['Item', 'Other'],
      ]) {
        await cli(['core', 'inspect', ...args], 2);
      }
    },
  );

  test('core usage resolves scoped type and constructor references by ID without writes', () async {
    configurePackage('sample');
    configureIndex(['lib/core', 'lib/core']);
    write('lib/core/a.dart', 'class Item {}\nclass _Hidden {}\n');
    write('lib/core/b.dart', 'class Item {}\n');
    write('lib/public.dart', "export 'core/a.dart';\n");
    write('lib/core/use.dart', '''
import 'package:sample/public.dart' as a;
import 'b.dart' as b;
a.Item create() => a.Item();
b.Item other() => b.Item();
// a.Item()
const text = 'hidden_body a.Item()';
''');
    write('lib/outside.dart', "import 'core/a.dart';\nItem make() => Item();");
    final before = projectDigests();
    const id = 'package:sample/core/a.dart#Item';
    final ambiguous = await cli(['core', 'usage', 'Item'], 4);
    expect(ambiguous['match'], 'ambiguous');
    expect((ambiguous['candidates'] as List).map((s) => s['id']), [
      id,
      'package:sample/core/b.dart#Item',
    ]);
    expect(ambiguous['usages'], isEmpty);

    final found = await cli(
      ['core', 'usage', id, '--json'],
      0,
      hiddenMarker: 'hidden_body',
    );
    expect(found['status'], 'resolved');
    expect(found['query'], id);
    expect(found['coverage']['roots'], ['lib/core']);
    expect(found['candidates'], [
      inspectionCandidate(
        name: 'Item',
        library: 'package:sample/core/a.dart',
        source: 'lib/core/a.dart',
        line: 1,
      ),
    ]);
    expect(found['usages'], [
      {'source': 'lib/core/use.dart', 'line': 3, 'column': 3},
      {'source': 'lib/core/use.dart', 'line': 3, 'column': 22},
    ]);
    final missing = await cli(['core', 'usage', '_Hidden'], 5);
    expect(missing['match'], 'missing');
    expect(missing['candidates'], isEmpty);
    expect(missing['usages'], isEmpty);
    expect(projectDigests(), before);
  });

  test('core usage excludes local shadows and retains references under partial coverage', () async {
    configurePackage('sample');
    configureIndex(['lib/core']);
    write('lib/core/api.dart', 'int fetch(int n) => n;\nint count = 1;\n');
    write('lib/core/use.dart', '''
import 'api.dart';
int read() => fetch(count);
int shadow(int Function(int) fetch, int count) => fetch(count);
''');
    final function = await cli(['core', 'usage', 'fetch'], 0);
    expect(function['match'], 'resolved');
    expect(function['usages'], [
      {'source': 'lib/core/use.dart', 'line': 2, 'column': 15},
    ]);
    configureIndex(['lib/core', 'lib/missing']);
    final variable = await cli(
      ['core', 'usage', 'count'],
      4,
      hiddenMarker: directory.path,
    );
    expect(variable['status'], 'partial');
    expect(variable['match'], 'resolved');
    expect(variable['coverage']['finding_counts'], {'missing_root': 1});
    expect(variable['usages'], [
      {'source': 'lib/core/use.dart', 'line': 2, 'column': 21},
    ]);
  });

  test('filters class inspection and excludes private or out-of-scope declarations', () async {
    configurePackage('class_fixture');
    configureIndex(['lib/core']);
    write('lib/core/model.dart', 'class Build {}\nclass _Hidden {}\n');
    write('lib/core/factory.dart', 'void Build() {}\n');
    write('lib/adjacent/excluded.dart', 'class Excluded {}\n');
    const modelLibrary = 'package:class_fixture/core/model.dart';
    const factoryLibrary = 'package:class_fixture/core/factory.dart';
    final classReport = await cli(['inspect', 'class', 'Build'], 0);
    expect(classReport['status'], 'resolved');
    expect(classReport['match'], 'resolved');
    expect(classReport['kind_filter'], 'class');
    expect(classReport['candidates'], [
      inspectionCandidate(
        name: 'Build',
        library: modelLibrary,
        source: 'lib/core/model.dart',
        line: 1,
      ),
    ]);

    final function = await cli([
      'inspect',
      'symbol',
      '$factoryLibrary#Build',
    ], 0);
    expect(function['status'], 'resolved');
    expect(function['candidates'], [
      inspectionCandidate(
        name: 'Build',
        library: factoryLibrary,
        source: 'lib/core/factory.dart',
        line: 1,
        kind: 'function',
      ),
    ]);
    final filtered = await cli([
      'inspect',
      'class',
      '$factoryLibrary#Build',
    ], 5);
    expect(filtered['status'], 'missing');
    expect(filtered['match'], 'missing');
    expect(filtered['kind_filter'], 'class');
    expect(filtered['candidates'], isEmpty);

    for (final name in ['_Hidden', 'Excluded']) {
      final missing = await cli(['inspect', 'symbol', name], 5);
      expect(missing['status'], 'missing');
      expect(missing['match'], 'missing');
      expect(missing['query'], name);
      expect(missing['candidates'], isEmpty);
    }
  });

  test('retains symbol candidates under partial coverage and reports unavailable discovery', () async {
    configurePackage('partial_symbol_fixture');
    configureIndex(['lib/missing', 'lib/core']);
    write('lib/core/known.dart', 'class Known {}\n');
    const marker = 'unshared_invalid_symbol_source';
    write(
      'lib/core/broken.dart',
      "import 'absent.dart';\nclass Broken {}\n// $marker\n",
    );
    final partial = await cli(
      ['inspect', 'class', 'Known'],
      4,
      hiddenMarker: directory.path,
    );
    expect(partial['status'], 'partial');
    expect(partial['match'], 'resolved');
    expect(partial['kind_filter'], 'class');
    expect(partial['coverage'], {
      'status': 'partial',
      'scope': 'configured_infrastructure_roots',
      'roots': ['lib/core', 'lib/missing'],
      'finding_counts': {'analysis_errors': 1, 'missing_root': 1},
    });
    expect(partial['candidates'], [
      inspectionCandidate(
        name: 'Known',
        library: 'package:partial_symbol_fixture/core/known.dart',
        source: 'lib/core/known.dart',
        line: 1,
      ),
    ]);
    expect(jsonEncode(partial), isNot(contains(marker)));

    final missing = await cli(['inspect', 'symbol', 'NeverObserved'], 4);
    expect(missing['status'], 'partial');
    expect(missing['match'], 'missing');
    expect(missing['candidates'], isEmpty);
    expect(missing['coverage'], partial['coverage']);

    const privateConfig = 'unshared_symbol_config';
    write('devkit.yaml', 'profile: [$privateConfig\n');
    final unavailable = await cli(
      ['inspect', 'class', 'Known'],
      4,
      hiddenMarker: privateConfig,
    );
    expect(unavailable['status'], 'unavailable');
    expect(unavailable['match'], 'not_evaluated');
    expect(unavailable['query'], 'Known');
    expect(unavailable['kind_filter'], 'class');
    expect(unavailable['coverage'], {
      'status': 'unavailable',
      'scope': 'configured_infrastructure_roots',
      'roots': <String>[],
      'finding_counts': <String, int>{},
    });
    expect(unavailable['candidates'], isEmpty);
  });

  test(
    'rebuilds resolved inventory and stores compatible core graph evidence',
    () async {
      configurePackage('rebuild_fixture');
      const protectedId = 'protected_graph';
      final config = write('devkit.yaml', '''
schema_version: 1
profile: minimal
infrastructure_roots: [lib/core/nested, lib/core, lib/core]
protected_paths: [$coreRegistry/$protectedId.json]
''');
      const marker = 'private_rebuild_source';
      const service =
          '''
part 'nested/service_part.dart';
class Service {
  String detail() => '$marker';
}
''';
      final source = write('lib/core/service.dart', service);
      write(
        'lib/core/nested/service_part.dart',
        "part of '../service.dart';\n",
      );
      write('lib/adjacent/excluded.dart', 'class Excluded {}\n');
      Set<String> entries() => directory
          .listSync(recursive: true, followLinks: false)
          .map((entry) => entry.path)
          .toSet();
      final before = entries();
      final configBytes = config.readAsBytesSync();

      final summary = await cli(['inspect', 'project'], 0);
      const rebuild = ['index', '--rebuild'];
      final report = await cli(rebuild, 0, hiddenMarker: directory.path);
      expect(report, {...summary, 'mode': 'resolved_rebuild'});
      expect(report['roots'], ['lib/core', 'lib/core/nested']);
      expect(report['counts'], {
        'libraries': 1,
        'source_files': 2,
        'public_declarations': 1,
        'roles': 0,
      });
      expect(jsonEncode(report), isNot(contains(marker)));
      final fingerprintInventory = await cli(['index'], 0);
      expect(fingerprintInventory, isNot(contains('mode')));
      expect(fingerprintInventory['paths'], hasLength(2));
      await cli([...rebuild, '--changed-only'], 2);
      await cli([...rebuild, '--snapshot', protectedId], 2);
      expect(entries(), before);

      const id = 'rebuilt_graph';
      const capture = [...rebuild, '--snapshot', id];
      const relative = '$coreRegistry/$id.json';
      final path = File(p.joinAll([directory.path, ...relative.split('/')]));
      final corePreview = await cli([
        'core',
        'index',
        id,
        '--include-graph',
        '--dry-run',
      ], 0);
      final preview = await cli(
        [...capture, '--dry-run'],
        0,
        hiddenMarker: directory.path,
      );
      expect(preview['mode'], 'resolved_rebuild');
      expect(preview['inventory'], summary);
      expect(preview['snapshot'], id);
      expect(preview['dry_run'], isTrue);
      expect(preview['files'], [relative]);
      expect(preview['sha256'], corePreview['sha256']);
      expect(path.existsSync(), isFalse);
      expect(entries(), before);

      final saved = await cli(capture, 0, hiddenMarker: directory.path);
      final bytes = path.readAsBytesSync();
      final digest = sha256.convert(bytes).toString();
      expect(saved, {...preview, 'dry_run': false});
      expect(saved['sha256'], {relative: digest});
      expect(utf8.decode(bytes), isNot(contains(marker)));
      final graph = await cli(['core', 'graph', '--snapshot', id], 0);
      expect(graph['snapshot'], {
        'id': id,
        'sha256': digest,
        'schema_version': 2,
        'git': {'status': 'unavailable'},
      });
      expect(graph['nodes'], [
        {
          'id': 'package:rebuild_fixture/core/service.dart',
          'sources': [
            'lib/core/nested/service_part.dart',
            'lib/core/service.dart',
          ],
        },
      ]);
      await cli(capture, 2);

      const legacyId = 'legacy_graph_rebuild';
      await cli(['core', 'index', legacyId], 0);
      final legacy = await cli(['core', 'graph', '--snapshot', legacyId], 4);
      expect(legacy['status'], 'unavailable');
      expect(legacy['snapshot'], containsPair('schema_version', 1));
      final diff = await cli(['core', 'diff', legacyId, id], 0);
      expect(diff['symbols'], {'added': [], 'removed': [], 'changed': []});
      expect(path.readAsBytesSync(), bytes);
      expect(source.readAsStringSync(), service);
      expect(config.readAsBytesSync(), configBytes);
    },
  );

  test('rebuilds known graph evidence under partial coverage', () async {
    configurePackage('partial_rebuild_fixture');
    configureIndex(['lib/missing', 'lib/core']);
    write('lib/core/known.dart', 'class Known {}\n');
    const marker = 'private_broken_rebuild_source';
    write(
      'lib/core/broken.dart',
      "import 'missing.dart';\nclass Broken {}\n// $marker\n",
    );
    final summary = await cli(['inspect', 'project'], 4);
    const rebuild = ['index', '--rebuild'];
    final report = await cli(rebuild, 4, hiddenMarker: directory.path);
    expect(report, {...summary, 'mode': 'resolved_rebuild'});
    expect(report['status'], 'partial');
    expect(report['finding_counts'], {'analysis_errors': 1, 'missing_root': 1});
    expect(report['counts'], {
      'libraries': 1,
      'source_files': 1,
      'public_declarations': 1,
      'roles': 0,
    });

    const id = 'partial_rebuild_graph';
    final captured = await cli(
      [...rebuild, '--snapshot', id],
      4,
      hiddenMarker: marker,
    );
    expect(captured['mode'], 'resolved_rebuild');
    expect(captured['inventory'], summary);
    expect(captured['snapshot'], id);
    expect(captured['files'], ['$coreRegistry/$id.json']);
    final graph = await cli(
      ['core', 'graph', '--snapshot', id],
      4,
      hiddenMarker: directory.path,
    );
    expect(graph['status'], 'partial');
    expect(graph['snapshot'], containsPair('schema_version', 2));
    expect(graph['findings'], hasLength(2));
    expect(graph['nodes'], [
      {
        'id': 'package:partial_rebuild_fixture/core/known.dart',
        'sources': ['lib/core/known.dart'],
      },
    ]);

    write('devkit.yaml', 'profile: [$marker\n');
    final unavailable = await cli(rebuild, 4, hiddenMarker: marker);
    expect(unavailable['status'], 'unavailable');
    expect(unavailable['mode'], 'resolved_rebuild');
    expect(unavailable['roots'], isEmpty);
  });

  test('inventories overlapping configured source roots outside Git', () async {
    configureIndex(['test/support', 'lib/core/nested', 'lib/core', 'lib/core']);
    const nested = 'lib/core/nested/a.dart';
    const core = 'lib/core/z.dart';
    const support = 'test/support/helper.dart';
    const files = {
      core: 'class Base {}\r\n// café private_source_marker\r\n',
      nested: 'int nestedValue() => 1;\n',
      support: 'class TestSupport {}\n',
      'lib/core/notes.txt': 'Not a Dart source\n',
      'lib/core_extra/outside.dart': 'class Outside {}\n',
      'lib/secondary.dart': 'class Secondary {}\n',
      'test/excluded_test.dart': 'void main() {}\n',
    };
    final written = {
      for (final entry in files.entries)
        entry.key: write(entry.key, entry.value),
    };
    Set<String> paths() => directory
        .listSync(recursive: true, followLinks: false)
        .map((entry) => entry.path)
        .toSet();
    final before = paths();
    final config = File(p.join(directory.path, 'devkit.yaml'));
    final configBytes = config.readAsBytesSync();

    final report = await cli(['index'], 0);
    expect(report['status'], 'available');
    expect(report['source_scope'], 'available');
    expect(report['roots'], ['lib/core', 'lib/core/nested', 'test/support']);
    expect(report['scope_findings'], isEmpty);
    expect(report['limits'], {
      'max_files': 128,
      'max_bytes_per_file': 1024 * 1024,
      'max_traversal_entries': 4096,
    });
    expect(report['limitations'], isNotEmpty);
    expect(report, isNot(contains('change_set')));
    expect(report['paths'], [
      for (final path in [nested, core, support])
        fingerprint(path, files[path]!),
    ]);
    expect(report.toString(), isNot(contains('private_source_marker')));
    expect(report.toString(), isNot(contains(directory.path)));
    expect(await cli(['index'], 0), report);
    expect({
      for (final entry in written.entries)
        entry.key: entry.value.readAsStringSync(),
    }, files);
    expect(config.readAsBytesSync(), configBytes);
    expect(paths(), before);
  });

  test(
    'keeps known inventory evidence alongside missing roots and links',
    () async {
      configureIndex(['lib/missing', 'lib/core']);
      const sourcePath = 'lib/core/known.dart';
      const source = 'class Known {}\n';
      write(sourcePath, source);
      final missing = {'path': 'lib/missing', 'status': 'missing'};
      final baseline = await cli(['index'], 4);
      expect(baseline['status'], 'partial');
      expect(baseline['paths'], [fingerprint(sourcePath, source)]);
      expect(baseline['scope_findings'], [missing]);

      const targetContents = 'class ExternalLinkTarget {}\n';
      final target = write('external/target.dart', targetContents);
      const dartLink = 'lib/core/linked.dart';
      const nonDartLink = 'lib/core/linked.txt';
      final links = [
        for (final path in [dartLink, nonDartLink])
          Link(p.joinAll([directory.path, ...path.split('/')])),
      ];
      try {
        for (final link in links) {
          link.createSync(target.path);
        }
      } on FileSystemException {
        // Missing-root coverage still runs where the host disallows links.
        return;
      }

      final report = await cli(['index'], 4);
      expect(report['status'], 'partial');
      expect(report['paths'], [
        fingerprint(sourcePath, source),
        {'path': dartLink, 'status': 'unsafe'},
      ]);
      expect(report['scope_findings'], [
        {'path': nonDartLink, 'status': 'unsafe'},
        missing,
      ]);
      expect(report.toString(), isNot(contains(target.path)));
      expect(report.toString(), isNot(contains('ExternalLinkTarget')));
      expect(target.readAsStringSync(), targetContents);
      for (final link in links) {
        expect(link.targetSync(), target.path);
      }
    },
  );

  test('limits initial source reads in sorted paths', () async {
    configureIndex(['lib/core']);
    const contents = '// Inventory candidate\n';
    String path(int row) =>
        'lib/core/file_${row.toString().padLeft(3, '0')}.dart';
    for (var row = 129; row >= 0; row--) {
      write(path(row), contents);
    }

    final report = await cli(['index'], 4);
    expect(report['status'], 'partial');
    expect(report['scope_findings'], isEmpty);
    expect(report['paths'], [
      for (var row = 0; row < 128; row++) fingerprint(path(row), contents),
      for (var row = 128; row < 130; row++)
        {'path': path(row), 'status': 'budget_exceeded'},
    ]);
  });

  test('reports bounded traversal even for non-Dart entries', () async {
    configureIndex(['lib/core']);
    final root = Directory(p.join(directory.path, 'lib', 'core'))
      ..createSync(recursive: true);
    for (var row = 0; row < 4096; row++) {
      File(p.join(root.path, 'entry_$row.txt')).createSync();
    }

    final clean = await cli(['index'], 0);
    expect(clean['status'], 'clean');
    expect(clean['paths'], isEmpty);
    expect(clean['scope_findings'], isEmpty);

    File(p.join(root.path, 'overflow.txt')).createSync();
    final capped = await cli(['index'], 4);
    expect(capped['status'], 'partial');
    expect(capped['paths'], isEmpty);
    expect(capped['scope_findings'], [
      {'path': 'lib/core', 'status': 'budget_exceeded'},
    ]);
  });

  test(
    'previews and inspects an immutable source inventory snapshot',
    () async {
      configureIndex(['lib/core']);
      const sourcePath = 'lib/core/model.dart';
      const sourceMarker = 'unshared_source_baseline';
      const contents = 'class Model {}\r\n// $sourceMarker\r\n';
      final source = write(sourcePath, contents);
      final inventory = await cli(['index'], 0);
      expect(inventory['paths'], [fingerprint(sourcePath, contents)]);

      const id = 'initial_baseline';
      const relative = '$indexRegistry/$id.json';
      const capture = ['index', '--snapshot', id];
      final snapshot = indexSnapshot(id);
      final preview = await cli([...capture, '--dry-run'], 0);
      expect(preview['snapshot'], id);
      expect(preview['dry_run'], isTrue);
      expect(preview['files'], [relative]);
      expect(preview['inventory'], inventory);
      expect(snapshot.existsSync(), isFalse);
      expect(
        Directory(p.join(directory.path, '.devkit')).existsSync(),
        isFalse,
      );

      final applied = await cli(capture, 0);
      expect(applied['snapshot'], id);
      expect(applied['dry_run'], isFalse);
      expect(applied['files'], [relative]);
      expect(applied['inventory'], inventory);
      final bytes = snapshot.readAsBytesSync();
      final digest = sha256.convert(bytes).toString();
      expect(applied['sha256'], {relative: digest});
      expect(applied['sha256'], preview['sha256']);
      expect(utf8.decode(bytes), isNot(contains(sourceMarker)));
      expect(source.readAsStringSync(), contents);

      source.writeAsStringSync('class UpdatedModel {}\n');
      await cli(capture, 2);
      configureIndex(['lib/replacement']);
      write('lib/replacement/other.dart', 'class Other {}\n');
      await expectIndexSnapshot(id, inventory, digest);
      final broken = write('devkit.yaml', 'profile: [broken\n');
      await expectIndexSnapshot(id, inventory, digest);
      expect(broken.readAsStringSync(), 'profile: [broken\n');
      expect(source.readAsStringSync(), 'class UpdatedModel {}\n');
      expect(snapshot.readAsBytesSync(), bytes);
    },
  );

  test(
    'captures partial inventory while respecting protected destinations',
    () async {
      write('devkit.yaml', '''
schema_version: 1
profile: minimal
infrastructure_roots: [lib/core, lib/missing]
protected_paths: [$indexRegistry/blocked.json]
''');
      const path = 'lib/core/known.dart';
      const contents = 'class Known {}\n';
      final source = write(path, contents);
      await cli(['index', '--snapshot', 'blocked'], 2);
      expect(indexSnapshot('blocked').existsSync(), isFalse);
      expect(
        Directory(p.join(directory.path, '.devkit')).existsSync(),
        isFalse,
      );

      const id = 'partial_inventory';
      final captured = await cli(['index', '--snapshot', id], 4);
      expect(captured['snapshot'], id);
      expect(captured['files'], ['$indexRegistry/$id.json']);
      final inventory = captured['inventory'] as Map<String, dynamic>;
      expect(inventory['status'], 'partial');
      expect(inventory['paths'], [fingerprint(path, contents)]);
      expect(inventory['scope_findings'], [
        {'path': 'lib/missing', 'status': 'missing'},
      ]);
      final snapshot = indexSnapshot(id);
      final bytes = snapshot.readAsBytesSync();
      final digest = sha256.convert(bytes).toString();
      expect(captured['sha256'], {'$indexRegistry/$id.json': digest});
      await expectIndexSnapshot(id, inventory, digest, expected: 4);
      expect(snapshot.readAsBytesSync(), bytes);
      expect(source.readAsStringSync(), contents);
    },
  );

  test(
    'rejects malformed and unsafe index snapshots without disclosure',
    () async {
      configureIndex(['lib/core']);
      const source = 'lib/core/model.dart';
      write(source, 'class Model {}\n');
      const marker = 'unshared_snapshot_value';
      await cli(['index', '--snapshot', 'Invalid-ID'], 2);
      await cli(['index', 'inspect', '../$marker'], 2, hiddenMarker: marker);
      await cli(['index', 'diff', '../$marker'], 2, hiddenMarker: marker);
      await cli(['index', 'diff', 'no_such_baseline'], 2);
      expect(
        Directory(p.join(directory.path, '.devkit')).existsSync(),
        isFalse,
      );

      write('$indexRegistry/corrupt.json', '{$marker');
      await cli(['index', 'inspect', 'corrupt'], 2, hiddenMarker: marker);
      await cli(['index', 'diff', 'corrupt'], 2, hiddenMarker: marker);
      await cli(['index', '--snapshot', 'reference'], 0);
      final reference = indexSnapshot('reference');
      final contents = reference.readAsStringSync();
      final unsafe = contents.replaceFirst(
        jsonEncode(source),
        '"../$marker.dart"',
      );
      expect(unsafe, isNot(contents));
      write('$indexRegistry/unsafe_path.json', unsafe);
      await cli(['index', 'inspect', 'unsafe_path'], 2, hiddenMarker: marker);

      final target = write('$marker.json', contents);
      final link = Link(indexSnapshot('linked').path);
      try {
        link.createSync(target.path);
      } on FileSystemException {
        // Record validation still runs where the host disallows links.
        return;
      }
      await cli(['index', 'inspect', 'linked'], 2, hiddenMarker: marker);
      await cli(['index', '--snapshot', 'linked'], 2, hiddenMarker: marker);
      expect(reference.readAsStringSync(), contents);
      expect(target.readAsStringSync(), contents);
      expect(link.targetSync(), target.path);
    },
  );

  Map<String, Object?> changedFingerprint(
    String path,
    String before,
    String after,
  ) => {
    'path': path,
    'before_sha256': sha256.convert(utf8.encode(before)).toString(),
    'after_sha256': sha256.convert(utf8.encode(after)).toString(),
  };

  test(
    'compares complete source membership and exact hashes without writes',
    () async {
      configureIndex(['lib/core/nested', 'lib/core']);
      const unchanged = ['lib/core/a_stable.dart', 'lib/core/z_stable.dart'];
      const modified = ['lib/core/edited.dart', 'lib/core/nested/edited.dart'];
      const removed = ['lib/core/a_removed.dart', 'lib/core/z_removed.dart'];
      const added = ['lib/core/a_added.dart', 'lib/core/z_added.dart'];
      const marker = 'unshared_diff_source';
      final baselineFiles = [...unchanged, ...modified, ...removed]..sort();
      String original(String path) => '// Original $path\r\n';
      String edited(String path) => '// Edit $path café $marker\n';
      final storedFiles = {
        for (final path in baselineFiles.reversed)
          path: write(path, original(path)),
      };
      const id = 'membership_before';
      await cli(['index', '--snapshot', id], 0);
      final snapshot = indexSnapshot(id);
      final bytes = snapshot.readAsBytesSync();
      const command = ['index', 'diff', id];
      final identical = await cli(command, 0);
      expect(identical['status'], 'available');
      expect(identical['coverage'], {
        'baseline_status': 'available',
        'current_status': 'available',
        'scope_match': true,
        'membership': 'complete',
      });
      expect(identical['unchanged'], baselineFiles);
      for (final field in ['added', 'removed', 'changed', 'unresolved']) {
        expect(identical[field], isEmpty, reason: field);
      }

      for (final path in modified.reversed) {
        storedFiles[path]!.writeAsStringSync(edited(path));
      }
      for (final path in removed) {
        storedFiles[path]!.deleteSync();
      }
      for (final path in added.reversed) {
        write(path, '// Added source\n');
      }
      configureIndex(['lib/core', 'lib/core/nested']);
      Map<String, List<int>> projectFiles() => {
        for (final file
            in directory
                .listSync(recursive: true, followLinks: false)
                .whereType<File>())
          file.path: file.readAsBytesSync(),
      };
      final filesBefore = projectFiles();

      final report = await cli(command, 0, hiddenMarker: marker);
      expect(report['status'], 'available');
      expect(report['snapshot'], {
        'id': id,
        'sha256': sha256.convert(bytes).toString(),
        'schema_version': 1,
      });
      expect(report['baseline_roots'], ['lib/core', 'lib/core/nested']);
      expect(report['current_roots'], report['baseline_roots']);
      expect(report['coverage'], identical['coverage']);
      expect(report['baseline_scope_findings'], isEmpty);
      expect(report['current_scope_findings'], isEmpty);
      expect(report['added'], added);
      expect(report['removed'], removed);
      expect(report['changed'], [
        for (final path in modified)
          changedFingerprint(path, original(path), edited(path)),
      ]);
      expect(report['unchanged'], unchanged);
      expect(report['unresolved'], isEmpty);
      expect(report['limitations'], isNotEmpty);
      expect(report.toString(), isNot(contains(directory.path)));
      expect(await cli(command, 0), report);
      expect(projectFiles(), filesBefore);
      expect(snapshot.readAsBytesSync(), bytes);

      storedFiles[modified.last]!.deleteSync();
      Directory(p.join(directory.path, 'lib', 'core', 'nested')).deleteSync();
      final currentGap = await cli(command, 4);
      expect(currentGap['coverage'], {
        'baseline_status': 'available',
        'current_status': 'partial',
        'scope_match': true,
        'membership': 'partial',
      });
      expect(currentGap['baseline_scope_findings'], isEmpty);
      expect(currentGap['current_scope_findings'], [
        {'path': 'lib/core/nested', 'status': 'missing'},
      ]);
      expect(currentGap['added'], isEmpty);
      expect(currentGap['removed'], isEmpty);
      expect(
        currentGap['unresolved'],
        contains(
          equals({
            'path': modified.last,
            'baseline_status': 'fingerprinted',
            'current_status': 'not_observed',
          }),
        ),
      );
    },
  );

  test(
    'keeps positive comparisons with a partial captured inventory',
    () async {
      configureIndex(['lib/core', 'lib/missing']);
      const beforeOnly = 'lib/core/before.dart';
      const afterOnly = 'lib/core/after.dart';
      const edited = 'lib/core/edited.dart';
      const recovered = 'lib/core/recovered.dart';
      const stable = 'lib/core/stable.dart';
      const oldContents = 'class Before {}\n';
      const newContents = 'class After {}\n';
      final removedFile = write(beforeOnly, oldContents);
      write(edited, oldContents);
      write(recovered, ' ' * (1024 * 1024 + 1));
      write(stable, oldContents);
      const id = 'partial_before';
      await cli(['index', '--snapshot', id], 4);

      removedFile.deleteSync();
      write(afterOnly, newContents);
      write(edited, newContents);
      write(recovered, newContents);
      write('lib/missing/notes.txt', 'Restored configured directory\n');

      final report = await cli(['index', 'diff', id], 4);
      expect(report['status'], 'partial');
      expect(report['coverage'], {
        'baseline_status': 'partial',
        'current_status': 'available',
        'scope_match': true,
        'membership': 'partial',
      });
      expect(report['baseline_scope_findings'], [
        {'path': 'lib/missing', 'status': 'missing'},
      ]);
      expect(report['current_scope_findings'], isEmpty);
      expect(report['added'], isEmpty);
      expect(report['removed'], isEmpty);
      expect(report['changed'], [
        changedFingerprint(edited, oldContents, newContents),
      ]);
      expect(report['unchanged'], [stable]);
      expect(report['unresolved'], [
        {
          'path': afterOnly,
          'baseline_status': 'not_observed',
          'current_status': 'fingerprinted',
        },
        {
          'path': beforeOnly,
          'baseline_status': 'fingerprinted',
          'current_status': 'not_observed',
        },
        {
          'path': recovered,
          'baseline_status': 'oversized',
          'current_status': 'fingerprinted',
        },
      ]);
    },
  );

  test('keeps positive comparisons when configured roots differ', () async {
    configureIndex(['lib/core', 'lib/retired']);
    const shared = 'lib/core/shared.dart';
    const retired = 'lib/retired/previous.dart';
    const added = 'lib/current/new.dart';
    const before = 'class Old {}\n';
    const after = 'class New {}\n';
    write(shared, before);
    write(retired, before);
    const id = 'earlier_scope';
    await cli(['index', '--snapshot', id], 0);

    configureIndex(['lib/current', 'lib/core']);
    write(shared, after);
    write(added, after);
    final report = await cli(['index', 'diff', id], 4);
    expect(report['status'], 'partial');
    expect(report['baseline_roots'], ['lib/core', 'lib/retired']);
    expect(report['current_roots'], ['lib/core', 'lib/current']);
    expect(report['coverage'], {
      'baseline_status': 'available',
      'current_status': 'available',
      'scope_match': false,
      'membership': 'partial',
    });
    expect(report['added'], isEmpty);
    expect(report['removed'], isEmpty);
    expect(report['changed'], [changedFingerprint(shared, before, after)]);
    expect(report['unchanged'], isEmpty);
    expect(report['unresolved'], [
      {
        'path': added,
        'baseline_status': 'not_observed',
        'current_status': 'fingerprinted',
      },
      {
        'path': retired,
        'baseline_status': 'fingerprinted',
        'current_status': 'not_observed',
      },
    ]);
  });

  test(
    'custom profile generates only allowed files and respects dry-run',
    () async {
      write('devkit.yaml', '''
schema_version: 1
profile: vertical_slice
infrastructure_roots: [lib/shared]
generators:
  command_receipt:
    content: 'final class {{class_name}}Receipt {}'
    output: 'lib/commands/{{name}}'
    naming: '{{name}}_receipt.dart'
  blocked:
    content: 'final class {{class_name}} {}'
    output: lib/shared
    naming: '{{name}}.dart'
''');
      final preview = await cli([
        'make',
        'command_receipt',
        'logout',
        '--dry-run',
      ], 0);
      const target = 'lib/commands/logout/logout_receipt.dart';
      final file = File(p.joinAll([directory.path, ...target.split('/')]));
      expect(preview['files'], [target]);
      expect(file.existsSync(), isFalse);
      final written = await cli(['make', 'command_receipt', 'logout'], 0);
      expect(written['sha256'], preview['sha256']);
      expect(file.readAsStringSync(), contains('class LogoutReceipt'));
      await cli(['make', 'model', 'user'], 2);
      await cli(['make', 'blocked', 'protected'], 2);
      await cli(['make', 'command_receipt', 'logout'], 2);
      expect(file.readAsStringSync(), contains('class LogoutReceipt'));
    },
  );

  test(
    'validates active and exact installed profiles without writes',
    () async {
      expect(await cli(['profile', 'validate'], 0), {
        'valid': true,
        'id': 'minimal',
        'version': null,
        'source': 'built-in',
      });
      expect(directory.listSync(), isEmpty);

      write('profile.yaml', 'schema_version: 1\nid: custom\nversion: 1.0.0\n');
      await cli(['profile', 'import', 'profile.yaml'], 0);
      final config = write('devkit.yaml', 'profile: [unclosed');
      final expected = {
        'valid': true,
        'id': 'custom',
        'version': '1.0.0',
        'source': 'catalog',
      };
      expect(
        await cli(['profile', 'validate', 'custom', '1.0.0'], 0),
        expected,
      );
      await cli(['profile', 'validate', 'custom'], 2);
      await cli(['profile', 'validate', 'custom', '2.0.0'], 2);
      await cli(['profile', 'validate'], 2);
      expect(config.readAsStringSync(), 'profile: [unclosed');

      config.writeAsStringSync(
        'schema_version: 1\nprofile: custom\nprofile_version: 1.0.0\n',
      );
      expect(await cli(['profile', 'validate'], 0), expected);
    },
  );

  test(
    'inspects rules and validates skill manifest metadata offline',
    () async {
      write('devkit.yaml', '''
schema_version: 1
profile: minimal
rules:
  - id: WRK-001
    severity: error
    enforcement: deterministic
    validator: required_paths
    config:
      paths: ['lib/**/*.dart']
''');
      write('skills/verify/SKILL.md', '''
---
name: verify
description: Review a local change.
---
Read-only inspection must not return the skill body.
''');
      final skill = await cli(['skill', 'inspect', 'verify'], 0);
      expect((skill['skill'] as Map)['name'], 'verify');
      expect(jsonEncode(skill), isNot(contains('skill body')));
      final skills = await cli(['skill', 'validate', 'verify'], 0);
      expect(skills['valid'], isTrue);
      expect(skills['skills'], [skill['skill']]);
      final rule = await cli(['rule', 'inspect', 'WRK-001'], 0);
      expect((rule['rule'] as Map)['id'], 'WRK-001');
      await cli(['skill', 'inspect', 'unknown'], 2);
      await cli(['rule', 'inspect', 'unknown'], 2);
      write('skills/broken/SKILL.md', 'No front matter.');
      await cli(['skill', 'validate'], 2);
    },
  );

  test('inspects explicit skill resources as sorted paths only', () async {
    write('devkit.yaml', '''
schema_version: 1
profile: minimal
skills: [team/verify]
''');
    const fixtures = {
      'team/verify/SKILL.md': '---\nname: verify\ndescription: Review a change.\n---\nmanifest_body_marker',
      'team/verify/scripts/check.dart': 'script_body_marker',
      'team/verify/references/guide.md': 'reference_body_marker',
      'team/verify/examples/sample.json': 'example_body_marker',
      'team/verify/assets/z.txt': 'asset_body_marker',
      'team/verify/assets/nested/a.txt': 'asset_body_marker',
      'team/verify/notes/ignored.md': 'extra_directory_marker',
      'team/neighbor/references/ignored.md': 'outside_skill_marker',
    };
    final files = {
      for (final entry in fixtures.entries)
        entry.key: write(entry.key, entry.value),
    };
    final pathsBefore = directory
        .listSync(recursive: true)
        .map((entry) => entry.path)
        .toSet();

    const command = ['skill', 'inspect', 'verify'];
    final baseline = (await cli(command, 0))['skill'] as Map;
    expect(baseline, isNot(contains('resources')));
    final report = await cli([...command, '--resources'], 0);
    expect(report['skill'], {
      ...baseline,
      'resources': {
        'status': 'complete',
        'files': [
          {'kind': 'asset', 'path': 'assets/nested/a.txt'},
          {'kind': 'asset', 'path': 'assets/z.txt'},
          {'kind': 'example', 'path': 'examples/sample.json'},
          {'kind': 'reference', 'path': 'references/guide.md'},
          {'kind': 'script', 'path': 'scripts/check.dart'},
        ],
        'skipped': {},
      },
    });
    final rendered = jsonEncode(report);
    expect(rendered, isNot(contains('_body_marker')));
    expect(rendered, isNot(contains('outside_skill_marker')));
    expect(rendered, isNot(contains('extra_directory_marker')));
    await cli([...command, '--unknown-option'], 2);
    await cli([...command, '--resources', 'extra'], 2);
    expect({
      for (final entry in files.entries)
        entry.key: entry.value.readAsStringSync(),
    }, fixtures);
    expect(
      directory.listSync(recursive: true).map((entry) => entry.path).toSet(),
      pathsBefore,
    );
  });

  test(
    'retains skill metadata when resource inspection is partial',
    () async {
      write('devkit.yaml', 'schema_version: 1\nprofile: minimal\n');
      write(
        'skills/verify/SKILL.md',
        '---\nname: verify\ndescription: Review a change.\n---\n',
      );
      final local = write(
        'skills/verify/references/local.md',
        'local_body_marker',
      );
      final outside = Directory.systemTemp.createTempSync(
        'devkit-skill-external-',
      );
      addTearDown(() => outside.deleteSync(recursive: true));
      final external = File(p.join(outside.path, 'external.md'))
        ..writeAsStringSync('external_body_marker');
      Link(p.join(local.parent.path, 'linked.md')).createSync(external.path);

      final report = await cli([
        'skill',
        'inspect',
        'verify',
        '--resources',
      ], 4);
      final skill = report['skill'] as Map;
      expect(skill['name'], 'verify');
      final resources = skill['resources'] as Map;
      expect(resources['status'], 'partial');
      expect(resources['files'], [
        {'kind': 'reference', 'path': 'references/local.md'},
      ]);
      expect(resources['skipped'], isNotEmpty);
      expect(jsonEncode(report), isNot(contains(external.path)));
      expect(jsonEncode(report), isNot(contains('_body_marker')));
    },
    skip: Platform.isWindows
        ? 'Symlink creation can require elevation.'
        : false,
  );

  test(
    'diffs exact local skill bundles outside the configured inventory',
    () async {
      const before = 'history/before/verify';
      const after = 'history/after/verify';
      const fixtures = {
        'devkit.yaml':
            'schema_version: 1\nprofile: minimal\nskills: [team/selected]\n',
        '$before/SKILL.md': '''
---
name: verify
description: old_description_marker
metadata: {version: '1'}
---
old_instructions_marker
''',
        '$after/SKILL.md': '''
---
name: verify
description: new_description_marker
compatibility: compatibility_value_marker
metadata: {version: '2'}
---
new_instructions_marker
''',
        '$before/examples/old.json': 'removed_body_marker',
        '$after/examples/z.json': 'added_z_body_marker',
        '$after/examples/a.json': 'added_a_body_marker',
        '$before/references/guide.md': 'old_resource_marker',
        '$after/references/guide.md': 'new_resource_marker',
        '$before/scripts/check.dart': 'same_script_marker',
        '$after/scripts/check.dart': 'same_script_marker',
      };
      for (final entry in fixtures.entries) {
        write(entry.key, entry.value);
      }

      final result = await cli(['skill', 'diff', before, '$after/SKILL.md'], 0);
      expect(result['status'], 'complete');
      expect(result['before'], '$before/SKILL.md');
      expect(result['after'], '$after/SKILL.md');
      expect(result['metadata_changed_fields'], [
        'compatibility',
        'description',
        'metadata',
      ]);
      expect(result['instructions'], 'changed');
      expect(result['resources'], {
        'added': ['examples/a.json', 'examples/z.json'],
        'removed': ['examples/old.json'],
        'changed': ['references/guide.md'],
        'unverified': <String>[],
        'before_inventory': 'complete',
        'after_inventory': 'complete',
      });
      final rendered = jsonEncode(result);
      expect(rendered, isNot(contains('_marker')));
      expect(rendered, isNot(matches(RegExp(r'[a-fA-F0-9]{64}'))));

      for (final invalid in [
        '../outside/verify',
        p.join(directory.path, 'history', 'before', 'verify'),
        '$before/references/guide.md',
      ]) {
        await cli(['skill', 'diff', invalid, after], 2);
      }
      expect({
        for (final file
            in directory.listSync(recursive: true).whereType<File>())
          p.split(p.relative(file.path, from: directory.path)).join('/'): file
              .readAsStringSync(),
      }, fixtures);
    },
  );

  test(
    'skill diff returns partial evidence when a resource is linked',
    () async {
      const before = 'versions/old/verify';
      const after = 'versions/new/verify';
      const manifest =
          '---\nname: verify\ndescription: Compare versions.\n---\n';
      write('$before/SKILL.md', manifest);
      write('$after/SKILL.md', manifest);
      final normal = write('$before/references/local.md', 'same content');
      write('$after/references/local.md', 'same content');
      final sibling = write('outside/other.md', 'private_link_body_marker');
      Link(p.join(normal.parent.path, 'linked.md')).createSync(sibling.path);

      final report = await cli(['skill', 'diff', before, after], 4);
      expect(report['status'], 'partial');
      expect(report['instructions'], 'unchanged');
      expect(report['metadata_changed_fields'], isEmpty);
      final resources = report['resources'] as Map;
      expect(resources['before_inventory'], 'partial');
      expect(resources['after_inventory'], 'complete');
      final rendered = jsonEncode(report);
      expect(rendered, isNot(contains(sibling.path)));
      expect(rendered, isNot(contains('private_link_body_marker')));
    },
    skip: Platform.isWindows
        ? 'Symlink creation can require elevation.'
        : false,
  );

  test(
    'uses a pinned local profile without dropping its path protections',
    () async {
      write('profile.yaml', '''
schema_version: 1
id: custom
version: 1.0.0
protected_paths: [lib/core]
generators:
  receipt:
    content: 'final class {{class_name}}Receipt {}'
    output: lib/receipts
    naming: '{{name}}.dart'
  collision:
    content: 'final class {{class_name}} {}'
    output: lib/core
    naming: '{{name}}.dart'
''');
      await cli(['profile', 'import', 'profile.yaml', '--dry-run'], 0);
      expect((await cli(['profile', 'list'], 0))['installed'], isEmpty);
      await cli(['profile', 'import', 'profile.yaml'], 0);
      await cli([
        'init',
        '--profile',
        'custom',
        '--profile-version',
        '1.0.0',
      ], 0);
      expect((await cli(['profile', 'inspect'], 0))['source'], 'catalog');
      await cli(['make', 'receipt', 'payment'], 0);
      await cli(['make', 'collision', 'payment'], 2);
      expect(
        File(p.join(directory.path, 'lib', 'core', 'payment.dart'))
            .existsSync(),
        isFalse,
      );
    },
  );

  test('generates code that uses a resolved project contract', () async {
    write('pubspec.yaml', 'name: core_fixture\nenvironment:\n  sdk: ^3.13.0\n');
    final shared = write('lib/core/client.dart', '''
final class AppClient {
  String status() => 'Ready';
}
''');
    final resolution = await Process.run(Platform.resolvedExecutable, [
      'pub',
      'get',
      '--offline',
    ], workingDirectory: directory.path);
    expect(resolution.exitCode, 0, reason: resolution.stderr.toString());
    write('devkit.yaml', '''
schema_version: 1
profile: core_fixture
infrastructure_roots: [lib/core]
infrastructure_roles:
  request_client:
    symbol: AppClient
    source: lib/core/client.dart
    library_uri: 'package:core_fixture/core/client.dart'
generators:
  connection_report:
    content: |
      import '{{client_import}}';
      void main() => print({{client_type}}().status());
    output: bin
    naming: '{{name}}.dart'
    variables:
      client_import: null
      client_type: null
generator_role_bindings:
  connection_report:
    client_import: {role: request_client, select: import_uri}
    client_type: {role: request_client, select: symbol}
''');
    final before = shared.readAsStringSync();
    final config = File(p.join(directory.path, 'devkit.yaml'));
    final selected = config.readAsStringSync();
    config.writeAsStringSync(
      selected.replaceFirst(
        'source: lib/core/client.dart',
        'source: lib/core/other.dart',
      ),
    );
    await cli(['make', 'connection_report', 'summary', '--journal'], 2);
    expect(Directory(p.join(directory.path, 'bin')).existsSync(), isFalse);
    config.writeAsStringSync(selected);
    await cli([
      'make',
      'connection_report',
      'summary',
      '--var',
      'client_type=Other',
    ], 2);
    await cli(['make', 'connection_report', 'summary', '--dry-run'], 0);
    expect(Directory(p.join(directory.path, 'bin')).existsSync(), isFalse);
    await cli(['make', 'connection_report', 'summary'], 0);
    final result = await Process.run(Platform.resolvedExecutable, [
      'run',
      'bin/summary.dart',
    ], workingDirectory: directory.path);
    expect(result.exitCode, 0, reason: result.stderr.toString());
    expect(result.stdout.toString().trim(), 'Ready');
    expect(shared.readAsStringSync(), before);
  });

  test('traces a changed pinned role to a runnable consumer and rejects stale generation', () async {
    configurePackage('shelf');
    const original = '''
class Catalog {
  static const keys = ['north'];
  String read(String key) => key.toUpperCase();
}
final shared = Catalog();
''';
    final shared = write('lib/src/catalog.dart', original);
    write('lib/public.dart', "export 'src/catalog.dart';");
    write('shelf.yaml', '''
schema_version: 1
id: shelf
version: 1.0.0
protected_paths: [lib/src, lib/public.dart]
infrastructure_roles:
  reader:
    symbol: Catalog
    library_uri: package:shelf/public.dart
    required_static_fields: {keys: 'List<String>'}
    required_methods:
      - name: read
        return_type: String
        parameters: [{type: String, named: false, required: true}]
  instance:
    symbol: shared
    library_uri: package:shelf/public.dart
    required_variable_type: Catalog
generators:
  report:
    output: bin
    naming: '{{name}}.dart'
    variables: {uri: null, reader: null, instance: null}
    content: |
      import '{{uri}}';
      void main() => print({{instance}}.read({{reader}}.keys.first));
  other:
    output: bin
    naming: '{{name}}.dart'
    variables: {uri: null}
    content: "import '{{uri}}';"
''');
    await cli(['profile', 'import', 'shelf.yaml'], 0);
    write('devkit.yaml', '''
schema_version: 1
profile: shelf
profile_version: 1.0.0
infrastructure_roots: [lib/src]
generator_role_bindings:
  report:
    uri: {role: reader, select: import_uri}
    reader: {role: reader, select: symbol}
    instance: {role: instance, select: symbol}
  other:
    uri: {role: instance, select: import_uri}
''');
    const make = ['make', 'report', 'summary', '--journal'];
    await cli(['core', 'index', 'original'], 0);
    final plan = await cli([...make, '--dry-run'], 0);
    final apply = [...make, '--expect-plan', plan['plan_sha256'] as String];
    shared.writeAsStringSync(
      original.replaceFirst('String read(', 'String? read('),
    );
    await cli(['core', 'index', 'drift', '--include-graph'], 0);
    final before = projectDigests();
    final change = await cli(['core', 'diff', 'original', 'drift'], 0);
    expect(change['affected_roles'], ['reader']);
    expect(change['generator_impact']['affected_generators'], ['report']);
    await cli(apply, 2);
    expect(projectDigests(), before);
    shared.writeAsStringSync(original);
    final receipt = await cli(apply, 0);
    expect(receipt['sha256'], plan['sha256']);
    expect(shared.readAsStringSync(), original);
    final result = await Process.run(Platform.resolvedExecutable, [
      'bin/summary.dart',
    ], workingDirectory: directory.path);
    expect(result.exitCode, 0, reason: result.stderr.toString());
    expect(result.stdout.toString().trim(), 'NORTH');
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('records and exports scoped requirements with no design link', () async {
    await cli(['init'], 0);
    write('inventory.yaml', '''
schema_version: 1
scope: catalog
name: inventory
type: read
requirements: [List the inventory.]
acceptance: [Show an empty state when there are no items.]
unknowns: [Confirm caching requirements.]
design_refs:
  - url: https://www.figma.com/design/abc/Example?node-id=1-2
    role: list
pending_enhancements:
  - id: design_review
    area: ui
    reason: Review reference frame.
''');
    await cli(['feature', 'import', 'inventory.yaml', '--dry-run'], 0);
    expect((await cli(['feature', 'list'], 0))['features'], isEmpty);
    await cli(['feature', 'import', 'inventory.yaml'], 0);
    expect(
      (await cli(['feature', 'pending'], 0))['enhancements'],
      hasLength(1),
    );
    final handoff = await cli(['feature', 'export', 'catalog', 'inventory'], 0);
    expect(handoff['kind'], 'feature_handoff');
    expect(jsonEncode(handoff), isNot(contains('figma.com')));
    expect(jsonEncode(handoff), contains('Confirm caching requirements'));
    final withDecisions = await cli([
      'feature',
      'export',
      'catalog',
      'inventory',
      '--include-decisions',
    ], 0);
    expect(withDecisions['architecture_decisions'], isEmpty);
    await cli([
      'feature',
      'export',
      'catalog',
      'inventory',
      '--max-bytes',
      '1',
    ], 2);
  });

  test(
    'inspects exact recorded feature identities without active configuration',
    () async {
      await cli(['init'], 0);
      const marker = 'private_feature_lookup';
      final draft = write('feature.yaml', '''
schema_version: 1
scope: zeta
name: inventory
type: write
requirements: [${marker}_write_requirement]
acceptance: [${marker}_write_acceptance]
''');
      await cli(['feature', 'import', 'feature.yaml'], 0);
      draft.writeAsStringSync('''
schema_version: 2
scope: alpha
name: inventory
type: read
profile: private_fixture_profile
profile_version: 1.2.3
requirements: [${marker}_requirement, ${marker}_secondary]
acceptance: [${marker}_acceptance]
unknowns: [${marker}_unknown]
pending_enhancements:
  - id: later
    area: detail
    reason: ${marker}_reason
    required_inputs: [${marker}_context]
design_refs:
  - url: https://www.figma.com/design/a1b2c3/$marker?node-id=1-2
    role: detail
''');
      await cli(['feature', 'import', 'feature.yaml'], 0);
      const brokenConfig = 'profile: [invalid\n';
      write('devkit.yaml', brokenConfig);
      Map<String, List<int>> projectFiles() => {
        for (final entry
            in directory
                .listSync(recursive: true, followLinks: false)
                .whereType<File>())
          entry.path: entry.readAsBytesSync(),
      };
      final files = projectFiles();

      final ambiguous = await cli(
        ['inspect', 'feature', 'inventory'],
        4,
        hiddenMarker: marker,
      );
      expect(ambiguous['status'], 'ambiguous');
      expect(ambiguous['match'], 'ambiguous');
      expect(ambiguous['query'], 'inventory');
      expect(ambiguous['coverage'], {
        'status': 'available',
        'scope': 'recorded_feature_catalog',
        'finding_counts': <String, int>{},
      });
      expect(ambiguous['limitations'], isNotEmpty);
      final alpha = {
        'id': 'alpha/inventory',
        'scope': 'alpha',
        'name': 'inventory',
        'type': 'read',
        'path': '$featureCatalog/alpha/inventory.yaml',
        'status': 'verification_pending',
        'schema_version': 2,
        'counts': {
          'requirements': 2,
          'acceptance': 1,
          'unknowns': 1,
          'pending_enhancements': 1,
        },
      };
      expect(ambiguous['candidates'], [
        alpha,
        {
          'id': 'zeta/inventory',
          'scope': 'zeta',
          'name': 'inventory',
          'type': 'write',
          'path': '$featureCatalog/zeta/inventory.yaml',
          'status': 'verification_pending',
          'schema_version': 1,
          'counts': {
            'requirements': 1,
            'acceptance': 1,
            'unknowns': 0,
            'pending_enhancements': 0,
          },
        },
      ]);
      expect(jsonEncode(ambiguous), isNot(contains('private_fixture_profile')));
      final scoped = await cli(
        ['inspect', 'feature', 'alpha/inventory'],
        0,
        hiddenMarker: directory.path,
      );
      expect(scoped['status'], 'resolved');
      expect(scoped['match'], 'resolved');
      expect(scoped['query'], 'alpha/inventory');
      expect(scoped['coverage'], ambiguous['coverage']);
      expect(scoped['candidates'], [alpha]);

      final missing = await cli(['inspect', 'feature', 'invent'], 5);
      expect(missing['status'], 'missing');
      expect(missing['match'], 'missing');
      expect(missing['coverage'], ambiguous['coverage']);
      expect(missing['candidates'], isEmpty);
      for (final invalid in [
        '../inventory',
        'alpha/inventory/extra',
        'Alpha/inventory',
      ]) {
        await cli(['inspect', 'feature', invalid], 2);
      }
      expect(projectFiles(), files);
    },
  );

  test(
    'retains known feature matches alongside malformed matching records',
    () async {
      write('$featureCatalog/valid/inventory.yaml', '''
schema_version: 1
scope: valid
name: inventory
type: read
requirements: [Summarize records.]
acceptance: [Show the summary.]
''');
      const marker = 'private_corrupt_feature';
      const invalidDocument = 'requirements: [$marker\n';
      final unrelated = write(
        '$featureCatalog/broken/unrelated.yaml',
        invalidDocument,
      );
      const command = ['inspect', 'feature', 'inventory'];
      final original = await cli(command, 0, hiddenMarker: marker);
      expect(original['status'], 'resolved');
      expect(original['coverage'], containsPair('finding_counts', isEmpty));

      final malformed = write(
        '$featureCatalog/broken/inventory.yaml',
        invalidDocument,
      );
      final partial = await cli(command, 4, hiddenMarker: marker);
      expect(partial['status'], 'partial');
      expect(partial['match'], 'resolved');
      expect(partial['coverage'], {
        'status': 'partial',
        'scope': 'recorded_feature_catalog',
        'finding_counts': {'invalid_record': 1},
      });
      expect(partial['candidates'], original['candidates']);
      final scoped = await cli(
        ['inspect', 'feature', 'valid/inventory'],
        0,
        hiddenMarker: directory.path,
      );
      expect(scoped['status'], 'resolved');
      expect(scoped['coverage'], original['coverage']);
      expect(scoped['candidates'], original['candidates']);
      final invalid = await cli(
        ['inspect', 'feature', 'broken/inventory'],
        4,
        hiddenMarker: marker,
      );
      expect(invalid['status'], 'partial');
      expect(invalid['match'], 'missing');
      expect(invalid['candidates'], isEmpty);
      expect(invalid['coverage'], partial['coverage']);
      expect(malformed.readAsStringSync(), invalidDocument);
      expect(unrelated.readAsStringSync(), invalidDocument);
    },
  );

  test(
    'reports feature inspection unavailable for an obstructed catalog',
    () async {
      const command = ['inspect', 'feature', 'inventory'];
      final absent = await cli(command, 5);
      expect(absent['status'], 'missing');
      expect(absent['coverage'], containsPair('status', 'available'));

      const marker = 'private_catalog_obstruction';
      final catalog = write(featureCatalog, marker);
      final blocked = await cli(command, 4, hiddenMarker: marker);
      expect(blocked['status'], 'unavailable');
      expect(blocked['match'], 'not_evaluated');
      expect(blocked['coverage'], {
        'status': 'unavailable',
        'scope': 'recorded_feature_catalog',
        'finding_counts': {'catalog_unavailable': 1},
      });
      expect(blocked['candidates'], isEmpty);
      expect(catalog.readAsStringSync(), marker);
      catalog.deleteSync();

      final external = Directory.systemTemp.createTempSync(
        'devkit-external-feature-',
      );
      addTearDown(() => external.deleteSync(recursive: true));
      final link = Link(catalog.path);
      try {
        link.createSync(external.path);
      } on FileSystemException {
        // The regular file assertion still runs where the host disallows links.
        return;
      }
      final linked = await cli(command, 4, hiddenMarker: external.path);
      expect(linked['status'], 'unavailable');
      expect(linked['match'], 'not_evaluated');
      expect(linked['coverage'], blocked['coverage']);
      expect(linked['candidates'], isEmpty);
      expect(link.targetSync(), external.path);
    },
  );

  test('inspects safe OpenAPI parameter metadata offline', () async {
    await cli(['init'], 0);
    write('contract.yaml', r'''
openapi: '3.0.3'
info:
  title: Fixture
  version: '1.0.0'
paths:
  /items/{id}:
    parameters:
      - name: id
        in: path
        required: true
        schema: {type: string}
    get:
      operationId: showItem
      parameters:
        - $ref: 'https://example.invalid/remote-parameter'
      responses:
        '200': {description: OK}
''');
    await cli(['api', 'import', 'contract.yaml'], 0);
    final result = await cli(['api', 'operations', 'contract'], 4);
    final operation = (result['operations'] as List).single as Map;
    expect(operation['id'], 'showItem');
    final parameter = (operation['parameters'] as List).single as Map;
    expect(parameter, containsPair('name', 'id'));
    expect(parameter, containsPair('in', 'path'));
    expect(parameter, containsPair('required', true));
    expect(operation['parameter_diagnostics'], isNotEmpty);
    expect(jsonEncode(result), isNot(contains('example.invalid')));
  });

  test(
    'reports architecture observations without exposing dependencies',
    () async {
      write('pubspec.yaml', '''
name: fixture
dependencies:
  local_dependency:
    path: /private/example-path
''');
      write('lib/core/example.dart', 'class Example {}');
      final report = await cli(['architecture', 'discover'], 0);
      final observed = report['observed'] as Map;
      expect(observed['infrastructure_candidates'], ['lib/core']);
      expect(observed['pubspec']['dependency_names'], ['local_dependency']);
      expect(jsonEncode(report), isNot(contains('/private/example-path')));
      expect(File(p.join(directory.path, 'devkit.yaml')).existsSync(), isFalse);
      write('devkit.yaml', 'private_key: [not_echoed_marker');
      final partial = await cli(['architecture', 'discover'], 4);
      expect(partial['findings'], isNotEmpty);
      expect(jsonEncode(partial), isNot(contains('not_echoed_marker')));
    },
  );

  test('reports configured library dependencies and scoped cycles', () async {
    write('pubspec.yaml', 'name: fixture\n');
    write(
      'lib/core/catalog.dart',
      "import 'dart:async';\nFutureOr<int> itemCount() => 1;\n",
    );
    await cli(['init', '--core-root', 'lib/core'], 0);
    final graph = await cli(['graph', '--all'], 0);
    expect(graph['roots'], ['lib/core']);
    expect(graph['nodes'], isNotEmpty);
    expect(graph['outside_scope'], contains(containsPair('to', 'dart:async')));
    expect(await cli(['core', 'graph'], 0), graph);
    final cycles = await cli(['graph', '--cycles'], 0);
    expect(cycles['cycles'], isEmpty);
    expect(cycles, isNot(contains('nodes')));

    final preview = await cli([
      'core',
      'index',
      'graph_v2',
      '--include-graph',
      '--dry-run',
    ], 0);
    const snapshotPath = '.devkit/registry/core/graph_v2.json';
    final snapshotFile = File(
      p.joinAll([directory.path, ...snapshotPath.split('/')]),
    );
    expect(snapshotFile.existsSync(), isFalse);
    final applied = await cli([
      'core',
      'index',
      'graph_v2',
      '--include-graph',
    ], 0);
    expect(applied['sha256'], preview['sha256']);
    await cli(['core', 'index', 'contracts_v1'], 0);
    final legacy = await cli([
      'core',
      'graph',
      '--snapshot',
      'contracts_v1',
    ], 4);
    expect(legacy['status'], 'unavailable');
    expect((legacy['snapshot'] as Map)['schema_version'], 1);
    final diff = await cli(['core', 'diff', 'contracts_v1', 'graph_v2'], 0);
    expect((diff['symbols'] as Map)['changed'], isEmpty);
    expect(diff, isNot(contains('graph')));

    write('devkit.yaml', 'profile: [broken');
    final historical = await cli([
      'core',
      'graph',
      '--snapshot',
      'graph_v2',
    ], 0);
    expect(historical['snapshot'], {
      'id': 'graph_v2',
      'sha256': (applied['sha256'] as Map)[snapshotPath],
      'schema_version': 2,
      'git': {'status': 'unavailable'},
    });
    expect(historical['nodes'], graph['nodes']);
    expect(historical['outside_scope'], graph['outside_scope']);

    final legacyDiff = await cli([
      'core',
      'diff',
      'contracts_v1',
      'graph_v2',
      '--include-graph',
    ], 4);
    final legacyGraphDiff = legacyDiff.remove('graph') as Map;
    expect(legacyGraphDiff['status'], 'unavailable');
    expect(legacyDiff, diff);

    final capturedDiff = await cli([
      'core',
      'diff',
      'graph_v2',
      'graph_v2',
      '--include-graph',
    ], 0);
    final graphDiff = capturedDiff['graph'] as Map;
    expect(graphDiff['status'], 'available');
    expect(graphDiff['before_roots'], ['lib/core']);
    expect(graphDiff['nodes'], {'added': [], 'removed': [], 'changed': []});
    expect(graphDiff['outside_scope'], {'added': [], 'removed': []});
    expect(snapshotFile.existsSync(), isTrue);
  });

  test(
    'workflow runs independent work and reports skipped dependents',
    () async {
      write('devkit.yaml', '''
schema_version: 1
profile: minimal
rules:
  - id: DOC-001
    severity: error
    enforcement: manual
    description: Review the user-facing behavior.
''');
      write('review.yaml', '''
schema_version: 1
steps:
  - id: review
    action: rules.validate
  - id: dependent
    action: security.secrets
    depends_on: [review]
  - id: config
    action: config.validate
''');
      expect((await cli(['workflow', 'validate', 'review.yaml'], 0))['steps'], [
        'review',
        'dependent',
        'config',
      ]);
      final results = await cli(['workflow', 'run', 'review.yaml'], 4);
      final steps = (results['steps'] as List).cast<Map>();
      expect(steps.map((step) => step['status']), ['partial', 'skipped', 'ok']);
    },
  );

  test('deep validation reports parsing errors and remains partial without evidence', () async {
    await cli(['init'], 0);
    await cli(['validate', '--deep'], 4);
    write('lib/invalid.dart', 'void main( {\n');
    final result = await cli(['validate', '--deep'], 3);
    expect((result['dart_syntax'] as Map)['findings'], isNotEmpty);
  });
}
