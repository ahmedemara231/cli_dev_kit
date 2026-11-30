import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/cli.dart';
import 'package:flutter_devkit/src/project.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;

  setUp(() => root = Directory.systemTemp.createTempSync('devkit-init-cli-'));
  tearDown(() => root.deleteSync(recursive: true));

  void directory(String path) {
    Directory(p.joinAll([root.path, ...path.split('/')]))
        .createSync(recursive: true);
  }

  Future<({int code, String output, String errors, bool readInput})> run(
    List<String> args, {
    String input = '',
    bool terminal = true,
  }) async {
    final output = StringBuffer();
    final errors = StringBuffer();
    var readInput = false;
    final stream = Stream<List<int>>.multi((controller) {
      readInput = true;
      controller.add(utf8.encode(input));
      controller.close();
    });
    final code = await DevKitCli(
      stdout: output,
      stderr: errors,
      input: stream,
      terminalInput: terminal,
    ).run(['--project', root.path, ...args]);
    return (
      code: code,
      output: output.toString(),
      errors: errors.toString(),
      readInput: readInput,
    );
  }

  test(
    'suggests candidates and protects only explicitly selected roots',
    () async {
      directory('lib/core');
      directory('lib/src/shared');
      directory('modules/reusable widgets');
      final result = await run([
        'init',
        '--protect',
        'lib/other',
      ], input: 'lib/src/shared, modules/reusable widgets\r\n');
      expect(result.code, 0, reason: result.errors);
      expect(result.readInput, isTrue);
      expect(result.errors, contains('lib/core'));
      expect(result.errors, contains('lib/src/shared'));
      final config = Project.find(path: root.path).config();
      expect(config['infrastructure_roots'], [
        'lib/src/shared',
        'modules/reusable widgets',
      ]);
      expect(config['protected_paths'], [
        'lib/src/shared',
        'modules/reusable widgets',
        'lib/other',
      ]);
    },
  );

  test('skips confirmation for JSON and dry runs', () async {
    directory('lib/core');
    final preview = await run(['init', '--dry-run']);
    expect(preview.code, 0, reason: preview.errors);
    expect(preview.readInput, isFalse);
    expect(File(p.join(root.path, 'devkit.yaml')).existsSync(), isFalse);

    final machine = await run(['init', '--json']);
    expect(machine.code, 0, reason: machine.errors);
    expect(machine.readInput, isFalse);
    expect(machine.errors, isEmpty);
    final decoded = jsonDecode(machine.output) as Map;
    expect(decoded['data']['config']['infrastructure_roots'], isEmpty);
  });

  test('explicit roots bypass prompting in noninteractive mode', () async {
    directory('lib/core');
    directory('lib/shared');
    final result = await run([
      'init',
      '--non-interactive',
      '--core-root',
      'lib/shared',
    ], input: 'lib/core\n');
    expect(result.code, 0, reason: result.errors);
    expect(result.readInput, isFalse);
    expect(Project.find(path: root.path).config()['protected_paths'], [
      'lib/shared',
    ]);
  });

  test(
    'unattended input does not silently opt in to suggested roots',
    () async {
      directory('lib/core');
      final result = await run(['init'], terminal: false, input: 'lib/core\n');
      expect(result.code, 0, reason: result.errors);
      expect(result.readInput, isFalse);
      expect(
        Project.find(path: root.path).config()['infrastructure_roots'],
        isEmpty,
      );
    },
  );

  test('noninteractive flag keeps the terminal prompts off', () async {
    directory('lib/core');
    final result = await run([
      'init',
      '--non-interactive',
    ], input: 'lib/core\n');
    expect(result.code, 0, reason: result.errors);
    expect(result.readInput, isFalse);
    expect(result.errors, isEmpty);
  });

  test('blank and invalid selections never auto-apply suggestions', () async {
    directory('lib/core');
    final invalid = await run(['init'], input: '../outside\n');
    expect(invalid.code, 2);
    expect(File(p.join(root.path, 'devkit.yaml')).existsSync(), isFalse);
    final skipped = await run(['init'], input: '\n');
    expect(skipped.code, 0, reason: skipped.errors);
    expect(
      Project.find(path: root.path).config()['infrastructure_roots'],
      isEmpty,
    );
  });
}
