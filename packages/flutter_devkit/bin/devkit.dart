import 'dart:io';

import 'package:flutter_devkit/src/cli.dart';

Future<void> main(List<String> arguments) async {
  exitCode = await DevKitCli(stdout: stdout, stderr: stderr).run(arguments);
}
