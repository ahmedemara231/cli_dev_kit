import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const _source = 'incoming/verify';
const _destination = '.devkit/skills/verify';
const _config = 'schema_version: 1\nprofile: minimal\n';
const _manifest =
    '\uFEFF---\r\nname: verify\r\ndescription: Review a change.\r\n---\r\nmanifest_body_marker\r\n';

void main() {
  late Directory root;

  setUp(() => root = Directory.systemTemp.createTempSync('devkit-skill-add-'));
  tearDown(() => root.deleteSync(recursive: true));

  String path(String relative) =>
      p.joinAll([root.path, ...relative.split('/')]);

  File write(String relative, List<int> contents) => File(path(relative))
    ..createSync(recursive: true)
    ..writeAsBytesSync(contents);

  Future<Map<String, dynamic>> cli(List<String> command, int expected) async {
    final output = StringBuffer();
    final errors = StringBuffer();
    final code = await DevKitCli(stdout: output, stderr: errors).run([
      '--project',
      root.path,
      '--offline',
      '--no-ai',
      '--json',
      ...command,
    ]);
    final result = jsonDecode(output.toString()) as Map<String, dynamic>;
    expect(errors.toString(), isEmpty);
    expect(code, expected, reason: result.toString());
    expect(result['exit_code'], expected);
    expect(output.toString(), isNot(contains('_body_marker')));
    return result['data'] as Map<String, dynamic>;
  }

  test(
    'adds an exact skill bundle with a create-only byte-preserving plan',
    () async {
      write('devkit.yaml', utf8.encode(_config));
      final files = <String, List<int>>{
        'SKILL.md': utf8.encode(_manifest),
        'scripts/check.dart': utf8.encode(
          "void main() { throw StateError('script_body_marker'); }",
        ),
        'assets/nested/asset.bin': [0, 255, 254, 10, 13, 128],
      };
      for (final entry in files.entries) {
        write('$_source/${entry.key}', entry.value);
      }
      write(
        '$_source/drafts/not-installed.txt',
        utf8.encode('draft_body_marker'),
      );

      const expected = {
        'skill': 'verify',
        'manifest': '$_destination/SKILL.md',
        'discoverable': true,
        'files': [
          '$_destination/assets/nested/asset.bin',
          '$_destination/scripts/check.dart',
          '$_destination/SKILL.md',
        ],
      };
      expect(await cli(['skill', 'add', _source, '--dry-run'], 0), {
        ...expected,
        'dry_run': true,
      });
      expect(Directory(path('.devkit')).existsSync(), isFalse);

      const command = ['skill', 'add', '$_source/SKILL.md'];
      expect(await cli(command, 0), {...expected, 'dry_run': false});
      for (final entry in files.entries) {
        expect(
          File(path('$_destination/${entry.key}')).readAsBytesSync(),
          entry.value,
        );
        expect(
          File(path('$_source/${entry.key}')).readAsBytesSync(),
          entry.value,
        );
      }
      expect(Directory(path('$_destination/drafts')).existsSync(), isFalse);
      final catalog = await cli(['skill', 'list'], 0);
      expect(
        (catalog['skills'] as List).single,
        containsPair('path', '$_destination/SKILL.md'),
      );

      final installed = File(path('$_destination/assets/nested/asset.bin'));
      installed.writeAsBytesSync([7, 8, 9]);
      await cli(command, 2);
      expect(installed.readAsBytesSync(), [7, 8, 9]);
    },
  );

  test('reports a local install outside an explicit skill inventory', () async {
    const config = '${_config}skills: [team/selected]\n';
    final settings = write('devkit.yaml', utf8.encode(config));
    write(
      'team/selected/SKILL.md',
      utf8.encode('---\nname: selected\ndescription: Configured skill.\n---\n'),
    );
    write('$_source/SKILL.md', utf8.encode(_manifest));

    final result = await cli(['skill', 'add', _source], 0);
    expect(result['discoverable'], isFalse);
    expect(File(path('$_destination/SKILL.md')).existsSync(), isTrue);
    final catalog = await cli(['skill', 'list'], 0);
    expect(
      (catalog['skills'] as List).single,
      containsPair('name', 'selected'),
    );
    expect(settings.readAsStringSync(), config);
  });

  test(
    'honors an explicit selection of the installation destination',
    () async {
      const config = '${_config}skills: [$_destination/SKILL.md]\n';
      final settings = write('devkit.yaml', utf8.encode(config));
      write('$_source/SKILL.md', utf8.encode(_manifest));
      final installed = await cli(['skill', 'add', _source], 0);
      expect(installed['discoverable'], isTrue);
      final listed = (await cli(['skill', 'list'], 0))['skills'] as List;
      expect(listed.single, containsPair('path', '$_destination/SKILL.md'));
      expect(settings.readAsStringSync(), config);
    },
  );

  test('bounds source reads before creating destinations', () async {
    write('devkit.yaml', utf8.encode(_config));
    final skill = write('$_source/SKILL.md', utf8.encode(_manifest));
    final oversized = List.filled(1024 * 1024 + 1, 0);
    final resource = write('$_source/assets/oversized.bin', oversized);
    await cli(['skill', 'add', _source], 2);
    expect(Directory(path('.devkit')).existsSync(), isFalse);

    resource.deleteSync();
    skill.writeAsBytesSync([...utf8.encode(_manifest), ...oversized]);
    await cli(['skill', 'add', _source, '--dry-run'], 2);
    expect(Directory(path('.devkit')).existsSync(), isFalse);
  });

  test(
    'blocks protected destinations and duplicate discoverable names',
    () async {
      write('$_source/SKILL.md', utf8.encode(_manifest));
      final settings = write(
        'devkit.yaml',
        utf8.encode('${_config}protected_paths: [$_destination]\n'),
      );
      await cli(['skill', 'add', _source], 2);
      expect(Directory(path('.devkit')).existsSync(), isFalse);

      settings.writeAsStringSync(_config);
      final existing = write('skills/verify/SKILL.md', utf8.encode(_manifest));
      await cli(['skill', 'add', _source, '--dry-run'], 2);
      expect(Directory(path('.devkit')).existsSync(), isFalse);
      expect(existing.readAsBytesSync(), utf8.encode(_manifest));
    },
  );

  test(
    'refuses a partial source bundle before writing any destination file',
    () async {
      write('devkit.yaml', utf8.encode(_config));
      write('$_source/SKILL.md', utf8.encode(_manifest));
      final resource = write('$_source/scripts/check.dart', [1, 2]);
      final outside = write('private/check.dart', [3, 4]);
      Link(p.join(resource.parent.path, 'linked.dart'))
          .createSync(outside.path);

      await cli(['skill', 'add', _source], 2);
      expect(Directory(path('.devkit')).existsSync(), isFalse);
      expect(outside.readAsBytesSync(), [3, 4]);
    },
    skip: Platform.isWindows
        ? 'Symlink creation can require elevation.'
        : false,
  );
}
