import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;

  setUp(() => root = Directory.systemTemp.createTempSync('devkit-rule-'));
  tearDown(() => root.deleteSync(recursive: true));

  void write(String relative, String content) {
    final file = File(p.joinAll([root.path, ...relative.split('/')]));
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(content);
  }

  Map<String, String?> snapshot() => {
    for (final entry in root.listSync(recursive: true, followLinks: false))
      p.relative(entry.path, from: root.path): entry is File
          ? entry.readAsStringSync()
          : null,
  };

  Future<Map<String, dynamic>> run(List<String> command, int expected) async {
    final stdout = StringBuffer();
    final stderr = StringBuffer();
    final exitCode = await DevKitCli(stdout: stdout, stderr: stderr).run([
      '--project',
      root.path,
      '--json',
      '--offline',
      '--no-ai',
      ...command,
    ]);
    final result = jsonDecode(stdout.toString()) as Map<String, dynamic>;
    expect(stderr.toString(), isEmpty);
    expect(exitCode, expected, reason: result.toString());
    expect(result['exit_code'], expected);
    return result['data'] as Map<String, dynamic>;
  }

  test(
    'explains just the selected effective rule from the pinned profile',
    () async {
      await run(['init'], 0);
      write('profile.yaml', '''
schema_version: 1
id: review
version: 1.0.0
rules:
  - id: PATH-001
    severity: error
    enforcement: manual
    description: Inherited review.
  - id: OTHER-001
    severity: error
    enforcement: deterministic
    validator: required_paths
    config: {paths: [lib/unrelated.dart]}
''');
      await run(['profile', 'import', 'profile.yaml'], 0);
      write('devkit.yaml', '''
schema_version: 1
profile: review
profile_version: 1.0.0
rules:
  - id: PATH-001
    severity: error
    enforcement: deterministic
    validator: required_paths
    config: {paths: [lib/required.dart]}
''');

      final before = snapshot();
      final definition = (await run([
        'rule',
        'inspect',
        'PATH-001',
      ], 0))['rule'];
      expect(definition, containsPair('validator', 'required_paths'));
      final failed = await run(['rule', 'explain', 'PATH-001'], 3);
      expect(failed, {
        'rule': definition,
        'evaluation': 'failed',
        'findings': [
          {
            'id': 'PATH-001',
            'severity': 'error',
            'status': 'failed',
            'evidence':
                'No regular file or directory matches the required path.',
            'path': 'lib/required.dart',
          },
        ],
      });
      expect(snapshot(), before);

      write('lib/required.dart', 'class Required {}\n');
      final withEvidence = snapshot();
      final passed = await run(['rule', 'explain', 'PATH-001'], 0);
      expect(passed['rule'], definition);
      expect(passed['evaluation'], 'passed');
      expect(
        (passed['findings'] as List).single,
        allOf(containsPair('id', 'PATH-001'), containsPair('status', 'passed')),
      );
      await run(['rule', 'explain', 'OTHER-001'], 3);
      for (final command in [
        ['rule', 'explain', 'path-001'],
        ['rule', 'explain', 'PATH-001/extra'],
        ['rule', 'explain'],
        ['rule', 'explain', 'PATH-001', 'extra'],
      ]) {
        await run(command, 2);
      }
      expect(snapshot(), withEvidence);
    },
  );

  test('keeps pending and advisory evidence visible in the report', () async {
    write('devkit.yaml', '''
schema_version: 1
profile: minimal
rules:
  - id: REVIEW-001
    severity: error
    enforcement: manual
  - id: BASELINE-001
    severity: info
    enforcement: deterministic
    validator: protected_paths
    config: {paths: ['lib/core/**']}
  - id: ADVISORY-001
    severity: warning
    enforcement: deterministic
    validator: required_paths
    config: {paths: [lib/recommended.dart]}
''');
    final before = snapshot();
    for (final (id, evaluation, severity, exit) in [
      ('REVIEW-001', 'pending', 'error', 4),
      ('BASELINE-001', 'pending', 'info', 0),
      ('ADVISORY-001', 'failed', 'warning', 0),
    ]) {
      final explained = await run(['rule', 'explain', id], exit);
      expect(explained['evaluation'], evaluation);
      expect(
        (explained['findings'] as List).single,
        allOf(
          containsPair('id', id),
          containsPair('severity', severity),
          containsPair('status', evaluation),
          containsPair('evidence', isNotEmpty),
        ),
      );
    }
    expect(snapshot(), before);
  });
}
