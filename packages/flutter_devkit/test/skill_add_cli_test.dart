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

  test('installs and inspects coexisting exact skill versions', () async {
    const stable = '1.2.3';
    const prerelease = '1.3.0-RC.1';
    const stablePath = '.devkit/skill-versions/$stable/verify';
    const prereleasePath = '.devkit/skill-versions/1.3.0-rc.1/verify';
    final config = write('devkit.yaml', utf8.encode(_config));
    final source = write('$_source/SKILL.md', _versionedManifest(stable));
    final asset = write('$_source/assets/input.bin', [0, 128, 255]);
    const add = ['skill', 'add', _source, '--versioned'];

    final preview = await cli([...add, '--dry-run'], 0);
    expect(preview, {
      'skill': 'verify',
      'version': stable,
      'manifest': '$stablePath/SKILL.md',
      'discoverable': false,
      'dry_run': true,
      'files': ['$stablePath/assets/input.bin', '$stablePath/SKILL.md'],
    });
    expect(Directory(path('.devkit')).existsSync(), isFalse);
    expect(await cli(add, 0), {...preview, 'dry_run': false});

    source.writeAsBytesSync(_versionedManifest(prerelease));
    asset.writeAsBytesSync([255, 128, 0]);
    final latest = await cli(add, 0);
    expect(latest['version'], prerelease);
    expect(latest['manifest'], '$prereleasePath/SKILL.md');
    expect(latest['discoverable'], isFalse);
    expect((await cli(['skill', 'list'], 0))['skills'], isEmpty);
    await cli(['skill', 'inspect', 'verify'], 2);

    final installed = File(path('$prereleasePath/SKILL.md'));
    expect(installed.readAsBytesSync(), _versionedManifest(prerelease));
    expect(
      File(path('$stablePath/SKILL.md')).readAsBytesSync(),
      _versionedManifest(stable),
    );
    expect(File(path('$stablePath/assets/input.bin')).readAsBytesSync(), [
      0,
      128,
      255,
    ]);
    expect(File(path('$prereleasePath/assets/input.bin')).readAsBytesSync(), [
      255,
      128,
      0,
    ]);
    await cli(add, 2);
    expect(installed.readAsBytesSync(), _versionedManifest(prerelease));

    const inspect = ['skill', 'inspect', 'verify'];
    final pinned = (await cli([...inspect, stable], 0))['skill'] as Map;
    expect(pinned['version'], stable);
    expect(pinned['path'], '$stablePath/SKILL.md');
    expect(pinned, isNot(contains('resources')));
    final withResources =
        (await cli([...inspect, prerelease, '--resources'], 0))['skill'] as Map;
    expect(withResources['version'], prerelease);
    expect(withResources['path'], '$prereleasePath/SKILL.md');
    expect((withResources['resources'] as Map)['files'], [
      {'kind': 'asset', 'path': 'assets/input.bin'},
    ]);
    await cli([...inspect, '1.3.0'], 2);
    await cli([...inspect, '1.3.0-rc.1'], 2);

    config.writeAsStringSync('${_config}skills: [$prereleasePath/SKILL.md]\n');
    final listed = (await cli(['skill', 'list'], 0))['skills'] as List;
    expect(listed.single, containsPair('path', '$prereleasePath/SKILL.md'));

    installed.writeAsBytesSync(_versionedManifest(stable));
    await cli([...inspect, prerelease], 2);
  });

  test('requires valid version metadata before a versioned install', () async {
    write('devkit.yaml', utf8.encode(_config));
    final source = write('$_source/SKILL.md', utf8.encode(_manifest));
    const add = ['skill', 'add', _source, '--versioned'];
    await cli(add, 2);
    source.writeAsBytesSync(_versionedManifest('not-semver'));
    await cli([...add, '--dry-run'], 2);
    expect(Directory(path('.devkit')).existsSync(), isFalse);
  });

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

List<int> _versionedManifest(String version) => utf8.encode(
  _manifest.replaceFirst(
    '---\r\nmanifest_body_marker',
    "metadata: {version: '$version'}\r\n---\r\nmanifest_body_marker",
  ),
);
