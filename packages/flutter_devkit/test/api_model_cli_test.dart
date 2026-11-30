import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  test(
    'api model resolves a stored component and uses the create-only gate',
    () async {
      final fixture = Directory.systemTemp.createTempSync('devkit-model-cli-');
      addTearDown(() => fixture.deleteSync(recursive: true));
      File(p.join(fixture.path, 'contract.yaml')).writeAsStringSync('''
openapi: '3.0.3'
info:
  title: Synthetic account
  version: '1'
paths: {}
components:
  schemas:
    Account:
      type: object
      required: [id]
      properties:
        id:
          type: integer
        active:
          type: boolean
''');

      Future<Map<String, dynamic>> run(
        List<String> arguments,
        int expected,
      ) async {
        final output = StringBuffer();
        final errors = StringBuffer();
        final code = await DevKitCli(
          stdout: output,
          stderr: errors,
        ).run(['--project', fixture.path, '--offline', '--json', ...arguments]);
        expect(code, expected, reason: output.toString());
        expect(errors.toString(), isEmpty);
        return (jsonDecode(output.toString()) as Map<String, dynamic>)['data']
            as Map<String, dynamic>;
      }

      await run(['init', '--non-interactive'], 0);
      await run(['api', 'import', 'contract.yaml'], 0);
      const command = ['api', 'model', 'contract', 'Account', 'account'];
      final dry = await run([...command, '--dry-run'], 0);
      final relative = (dry['files'] as List).single as String;
      final file = File(p.joinAll([fixture.path, ...relative.split('/')]));
      expect(file.existsSync(), isFalse);

      final applied = await run(command, 0);
      expect(applied['sha256'], dry['sha256']);
      final source = file.readAsStringSync();
      expect(source, contains('fromJson'));
      expect(source, contains('toJson'));
      await run(command, 2);
      expect(file.readAsStringSync(), source);
      await run(['api', 'model', 'contract', 'Missing', 'absent'], 2);
    },
  );
}
