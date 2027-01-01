import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory scratch;
  late Directory root;

  setUp(() {
    scratch = Directory.systemTemp.createTempSync('devkit-config-candidate-');
    root = Directory(p.join(scratch.path, 'project'))..createSync();
  });
  tearDown(() => scratch.deleteSync(recursive: true));

  File write(String relative, String contents) {
    final file = File(p.joinAll([root.path, ...relative.split('/')]));
    file.parent.createSync(recursive: true);
    return file..writeAsStringSync(contents);
  }

  Map<String, Object?> snapshot() => {
    for (final entry in root.listSync(recursive: true, followLinks: false))
      p.relative(entry.path, from: root.path): switch (entry) {
        File() => base64Encode(entry.readAsBytesSync()),
        Link() => entry.targetSync(),
        _ => null,
      },
  };

  Future<Map<String, dynamic>> run(List<String> command, int code) async {
    final output = StringBuffer();
    final errors = StringBuffer();
    final exit = await DevKitCli(stdout: output, stderr: errors).run([
      '--project',
      root.path,
      '--json',
      '--offline',
      '--no-ai',
      ...command,
    ]);
    expect(errors.toString(), isEmpty);
    expect(exit, code, reason: output.toString());
    final report = jsonDecode(output.toString()) as Map<String, dynamic>;
    expect(report['exit_code'], code);
    return report;
  }

  const validate = ['config', 'validate'];
  const candidatePath = 'draft configs/next config.yaml';
  const minimal = 'schema_version: 1\nprofile: minimal\n';
  const result = {'valid': true, 'schema_version': 1, 'source': 'candidate'};

  test(
    'validates exact installed references independently of active config',
    () async {
      final active = write('devkit.yaml', minimal);
      write('profile.yaml', '''
schema_version: 1
id: fixture-profile
version: 1.2.3
''');
      write('rule.yaml', '''
schema_version: 1
version: 2.4.0
rule:
  id: FIXTURE_RULE
  severity: info
  enforcement: manual
''');
      await run(['profile', 'import', 'profile.yaml'], 0);
      await run(['rule', 'add', 'rule.yaml'], 0);
      expect((await run(validate, 0))['data'], {
        'valid': true,
        'schema_version': 1,
      });

      const contents = '''
schema_version: 1
profile: fixture-profile
profile_version: 1.2.3
rule_versions:
  FIXTURE_RULE: 2.4.0
''';
      final candidate = write(candidatePath, contents);
      active.writeAsStringSync('malformed_active: [\n');
      final before = snapshot();
      expect((await run(validate, 2))['status'], 'invalid_yaml');
      for (final option in [
        ['--file', candidatePath],
        ['--file=$candidatePath'],
      ]) {
        expect((await run([...validate, ...option], 0))['data'], result);
      }
      expect(snapshot(), before);

      active.deleteSync();
      final withoutActive = snapshot();
      expect(
        (await run([...validate, '--file', candidatePath], 0))['data'],
        result,
      );
      expect(snapshot(), withoutActive);

      for (final unavailable in [
        contents.replaceFirst('1.2.3', '1.2.4'),
        contents.replaceFirst('2.4.0', '2.4.1'),
      ]) {
        candidate.writeAsStringSync(unavailable);
        final before = snapshot();
        final report = await run([...validate, '--file', candidatePath], 2);
        expect(report['status'], 'invalid_input');
        expect(snapshot(), before);
      }
    },
  );

  test(
    'refuses malformed YAML and incompatible schema without source excerpts',
    () async {
      const marker = 'synthetic_private_yaml_payload';
      write('malformed.yaml', 'name: [$marker\n');
      write('incompatible.yaml', 'schema_version: 2\nprofile: minimal\n');
      final before = snapshot();
      final malformed = await run([...validate, '--file', 'malformed.yaml'], 2);
      expect(malformed['status'], 'invalid_yaml');
      expect(jsonEncode(malformed), isNot(contains(marker)));
      final incompatible = await run([
        ...validate,
        '--file',
        'incompatible.yaml',
      ], 2);
      expect(incompatible['status'], 'invalid_input');
      expect(incompatible['message'], contains('schema_version'));
      expect(snapshot(), before);
    },
  );

  test(
    'refuses traversal, absolute paths and links with redacted paths',
    () async {
      const outsideName = 'private-outside-candidate.yaml';
      const linkedName = 'private-linked-candidate.yaml';
      final outside = File(p.join(scratch.path, outsideName))
        ..writeAsStringSync(minimal);
      if (!Platform.isWindows) {
        Link(p.join(root.path, linkedName)).createSync(outside.path);
      }
      final before = snapshot();
      for (final path in [
        '../$outsideName',
        outside.path,
        if (!Platform.isWindows) linkedName,
      ]) {
        final report = await run([...validate, '--file', path], 2);
        expect(report['status'], 'invalid_input');
        expect(
          jsonEncode(report),
          isNot(
            anyOf(
              contains(outsideName),
              contains(linkedName),
              contains(scratch.path),
            ),
          ),
        );
      }
      expect(snapshot(), before);
      expect(outside.readAsStringSync(), minimal);
    },
  );
}
