import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/infrastructure.dart';
import 'package:flutter_devkit/src/project.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;
  late InfrastructureService infrastructure;

  String location(String relative) =>
      p.joinAll([root.path, ...relative.split('/')]);

  void write(String relative, String content) {
    final file = File(location(relative));
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(content);
  }

  setUp(() {
    root = Directory.systemTemp.createTempSync('devkit-scoped-analyzer-');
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
    infrastructure = InfrastructureService(Project.find(path: root.path), {
      'infrastructure_roots': ['lib/core', 'lib/unrequested_root'],
      'infrastructure_roles': {
        'target': {'symbol': 'Target'},
      },
    });
    addTearDown(() => root.deleteSync(recursive: true));
  });

  test('returns only selected unit and declaration evidence', () async {
    write('lib/core/target.dart', '''
import 'helper.dart' if (dart.library.io) 'helper_io.dart';
part 'target_part.dart';
class Target { Helper? helper; }
''');
    write('lib/core/target_part.dart', '''
part of 'target.dart';
class TargetPart {}
''');
    write('lib/core/helper.dart', 'class Helper {}\n');
    write('lib/core/helper_io.dart', 'class Helper {}\n');
    write('lib/core/cold.dart', 'void incomplete(\n');
    write('lib/barrel.dart', 'void brokenBarrel(\n');

    final result = await infrastructure.discoverFiles({
      'lib/core/target_part.dart',
      'lib/core/target.dart',
    });
    const library = 'package:demo/core/target.dart';
    expect(result['roots'], ['lib/core', 'lib/unrequested_root']);
    expect(result['findings'], isEmpty);
    expect(result['roles'], isEmpty);
    final units = (result['library_units'] as List).cast<Map>();
    expect(units.map((row) => (row['source'], row['library_uri'])), [
      ('lib/core/target.dart', library),
      ('lib/core/target_part.dart', library),
    ]);
    final symbols = (result['symbols'] as List).cast<Map>();
    expect(symbols.map((row) => row['id']), [
      '$library#Target',
      '$library#TargetPart',
    ]);
    final directives = (result['conditional_directives'] as List).cast<Map>();
    expect(directives.single, containsPair('source', 'lib/core/target.dart'));

    final full = await infrastructure.discover();
    final fullFindings = (full['findings'] as List).cast<Map>();
    expect(
      fullFindings.map((row) => row['source']),
      containsAll([
        'lib/core/cold.dart',
        'lib/barrel.dart',
        'lib/unrequested_root',
      ]),
    );
    expect(full['roles'], hasLength(1));
  });

  test(
    'reports unsafe and absent paths without disclosing rejected input',
    () async {
      Directory(location('lib/core/directory.dart'))
          .createSync(recursive: true);
      write('lib/private_unselected.dart', 'class PrivateUnselected {}\n');
      if (!Platform.isWindows) {
        Link(location('lib/core/linked.dart'))
            .createSync('../private_unselected.dart');
      }
      final result = await infrastructure.discoverFiles({
        '../sensitive_escape.dart',
        'lib/core/directory.dart',
        if (!Platform.isWindows) 'lib/core/linked.dart',
        'lib/core/missing.dart',
        'lib/private_unselected.dart',
      });
      expect(result['library_units'], isEmpty);
      expect(result['symbols'], isEmpty);
      expect(result['findings'], [
        {'status': 'invalid_source'},
        {'source': 'lib/core/directory.dart', 'status': 'unsafe_source'},
        if (!Platform.isWindows)
          {'source': 'lib/core/linked.dart', 'status': 'unsafe_source'},
        {'source': 'lib/core/missing.dart', 'status': 'missing_source'},
        {'status': 'out_of_scope_source'},
      ]);
      final serialized = jsonEncode(result);
      expect(serialized, isNot(contains('sensitive_escape')));
      expect(serialized, isNot(contains('private_unselected')));
      expect(serialized, isNot(contains(root.path)));
    },
  );

  test('allows an empty selection with configured roots', () async {
    final result = await infrastructure.discoverFiles({});
    expect(result['roots'], ['lib/core', 'lib/unrequested_root']);
    expect(result['findings'], isEmpty);
    expect(result['library_units'], isEmpty);
    expect(result['roles'], isEmpty);
  });
}
