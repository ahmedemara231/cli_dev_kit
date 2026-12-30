import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  const make = ['make', 'model', 'book', '--journal'];
  const source = 'class {{class_name}}Custom{}';
  const forbidden = "import 'private_source.dart';";
  late Directory root;
  File file(String name) => File(p.join(root.path, name));
  Map<String, String?> snapshot() => {
    for (final entry in root.listSync(recursive: true, followLinks: false))
      p.relative(entry.path, from: root.path): entry is File
          ? base64Encode(entry.readAsBytesSync())
          : null,
  };

  void configure(String checks, {String content = source, String? pre}) {
    file('devkit.yaml').writeAsStringSync('''
schema_version: 1
profile: minimal
rules:
  - id: NAME
    severity: warning
    enforcement: deterministic
    validator: file_name_pattern
    config: {pattern: book.dart}
  - id: IMPORT
    severity: error
    enforcement: deterministic
    description: private rule description
    validator: forbidden_imports
    config: {uris: [private_source.dart]}
  - id: OUTPUT
    severity: error
    enforcement: deterministic
    validator: required_paths
    config: {paths: [lib/book.dart]}
  - id: LIVE
    severity: error
    enforcement: deterministic
    validator: required_paths
    config: {paths: [lib/private_gate.dart]}
  - {id: REVIEW, severity: error, enforcement: manual}
  - {id: BROKEN, severity: error, enforcement: deterministic, validator: private_validator, config: {}}
generators:
  model:
    output: lib
    naming: '{{name}}.dart'
    content: ${jsonEncode(content)}
    ${pre == null ? '' : 'pre_checks: [$pre]'}
    post_checks: [$checks]
''');
  }

  setUp(() => root = Directory.systemTemp.createTempSync('devkit-post-'));
  tearDown(() => root.deleteSync(recursive: true));

  Future<Map<String, dynamic>> run(
    List<String> args, [
    int expected = 0,
  ]) async {
    final output = StringBuffer();
    final errors = StringBuffer();
    final code = await DevKitCli(
      stdout: output,
      stderr: errors,
    ).run(['--project', root.path, '--json', '--offline', '--no-ai', ...args]);
    expect(errors.toString(), isEmpty);
    expect(code, expected, reason: '$args\n$output');
    final text = output.toString();
    for (final marker in [
      'private_',
      'private rule description',
      'BookCustom',
      '{{class_name}}',
      '"findings"',
      'File name does not match',
      'Forbidden Dart import',
      'No regular file or directory matches',
      'Requires manual evidence',
    ]) {
      expect(text, isNot(contains(marker)), reason: args.toString());
    }
    final report = jsonDecode(text) as Map<String, dynamic>;
    expect(report['exit_code'], expected);
    return report;
  }

  Future<void> expectRefusal(
    String id,
    String outcome, {
    String name = 'book',
  }) async {
    final before = snapshot();
    for (final dryRun in [true, false]) {
      final result = await run([
        'make',
        'model',
        name,
        '--journal',
        if (dryRun) '--dry-run',
      ], 2);
      expect(result['message'], contains('post-check "$id"'));
      expect(result['message'], contains('($outcome)'));
      expect(snapshot(), before);
    }
  }

  for (final (id, reference, result, validationExit) in [
    ('output', 'missing', 'missing', 4),
    ('BROKEN', 'invalid_record', 'invalid_record', 3),
    ('REVIEW', 'resolved', 'pending', 0),
    ('IMPORT', 'resolved', 'failed', 0),
  ]) {
    test('resolves $id without evaluation until make ($result)', () async {
      configure(id, content: '$forbidden $source');
      final before = snapshot();
      final available = reference == 'resolved';
      for (final group in ['generator', 'make']) {
        final list = await run([group, 'list']);
        expect(
          list['data']['types'],
          available ? contains('model') : isNot(contains('model')),
        );
      }
      for (final (action, exit) in [
        ('inspect', available ? 0 : 4),
        ('validate', validationExit),
      ]) {
        final report = await run(['generator', action, 'model'], exit);
        expect(report['data']['post_checks'], {id: reference});
        expect(report['data'], isNot(contains('post_check_results')));
      }
      expect(snapshot(), before);
      await expectRefusal(id, result);
    });
  }

  test('rejects a staged name mismatch even at warning severity', () async {
    configure('IMPORT, NAME');
    await expectRefusal('NAME', 'failed', name: 'story');
  });

  test('checks only the formatted output after live pre-checks', () async {
    file(p.join('lib', 'private_gate.dart'))
      ..createSync(recursive: true)
      ..writeAsStringSync(forbidden);
    configure('LIVE', pre: 'LIVE');
    await expectRefusal('LIVE', 'failed');

    configure('NAME, IMPORT, OUTPUT', pre: 'LIVE');
    final metadata = await run(['generator', 'validate', 'model']);
    expect(metadata['data']['pre_check_results'], {'LIVE': 'passed'});
    expect(metadata['data']['post_checks'], {
      'NAME': 'resolved',
      'IMPORT': 'resolved',
      'OUTPUT': 'resolved',
    });
    expect(metadata['data'], isNot(contains('post_check_results')));
    final before = snapshot();
    final preview = await run([...make, '--dry-run']);
    expect(snapshot(), before);
    final applied = await run(make);
    final output = file(p.join('lib', 'book.dart'));
    expect(output.readAsStringSync().trim(), 'class BookCustom {}');
    expect(applied['data']['sha256'], {
      'lib/book.dart': sha256.convert(output.readAsBytesSync()).toString(),
    });
    expect(applied['data']['sha256'], preview['data']['sha256']);
    expect(applied['data']['transaction_id'], isNotEmpty);
  });
}
