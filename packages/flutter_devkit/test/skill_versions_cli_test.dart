import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const _config = 'schema_version: 1\nprofile: minimal\n';
const _catalog = '.devkit/skill-versions';

void main() {
  late Directory root;

  setUp(
    () => root = Directory.systemTemp.createTempSync('devkit-skill-versions-'),
  );
  tearDown(() => root.deleteSync(recursive: true));

  File write(String relative, String content) =>
      File(p.joinAll([root.path, ...relative.split('/')]))
        ..createSync(recursive: true)
        ..writeAsStringSync(content);

  String record(String name, String version, {String? storedVersion}) {
    final path = '$_catalog/${version.toLowerCase()}/$name/SKILL.md';
    write(path, '''
---
name: $name
description: Verify the local example.
metadata: {version: '${storedVersion ?? version}'}
---
manifest_body_marker
''');
    return path;
  }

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
    expect(output.toString(), isNot(contains('manifest_body_marker')));
    return result['data'] as Map<String, dynamic>;
  }

  Map<String, String> files() => {
    for (final file in root.listSync(recursive: true).whereType<File>())
      p.relative(file.path, from: root.path): file.readAsStringSync(),
  };

  test(
    'lists managed versions independently of the active skill inventory',
    () async {
      final config = write('devkit.yaml', _config);
      const active = 'skills/active/SKILL.md';
      write(active, '---\nname: active\ndescription: Active default.\n---\n');
      final zulu = record('zulu', '2.0.0-RC.1');
      final first = record('alpha', '1.2.0');
      final second = record('alpha', '1.10.0');
      const versions = ['skill', 'list', '--versions'];
      expect((await cli(['skill', 'list'], 0))['skills'], [
        containsPair('path', active),
      ]);
      expect(await cli(versions, 0), {
        'status': 'complete',
        'skills': [
          {
            'name': 'alpha',
            'version': '1.10.0',
            'path': second,
            'selected': false,
          },
          {
            'name': 'alpha',
            'version': '1.2.0',
            'path': first,
            'selected': false,
          },
          {
            'name': 'zulu',
            'version': '2.0.0-RC.1',
            'path': zulu,
            'selected': false,
          },
        ],
        'skipped': {},
      });

      config.writeAsStringSync('${_config}skills: [$first]\n');
      final before = files();
      final selected = (await cli(versions, 0))['skills'] as List;
      expect(selected.map((skill) => skill['selected']), [false, true, false]);
      expect((await cli(['skill', 'list'], 0))['skills'], [
        containsPair('path', first),
      ]);

      final checked = await cli(['skill', 'validate', 'zulu', '2.0.0-RC.1'], 0);
      expect(checked['valid'], isTrue);
      final exact = (checked['skills'] as List).single as Map;
      expect(exact['path'], zulu);
      expect(exact['version'], '2.0.0-RC.1');
      await cli(['skill', 'validate', 'zulu', '2.0.0-rc.1'], 2);
      expect(files(), before);
    },
  );

  test(
    'keeps valid catalog entries when another record is malformed',
    () async {
      write('devkit.yaml', _config);
      final valid = record('alpha', '1.2.0');
      record('alpha', '2.0.0', storedVersion: 'invalid_version_marker');
      final before = files();

      final report = await cli(['skill', 'list', '--versions'], 4);
      expect(report, {
        'status': 'partial',
        'skills': [
          {
            'name': 'alpha',
            'version': '1.2.0',
            'path': valid,
            'selected': false,
          },
        ],
        'skipped': {'invalid_record': 1},
      });
      expect(jsonEncode(report), isNot(contains('invalid_version_marker')));
      await cli(['skill', 'validate', 'alpha', '2.0.0'], 2);
      await cli(['skill', 'validate', 'alpha', 'latest'], 2);
      expect(files(), before);
    },
  );
}
