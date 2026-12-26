import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  test('impact resolves and disambiguates indexed symbol importers', () async {
    final fixture = Directory.systemTemp.createTempSync('devkit-impact-cli-');
    addTearDown(() => fixture.deleteSync(recursive: true));

    void write(String relative, String text) {
      final file = File(p.joinAll([fixture.path, ...relative.split('/')]));
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(text);
    }

    write(
      'pubspec.yaml',
      'name: impact_fixture\nenvironment:\n  sdk: ^3.13.0\n',
    );
    write(
      '.dart_tool/package_config.json',
      jsonEncode({
        'configVersion': 2,
        'packages': [
          {
            'name': 'impact_fixture',
            'rootUri': '../',
            'packageUri': 'lib/',
            'languageVersion': '3.13',
          },
        ],
      }),
    );
    write('devkit.yaml', '''
schema_version: 1
profile: minimal
infrastructure_roots: [lib]
''');
    write('lib/client.dart', 'class Client {}');
    write(
      'lib/service.dart',
      "import 'client.dart';\nClient createClient() => Client();",
    );
    write(
      'lib/screen.dart',
      "import 'service.dart';\nObject load() => createClient();",
    );

    Future<Map<String, dynamic>> impact(String query, int expected) async {
      final output = StringBuffer();
      final errors = StringBuffer();
      final code = await DevKitCli(stdout: output, stderr: errors).run([
        '--project',
        fixture.path,
        '--offline',
        '--json',
        'impact',
        query,
      ]);
      expect(code, expected, reason: output.toString());
      expect(errors.toString(), isEmpty);
      return (jsonDecode(output.toString()) as Map<String, dynamic>)['data']
          as Map<String, dynamic>;
    }

    final resolved = await impact('Client', 0);
    expect((resolved['direct'] as List).map((node) => (node as Map)['id']), [
      'package:impact_fixture/service.dart',
    ]);
    expect(
      (resolved['transitive'] as List).map((node) => (node as Map)['id']),
      ['package:impact_fixture/screen.dart'],
    );
    expect((await impact('Absent', 5))['status'], 'missing');
    write('lib/other.dart', 'class Client {}');
    expect((await impact('Client', 4))['candidates'], hasLength(2));
    final qualified = await impact(
      'package:impact_fixture/client.dart#Client',
      0,
    );
    expect(qualified['status'], 'resolved');
  });
}
