import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory project;
  const package = 'file_inspection_fixture';

  File file(String path) => File(p.joinAll([project.path, ...path.split('/')]));

  File write(String path, String contents) {
    final target = file(path);
    target.parent.createSync(recursive: true);
    return target..writeAsStringSync(contents);
  }

  void configure(String roots) => write('devkit.yaml', '''
schema_version: 1
profile: minimal
infrastructure_roots: [$roots]
''');

  setUp(() {
    project = Directory.systemTemp.createTempSync('devkit-file-inspection-');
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

  Future<Map<String, dynamic>> run(
    List<String> arguments, {
    int exitCode = 0,
    List<String> hidden = const [],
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
    for (final value in hidden) {
      expect(output.toString(), isNot(contains(value)));
    }
    return document['data'] as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> inspect(
    String path, {
    String? snapshot,
    int exitCode = 0,
    List<String> hidden = const [],
  }) => run(
    [
      'inspect',
      'file',
      path,
      if (snapshot != null) ...['--snapshot', snapshot],
    ],
    exitCode: exitCode,
    hidden: hidden,
  );

  test(
    'inspects exact live and captured files, including parts and empty units',
    () async {
      const library = 'package:$package/core/owner.dart';
      const part = 'lib/core/member.dart';
      const empty = 'lib/core/empty.dart';
      const outside = 'lib/core_extra/outside.dart';
      const member = 'unsharedMember';
      const private = '_UnsharedPrivate';
      write('lib/core/owner.dart', "part 'member.dart';\nclass OwnerOnly {}\n");
      final partFile = write(part, '''
part of 'owner.dart';
class PartZ { void $member() {} }
class $private {}
class PartA {}
''');
      final emptyFile = write(empty, '// declaration-free library\n');
      write(outside, 'class Outside {}\n');
      final hidden = [member, private, 'OwnerOnly', project.path];

      final live = await inspect(part, hidden: hidden);
      expect(live['path'], part);
      expect(live['status'], 'resolved');
      expect(live['match'], 'resolved');
      expect(live['library_uris'], [library]);
      expect(live['coverage'], {
        'status': 'available',
        'scope': 'configured_infrastructure_roots',
        'roots': ['lib/core'],
        'finding_counts': isEmpty,
      });
      expect(live['declarations'], [
        for (final (name, line) in [('PartA', 4), ('PartZ', 2)])
          {
            'id': '$library#$name',
            'name': name,
            'kind': 'class',
            'library_uri': library,
            'source': part,
            'line': line,
          },
      ]);

      final liveEmpty = await inspect(empty);
      expect(liveEmpty['match'], 'resolved');
      expect(liveEmpty['library_uris'], ['package:$package/core/empty.dart']);
      expect(liveEmpty['declarations'], isEmpty);
      final missing = await inspect(outside, exitCode: 5);
      expect(missing['status'], 'missing');
      expect(missing['match'], 'missing');
      expect(missing['path'], outside);
      expect(missing['library_uris'], isEmpty);
      expect(missing['declarations'], isEmpty);

      await run(['index', '--rebuild', '--snapshot', 'recorded']);
      final snapshot = file('.devkit/registry/core/recorded.json');
      final original = snapshot.readAsBytesSync();
      expect(utf8.decode(original), contains(member));
      partFile.deleteSync();
      emptyFile.deleteSync();
      const broken = 'profile: [unshared_current_config';
      final config = write('devkit.yaml', broken);

      final captured = await inspect(
        part,
        snapshot: 'recorded',
        hidden: hidden,
      );
      for (final field in [
        'path',
        'status',
        'match',
        'library_uris',
        'declarations',
      ]) {
        expect(captured[field], live[field], reason: field);
      }
      expect(captured['coverage'], {
        ...(live['coverage'] as Map),
        'scope': 'captured_infrastructure_roots',
      });
      expect(captured['snapshot'], containsPair('id', 'recorded'));
      expect(captured['snapshot'], containsPair('schema_version', 2));
      expect(
        captured['snapshot'],
        containsPair('sha256', sha256.convert(original).toString()),
      );

      final capturedEmpty = await inspect(empty, snapshot: 'recorded');
      expect(capturedEmpty['match'], 'resolved');
      expect(capturedEmpty['library_uris'], liveEmpty['library_uris']);
      expect(capturedEmpty['declarations'], isEmpty);
      expect(snapshot.readAsBytesSync(), original);
      expect(config.readAsStringSync(), broken);
      expect(partFile.existsSync(), isFalse);
      expect(emptyFile.existsSync(), isFalse);
    },
  );

  test(
    'retains known file evidence across partial and legacy coverage',
    () async {
      const known = 'lib/core/known.dart';
      write(known, 'class Known {}\n');
      configure('lib/core, lib/missing');
      final live = await inspect(known, exitCode: 4);
      expect(live['status'], 'partial');
      expect(live['match'], 'resolved');
      expect(live['library_uris'], ['package:$package/core/known.dart']);
      expect(live['declarations'], hasLength(1));
      expect(
        live['coverage'],
        containsPair('finding_counts', {'missing_root': 1}),
      );

      await run(['core', 'index', 'partial', '--include-graph'], exitCode: 4);
      configure('lib/core');
      await run(['core', 'index', 'legacy']);

      final captured = await inspect(known, snapshot: 'partial', exitCode: 4);
      expect(captured['status'], 'partial');
      expect(captured['match'], 'resolved');
      expect(captured['declarations'], live['declarations']);
      final missing = await inspect(
        'lib/core/absent.dart',
        snapshot: 'partial',
        exitCode: 4,
      );
      expect(missing['status'], 'partial');
      expect(missing['match'], 'missing');
      expect(missing['library_uris'], isEmpty);
      expect(missing['declarations'], isEmpty);

      final legacy = await inspect(known, snapshot: 'legacy', exitCode: 4);
      expect(legacy['status'], 'unavailable');
      expect(legacy['match'], 'not_evaluated');
      expect(legacy['snapshot'], containsPair('schema_version', 1));
      expect(legacy['library_uris'], isEmpty);
      expect(legacy['declarations'], isEmpty);

      const marker = 'unshared_unsafe_path';
      for (final id in [null, 'partial']) {
        await inspect(
          '../$marker.dart',
          snapshot: id,
          exitCode: 2,
          hidden: [marker],
        );
      }
    },
  );
}
