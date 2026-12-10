import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/build_info.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory project;

  setUp(() => project = Directory.systemTemp.createTempSync('devkit-output-'));
  tearDown(() => project.deleteSync(recursive: true));

  Future<({int code, String output, String errors})> run(
    List<String> arguments, {
    String? input,
    bool terminalInput = false,
    bool terminalError = false,
    bool terminalErrorAnsi = false,
  }) async {
    final output = StringBuffer();
    final errors = StringBuffer();
    final code = await DevKitCli(
      stdout: output,
      stderr: errors,
      input: input == null ? null : Stream.value(utf8.encode(input)),
      terminalInput: terminalInput,
      terminalError: terminalError,
      terminalErrorAnsi: terminalErrorAnsi,
    ).run(['--project', project.path, ...arguments]);
    return (code: code, output: output.toString(), errors: errors.toString());
  }

  Map<String, dynamic> singleObject(String output) {
    final lines = const LineSplitter().convert(output);
    expect(lines, hasLength(1));
    return jsonDecode(lines.single) as Map<String, dynamic>;
  }

  test(
    'quiet suppresses human results while preserving explicit output',
    () async {
      final success = await run(['status', '--quiet']);
      expect(success, (code: 0, output: '', errors: ''));
      expect(await run(['--quiet']), (code: 0, output: '', errors: ''));

      final help = await run(['--quiet', '--help']);
      expect(help.code, 0);
      expect(help.output, contains('Usage: devkit'));
      final versionReport = await run(['--quiet', '--version']);
      expect(versionReport.code, 0);
      expect(versionReport.output.trim(), version);

      final failure = await run(['config', 'validate', '--quiet']);
      expect(failure.code, 2);
      expect(failure.output, isEmpty);
      expect(failure.errors, contains('Run devkit init'));

      final machine = await run(['status', '--quiet', '--json']);
      expect(machine.code, 0);
      expect(machine.errors, isEmpty);
      expect(singleObject(machine.output)['data']['initialized'], isFalse);
    },
  );

  test('quiet leaves required interactive input visible', () async {
    final result = await run(
      ['init', '--quiet'],
      input: '\n',
      terminalInput: true,
    );
    expect(result.code, 0);
    expect(result.output, isEmpty);
    expect(result.errors, contains('Enter project-relative'));
    expect(File(p.join(project.path, 'devkit.yaml')).existsSync(), isTrue);
  });

  test('verbose logs only contextual diagnostics to stderr', () async {
    const fixtureArgument = 'synthetic-argument-that-must-not-be-logged';
    for (final (command, exitCode) in [('status', 0), (fixtureArgument, 2)]) {
      final result = await run([command, '--verbose', '--json']);
      expect(result.code, exitCode);
      final report = singleObject(result.output);
      expect(report['exit_code'], exitCode);
      final operation = report['operation_id'] as String;
      expect(operation, isNotEmpty);
      final diagnostics = const LineSplitter().convert(result.errors);
      expect(diagnostics, hasLength(2));
      expect(diagnostics, everyElement(contains(operation)));
      expect(diagnostics.first.toLowerCase(), contains('start'));
      expect(diagnostics.last.toLowerCase(), contains('exit'));
      expect(diagnostics.last, matches(RegExp('\\b$exitCode\\b')));
      expect(result.errors, isNot(contains(fixtureArgument)));
      expect(result.errors, isNot(contains(project.path)));
      expect(result.errors, isNot(contains('--json')));
    }

    final conflict = await run(['status', '--quiet', '--verbose', '--json']);
    expect(conflict.code, 2);
    final report = singleObject(conflict.output);
    expect(report['status'], 'invalid_input');
    expect(
      report['message'],
      allOf(contains('--quiet'), contains('--verbose')),
    );
  });

  test('slow human terminal work reports activity only on stderr', () async {
    final git = await Process.run('git', ['init', '--quiet', project.path]);
    expect(git.exitCode, 0, reason: git.stderr as String);
    final result = await runZoned(
      () => run(['changes'], terminalError: true),
      zoneSpecification: ZoneSpecification(
        createTimer: (self, parent, zone, duration, callback) {
          // Advance the display threshold without changing Git's timeout.
          final delay = duration == const Duration(seconds: 1)
              ? Duration.zero
              : duration;
          return parent.createTimer(zone, delay, callback);
        },
      ),
    );
    // Hosted Git can have executable filters such as Git LFS. The
    // progress message precedes either supported report.
    expect(result.code, anyOf(0, 5), reason: result.errors);
    final lines = const LineSplitter().convert(result.errors);
    expect(lines.first, matches(r'^Operation [a-z0-9-]+ is still running\.$'));
    if (result.code == 5) {
      expect(lines[1], 'Git change evidence is unavailable.');
    } else {
      expect(lines, hasLength(1));
    }
    expect(result.output, isNot(contains('still running')));
  });

  test(
    'quick and unattended commands leave progress out of the streams',
    () async {
      var scheduledProgress = 0;
      await runZoned(
        () async {
          final quick = await run(['status'], terminalError: true);
          expect(quick.errors, isEmpty);
          expect(scheduledProgress, 1);

          final invocations = [
            (['status'], false),
            (['status', '--quiet'], true),
            (['status', '--json'], true),
            (['status', '--non-interactive'], true),
            (['mcp', 'serve'], true),
            (['--help'], true),
            (['--version'], true),
            (['init'], true),
          ];
          for (final (args, terminal) in invocations) {
            final result = await run(
              args,
              terminalError: terminal,
              input: '\n',
            );
            expect(result.errors, isNot(contains('still running')));
          }
          expect(scheduledProgress, 1);
        },
        zoneSpecification: ZoneSpecification(
          createTimer: (self, parent, zone, duration, callback) {
            if (duration == const Duration(seconds: 1)) scheduledProgress++;
            return parent.createTimer(zone, duration, callback);
          },
        ),
      );
    },
  );

  test('human error colors require a terminal and respect no-color', () async {
    const ansi = '\x1b[';
    const command = ['config', 'validate'];
    final terminal = await run(command, terminalErrorAnsi: true);
    expect(terminal.code, 2);
    expect(
      terminal.errors.contains(ansi),
      !Platform.environment.containsKey('NO_COLOR'),
    );

    final redirected = await run(command);
    final noColor = await run([
      ...command,
      '--no-color',
    ], terminalErrorAnsi: true);
    expect(redirected.code, 2);
    expect(noColor.code, 2);
    expect(noColor.errors, redirected.errors);
    expect(redirected.errors, isNot(contains(ansi)));

    final machine = await run([...command, '--json'], terminalErrorAnsi: true);
    expect(machine.code, 2);
    expect(machine.errors, isEmpty);
    expect(machine.output, isNot(contains(ansi)));
    expect(singleObject(machine.output)['status'], 'invalid_input');
  });

  test('verbose preserves the MCP stdout protocol', () async {
    final input = jsonEncode({
      'jsonrpc': '2.0',
      'id': 7,
      'method': 'initialize',
      'params': {
        'protocolVersion': '2025-11-25',
        'capabilities': <String, Object?>{},
        'clientInfo': {'name': 'fixture', 'version': '1.0.0'},
      },
    });
    final result = await run(['mcp', 'serve', '--verbose'], input: '$input\n');
    expect(result.code, 0);
    final response = singleObject(result.output);
    expect(response['jsonrpc'], '2.0');
    expect(response['id'], 7);
    expect(response['result'], contains('protocolVersion'));
    expect(response, isNot(contains('operation_id')));
    expect(result.errors, contains('started'));
    expect(result.errors, contains('exit code 0'));
    expect(result.errors, isNot(contains('protocolVersion')));
  });
}
