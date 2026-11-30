import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  test(
    'offline release inspection reports metadata and partial evidence',
    () async {
      final fixture = Directory.systemTemp.createTempSync(
        'devkit-archive-cli-',
      );
      addTearDown(() => fixture.deleteSync(recursive: true));
      final archive = File(p.join(fixture.path, 'archive.json'));
      final original = jsonEncode({
        'base_url':
            'https://storage.googleapis.com/flutter_infra_release/releases',
        'current_release': {'stable': 'a' * 40},
        'releases': [
          {
            'hash': 'a' * 40,
            'channel': 'stable',
            'version': '3.44.1',
            'dart_sdk_arch': 'x64',
            'dart_sdk_version': '3.12.1',
            'release_date': '2026-07-02T00:00:00.000Z',
            'archive': 'stable/linux/flutter_linux_3.44.1-stable.tar.xz',
            'sha256': 'f' * 64,
          },
          {
            'hash': 'b' * 40,
            'channel': 'stable',
            'version': '3.44.0',
            'dart_sdk_arch': 'x64',
            'dart_sdk_version': '3.12.0',
            'release_date': '2026-07-01T00:00:00.000Z',
            'archive': 'stable/linux/flutter_linux_3.44.0-stable.tar.xz',
            'sha256': 'e' * 64,
          },
        ],
      });
      archive.writeAsStringSync(original);

      Future<Map<String, dynamic>> call(
        String architecture,
        int expected,
      ) async {
        final output = StringBuffer();
        final errors = StringBuffer();
        final code = await DevKitCli(stdout: output, stderr: errors).run([
          '--json',
          '--offline',
          '--project',
          fixture.path,
          'upgrade',
          'releases',
          'archive.json',
          '--from',
          '3.44.0',
          '--to',
          '3.44.1',
          '--arch',
          architecture,
        ]);
        expect(code, expected, reason: output.toString());
        expect(errors.toString(), isEmpty);
        return (jsonDecode(output.toString()) as Map<String, dynamic>)['data']
            as Map<String, dynamic>;
      }

      final result = await call('x64', 0);
      expect(
        (result['releases'] as List).map((row) => (row as Map)['version']),
        ['3.44.0', '3.44.1'],
      );
      expect((await call('arm64', 4))['status'], 'partial');
      expect(archive.readAsStringSync(), original);
      expect(fixture.listSync().map((file) => p.basename(file.path)), [
        'archive.json',
      ]);
    },
  );
}
