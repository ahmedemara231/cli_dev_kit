import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:flutter_devkit/src/project.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  const profilePath = 'incoming/profile.yaml';
  const descriptorPath = 'incoming/bundle.json';
  const destination = '.devkit/profiles/team-app/1.2.3-rc.1+build.4.json';
  const privateDetail = 'internal fixture profile detail';
  late Directory root;
  late File profile;

  File write(String path, List<int> bytes) {
    final file = File(p.joinAll([root.path, ...path.split('/')]));
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(bytes);
    return file;
  }

  String digest(List<int> bytes) => sha256.convert(bytes).toString();

  Map<String, Object?> member(String path, File file) => {
    'path': path,
    'sha256': digest(file.readAsBytesSync()),
  };

  File descriptor(List<Map<String, Object?>> resources) => write(
    descriptorPath,
    utf8.encode(
      jsonEncode({
        'schema_version': 1,
        'profile': member('profile.yaml', profile),
        'resources': resources,
      }),
    ),
  );

  Future<Map<String, Object?>> run(List<String> arguments, int expected) async {
    final output = StringBuffer();
    final errors = StringBuffer();
    final code = await DevKitCli(
      stdout: output,
      stderr: errors,
    ).run(['--project', root.path, '--json', 'profile', ...arguments]);
    expect(code, expected, reason: '$output\n$errors');
    return (jsonDecode(output.toString()) as Map).cast<String, Object?>();
  }

  Future<Map<String, Object?>> inspect(
    int expected, {
    String path = descriptorPath,
  }) => run(['inspect-bundle', path], expected);

  Map<String, Object?> snapshot() => {
    for (final entity in root.listSync(recursive: true, followLinks: false))
      p.relative(entity.path, from: root.path): entity is File
          ? digest(entity.readAsBytesSync())
          : entity.runtimeType.toString(),
  };

  setUp(() {
    root = Directory.systemTemp.createTempSync('devkit profile bundle ');
    profile = write(
      profilePath,
      utf8.encode(
        'schema_version: 1\r\n'
        'id: team-app\r\n'
        'version: 1.2.3-rc.1+build.4\r\n'
        'description: $privateDetail\r\n',
      ),
    );
  });

  tearDown(() => root.deleteSync(recursive: true));

  test(
    'inspects exact YAML bundle bytes without changing the project',
    () async {
      const descriptor = 'incoming/bundle.yaml';
      const resource = 'assets/sample.bin';
      final profileBytes = profile.readAsBytesSync();
      final resourceBytes = [0, 0x0d, 0x0a, 0xff, 0x80];
      write('incoming/$resource', resourceBytes);
      write(configurationFile, utf8.encode('malformed: ['));
      final descriptorBytes = utf8.encode('''
schema_version: 1
profile:
  path: profile.yaml
  sha256: ${digest(profileBytes)}
resources:
  - path: $resource
    sha256: ${digest(resourceBytes)}
license: MIT
''');
      write(descriptor, descriptorBytes);
      final before = snapshot();

      final report = await inspect(0, path: descriptor);

      expect(report['status'], 'ok');
      expect(report['data'], {
        'status': 'available',
        'schema_version': 1,
        'descriptor_sha256': digest(descriptorBytes),
        'profile': {
          'path': 'profile.yaml',
          'sha256': digest(profileBytes),
          'bytes': profileBytes.length,
          'id': 'team-app',
          'version': '1.2.3-rc.1+build.4',
          'destination': destination,
          'destination_status': 'available',
        },
        'resources': [
          {
            'path': resource,
            'sha256': digest(resourceBytes),
            'bytes': resourceBytes.length,
          },
        ],
        'license': 'MIT',
      });
      expect(jsonEncode(report), isNot(contains(privateDetail)));
      expect(snapshot(), before);
    },
  );

  test(
    'reports an exact installed profile collision without writing',
    () async {
      await run(['import', profilePath], 0);
      descriptor([]);
      final before = snapshot();

      final report = await inspect(4);

      expect(report['status'], 'partial');
      final data = report['data'] as Map;
      expect(data['status'], 'collision');
      expect(data['resources'], isEmpty);
      expect(data['profile']['destination'], destination);
      expect(data['profile']['destination_status'], 'occupied');
      expect(snapshot(), before);
    },
  );

  test(
    'rejects altered resource bytes without revealing their contents',
    () async {
      const detail = 'internal fixture resource detail';
      const path = 'asset.bin';
      final asset = write('incoming/$path', [0x0a]);
      descriptor([member(path, asset)]);
      asset.writeAsStringSync(detail);
      final before = snapshot();

      final report = await inspect(2);

      expect(report['status'], 'invalid_input');
      expect(jsonEncode(report), isNot(contains(detail)));
      expect(snapshot(), before);
    },
  );

  test('rejects aliased and escaping member paths', () async {
    final asset = write('incoming/Assets/one.bin', [1]);
    final siblingAsset = write('incoming/assets/two.bin', [2]);
    final outsideBundle = write('outside.bin', [3]);
    for (final members in [
      [member('profile.yaml', profile)],
      [member('Assets/one.bin', asset), member('assets/two.bin', siblingAsset)],
      [member('../outside.bin', outsideBundle)],
      [member(outsideBundle.path, outsideBundle)],
    ]) {
      descriptor(members);
      final report = await inspect(2);
      expect(report['status'], 'invalid_input');
      expect(jsonEncode(report), isNot(contains(root.path)));
    }
  });

  test('rejects a profile member that fails catalog validation', () async {
    profile.writeAsStringSync('''
schema_version: 1
id: team-app
version: 1.2.3
$privateDetail: true
''');
    descriptor([]);

    final report = await inspect(2);

    expect(report['status'], 'invalid_input');
    expect(jsonEncode(report), isNot(contains(privateDetail)));
  });

  test(
    'rejects symbolic links for descriptors, members, and parent directories',
    () async {
      final asset = write('incoming/assets/asset.bin', [1]);
      final manifest = descriptor([member('assets/asset.bin', asset)]);
      final incoming = manifest.parent.path;
      Link(p.join(incoming, 'linked.json')).createSync(manifest.path);
      Link(p.join(incoming, 'linked.bin')).createSync(asset.path);
      Link(p.join(incoming, 'linked-assets')).createSync(asset.parent.path);

      expect(
        (await inspect(2, path: 'incoming/linked.json'))['status'],
        'invalid_input',
      );
      for (final path in ['linked.bin', 'linked-assets/asset.bin']) {
        descriptor([member(path, asset)]);
        final report = await inspect(2);
        expect(report['status'], 'invalid_input');
        expect(jsonEncode(report), isNot(contains(root.path)));
      }
    },
    skip: Platform.isWindows
        ? 'Windows link creation needs a developer-mode or privileged runner.'
        : false,
  );

  test('bounds total member bytes across multiple resources', () async {
    final bytes = Uint8List(maxProjectDocumentBytes ~/ 2);
    final first = write('incoming/first.bin', bytes);
    final second = write('incoming/second.bin', bytes);
    descriptor([member('first.bin', first), member('second.bin', second)]);

    expect((await inspect(2))['status'], 'invalid_input');
  });
}
