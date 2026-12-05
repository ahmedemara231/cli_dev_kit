import 'dart:io';

import 'package:flutter_devkit/src/cli.dart';

Future<void> main(List<String> arguments) async {
  exitCode = await DevKitCli(
    stdout: stdout,
    stderr: stderr,
    input: stdin,
    terminalInput: stdin.hasTerminal,
    terminalError: stderr.hasTerminal,
    terminalErrorAnsi: stderr.hasTerminal && stderr.supportsAnsiEscapes,
  ).run(arguments);
}
