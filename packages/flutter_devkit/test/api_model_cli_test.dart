import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  test(
    'api model generates nested DTOs and preserves create-only writes',
    () async {
      final fixture = Directory.systemTemp.createTempSync('devkit-model-cli-');
      addTearDown(() => fixture.deleteSync(recursive: true));
      File(p.join(fixture.path, 'contract.yaml')).writeAsStringSync(r'''
openapi: '3.0.3'
info:
  title: Synthetic account
  version: '1'
paths: {}
components:
  schemas:
    Account:
      type: object
      required: [id, profile, contacts]
      properties:
        id:
          type: integer
        active:
          type: boolean
        profile:
          $ref: '#/components/schemas/Profile'
        contacts:
          type: array
          items:
            $ref: '#/components/schemas/Profile'
    Profile:
      type: object
      additionalProperties: false
      required: [label, flags]
      properties:
        label:
          type: string
        flags:
          type: object
          required: [public]
          properties:
            public:
              type: boolean
    External:
      type: object
      properties:
        profile:
          $ref: 'https://example.invalid/profile.yaml#/Profile'
    Dangling:
      type: object
      properties:
        profile:
          $ref: '#/components/schemas/Missing'
    Recursive:
      type: object
      properties:
        profile:
          $ref: '#/components/schemas/Recursive'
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
        final result = jsonDecode(output.toString()) as Map<String, dynamic>;
        expect(result['exit_code'], expected);
        return result;
      }

      await run(['init', '--non-interactive'], 0);
      await run(['api', 'import', 'contract.yaml'], 0);
      for (final schema in ['External', 'Dangling', 'Recursive']) {
        final output = await run([
          'api',
          'model',
          'contract',
          schema,
          schema.toLowerCase(),
        ], 2);
        expect(output['status'], 'invalid_input', reason: schema);
      }
      final generated = Directory(
        p.join(fixture.path, 'lib', 'devkit_generated'),
      );
      expect(generated.existsSync(), isFalse);

      const command = ['api', 'model', 'contract', 'Account', 'account'];
      final preview = await run([...command, '--dry-run'], 0);
      final dry = preview['data'] as Map<String, dynamic>;
      final relative = (dry['files'] as List).single as String;
      final file = File(p.joinAll([fixture.path, ...relative.split('/')]));
      expect(file.existsSync(), isFalse);

      final applied = await run(command, 0);
      expect(applied['data']['sha256'], dry['sha256']);
      final source = file.readAsStringSync();

      final script = File(p.join(fixture.path, 'verify_model.dart'));
      await script.writeAsString('''
import 'dart:convert';

import '$relative';

void main() {
  final account = Account.fromJson({
    'id': 42,
    'profile': {'label': 'Owner', 'flags': {'public': false}},
    'contacts': [
      {'label': 'Friend', 'flags': {'public': true}},
    ],
  });
  final bool isPublic = account.profile.flags.public;
  final String label = account.contacts.single.label;
  if (isPublic || label != 'Friend') {
    throw StateError('Unexpected typed model values.');
  }
  print(jsonEncode(account.toJson()));
}
''');
      final result = await Process.run(Platform.resolvedExecutable, [
        script.path,
      ], workingDirectory: fixture.path);
      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
      expect(jsonDecode(result.stdout as String), {
        'id': 42,
        'profile': {
          'label': 'Owner',
          'flags': {'public': false},
        },
        'contacts': [
          {
            'label': 'Friend',
            'flags': {'public': true},
          },
        ],
      });

      await run(command, 2);
      expect(file.readAsStringSync(), source);
      await run(['api', 'model', 'contract', 'Missing', 'absent'], 2);
    },
  );
}
