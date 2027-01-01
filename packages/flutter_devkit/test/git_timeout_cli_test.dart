import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  test(
    'a timed out Git probe releases its pipes while a helper still holds them',
    () async {
      final scratch = Directory.systemTemp.createTempSync(
        'devkit-git-timeout-',
      );
      addTearDown(() => scratch.deleteSync(recursive: true));
      final pidFile = File(p.join(scratch.path, 'helper.pid'));
      final inputClosed = File(p.join(scratch.path, 'stdin.closed'));
      final shim = File(p.join(scratch.path, 'git'))
        ..writeAsStringSync(r'''#!/bin/sh
/bin/sleep 25 &
helper=$!
printf '%s\n' "$helper" > "$DEVKIT_TEST_HELPER_PID"
if IFS= read -r unexpected_input; then
  exit 91
fi
printf '%s\n' closed > "$DEVKIT_TEST_INPUT_CLOSED"
wait "$helper"
''');
      final chmod = await Process.run('chmod', ['+x', shim.path]);
      expect(chmod.exitCode, 0, reason: chmod.stderr as String);
      final callerScript = File(p.join(scratch.path, 'caller.dart'))
        ..writeAsStringSync(r'''
import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/maintenance.dart';
import 'package:flutter_devkit/src/project.dart';

Future<void> main(List<String> arguments) async {
  stdout.writeln('ready');
  await stdout.flush();
  final report = await MaintenanceService(
    Project.find(path: arguments.single),
    timeout: const Duration(seconds: 1),
  ).changes();
  stdout.writeln(jsonEncode(report));
}
''');
      final caller = await Process.start(
        Platform.resolvedExecutable,
        [
          '--packages=${p.absolute('.dart_tool', 'package_config.json')}',
          callerScript.path,
          scratch.path,
        ],
        environment: {
          'PATH': scratch.path,
          'DEVKIT_TEST_HELPER_PID': pidFile.path,
          'DEVKIT_TEST_INPUT_CLOSED': inputClosed.path,
        },
      );
      final lines = StreamIterator(
        caller.stdout.transform(utf8.decoder).transform(const LineSplitter()),
      );
      final errors = caller.stderr.transform(utf8.decoder).join();
      var callerExited = false;
      final exitCode = caller.exitCode.then((code) {
        callerExited = true;
        return code;
      });

      int? helperPid() => pidFile.existsSync()
          ? int.tryParse(pidFile.readAsStringSync().trim())
          : null;

      try {
        expect(
          await lines.moveNext().timeout(const Duration(minutes: 1)),
          isTrue,
          reason: 'The fixture caller did not start.',
        );
        expect(lines.current, 'ready');
        const deadline = Duration(seconds: 5);
        expect(await lines.moveNext().timeout(deadline), isTrue);
        final report = jsonDecode(lines.current) as Map;
        expect(report['status'], 'unavailable');
        expect(report['evidence'], 'Git inventory timed out.');
        final pid = helperPid();
        expect(
          pid,
          isNotNull,
          reason: 'The Git fixture did not start its helper.',
        );
        expect(await exitCode.timeout(deadline), 0);
        expect(inputClosed.readAsStringSync().trim(), 'closed');
        expect(await errors.timeout(deadline), isEmpty);
        final helperAlive = await Process.run('kill', ['-0', '$pid']);
        expect(
          helperAlive.exitCode,
          0,
          reason: 'The helper must still hold the pipes.',
        );
      } finally {
        final pid = helperPid();
        if (pid != null && pid > 1) Process.killPid(pid, ProcessSignal.sigkill);
        if (!callerExited) caller.kill(ProcessSignal.sigkill);
        await lines.cancel();
        await exitCode;
      }
    },
    skip: Platform.isLinux || Platform.isMacOS
        ? false
        : 'This fixture uses POSIX inherited pipes.',
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
