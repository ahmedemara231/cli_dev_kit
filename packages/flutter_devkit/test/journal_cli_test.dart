import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;
  setUp(
    () => root = Directory.systemTemp.createTempSync('devkit-journal-cli-'),
  );
  tearDown(() => root.deleteSync(recursive: true));

  Future<Map<String, dynamic>> run(
    List<String> args, {
    int exitCode = 0,
  }) async {
    final output = StringBuffer();
    final errors = StringBuffer();
    final code = await DevKitCli(
      stdout: output,
      stderr: errors,
    ).run(['--project', root.path, '--json', '--no-ai', '--offline', ...args]);
    final envelope = jsonDecode(output.toString()) as Map<String, dynamic>;
    expect(code, exitCode, reason: envelope.toString());
    expect(envelope['exit_code'], exitCode);
    expect(errors.toString(), isEmpty);
    return envelope['data'] as Map<String, dynamic>;
  }

  test('journaled generation records only final written files', () async {
    await run(['init']);
    final preview = await run([
      'make',
      'model',
      'item',
      '--journal',
      '--dry-run',
    ]);
    final path = (preview['files'] as List).single as String;
    final file = File(p.joinAll([root.path, ...path.split('/')]));
    expect(file.existsSync(), isFalse);
    expect(preview['transaction_id'], isNull);
    expect((await run(['transaction', 'list']))['transactions'], isEmpty);

    final write = await run(['make', 'model', 'item', '--journal']);
    final id = write['transaction_id'] as String;
    expect(file.existsSync(), isTrue);
    expect(write['sha256'], preview['sha256']);
    final journal = await run(['transaction', 'inspect', id]);
    expect(journal['status'], 'complete');
    final record = (journal['paths'] as List).single as Map;
    expect(record['path'], path);
    expect(record['recorded_created'], isTrue);
    expect(record['status'], 'matches');
    final recovery = await run(['transaction', 'plan-recovery', id]);
    expect(recovery['review_candidates'], 0);
    final recoveryPath = (recovery['paths'] as List).single as Map;
    expect(recoveryPath['disposition'], 'preserve_completed');

    file.writeAsStringSync('Owned by the developer now.');
    final changed = await run(['transaction', 'inspect', id]);
    expect((changed['paths'] as List).single['status'], 'changed');
    expect(file.readAsStringSync(), 'Owned by the developer now.');
    expect((await run(['transaction', 'list']))['transactions'], hasLength(1));
  });

  test(
    'configured protection takes precedence over journal creation',
    () async {
      await run(['init', '--protect', '.devkit/transactions']);
      await run(['make', 'model', 'item', '--journal'], exitCode: 2);
      expect(Directory(p.join(root.path, 'lib')).existsSync(), isFalse);
      expect((await run(['transaction', 'list']))['transactions'], isEmpty);
      final normal = await run(['make', 'model', 'item']);
      expect(normal['transaction_id'], isNull);
      expect(normal['files'], hasLength(1));
    },
  );
}
