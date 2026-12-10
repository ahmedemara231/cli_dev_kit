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
  const id = 'team-app';
  const version = '1.2.3-rc.1+build.4';
  const destination = '.devkit/profiles/team-app/1.2.3-rc.1+build.4.json';
  const resourceRoot = '.devkit/profile-resources/$id/$version';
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

  File descriptor(List<Map<String, Object?>> resources, {String? license}) =>
      write(
        descriptorPath,
        utf8.encode(
          jsonEncode({
            'schema_version': 1,
            'profile': member('profile.yaml', profile),
            'resources': resources,
            if (license != null) 'license': license,
          }),
        ),
      );

  Future<Map<String, Object?>> run(
    List<String> arguments,
    int expected, {
    String? projectPath,
  }) async {
    final output = StringBuffer();
    final errors = StringBuffer();
    final code = await DevKitCli(stdout: output, stderr: errors).run([
      '--project',
      projectPath ?? root.path,
      '--json',
      'profile',
      ...arguments,
    ]);
    expect(code, expected, reason: '$output\n$errors');
    return (jsonDecode(output.toString()) as Map).cast<String, Object?>();
  }

  Future<Map<String, Object?>> inspect(
    int expected, {
    String path = descriptorPath,
  }) => run(['inspect-bundle', path], expected);

  Future<Map<String, Object?>> previewInstall(
    int expected, {
    String path = descriptorPath,
  }) => run(['install', path, '--dry-run'], expected);

  Future<void> selectOlderProfile({String? protectedPath}) async {
    const olderPath = 'incoming/older.yaml';
    write(
      olderPath,
      utf8.encode('''
schema_version: 1
id: $id
version: 1.0.0
${protectedPath == null ? '' : 'protected_paths: [$protectedPath]'}
'''),
    );
    await run(['import', olderPath], 0);
    write(
      configurationFile,
      utf8.encode('schema_version: 1\nprofile: $id\nprofile_version: 1.0.0\n'),
    );
  }

  List<String> exportArguments(
    String descriptor,
    List<String> resources, {
    String? license,
    bool dryRun = false,
  }) => [
    'export-bundle',
    id,
    version,
    descriptor,
    for (final resource in resources) ...['--resource', resource],
    if (license != null) ...['--license', license],
    if (dryRun) '--dry-run',
  ];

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

  test(
    'previews exact normalized and resource bytes beside the active version',
    () async {
      const binary = 'assets/sample.bin';
      const empty = 'assets/empty.txt';
      final binaryBytes = [0, 0x0d, 0x0a, 0xff, 0x80];
      final binaryFile = write('incoming/$binary', binaryBytes);
      final emptyFile = write('incoming/$empty', []);
      final manifest = descriptor([
        member(binary, binaryFile),
        member(empty, emptyFile),
      ], license: 'MIT');
      await selectOlderProfile();

      final receiver = Directory.systemTemp.createTempSync(
        'devkit bundle oracle ',
      );
      addTearDown(() => receiver.deleteSync(recursive: true));
      profile.copySync(p.join(receiver.path, 'profile.yaml'));
      await run(['import', 'profile.yaml'], 0, projectPath: receiver.path);
      final normalized = File(
        p.joinAll([receiver.path, ...destination.split('/')]),
      ).readAsBytesSync();
      final before = snapshot();

      final report = await previewInstall(0);

      expect(report['status'], 'ok');
      final data = report['data'] as Map;
      expect(data['status'], 'preview');
      expect(data['dry_run'], isTrue);
      expect(data['descriptor_sha256'], digest(manifest.readAsBytesSync()));
      expect(data['trust_status'], 'pending');
      expect(data['compatibility_status'], 'pending');
      expect(data['license'], 'MIT');
      final profileBytes = profile.readAsBytesSync();
      final proposedProfile = data['profile'] as Map;
      expect(proposedProfile['path'], 'profile.yaml');
      expect(proposedProfile['sha256'], digest(profileBytes));
      expect(proposedProfile['bytes'], profileBytes.length);
      expect(proposedProfile['normalized_sha256'], digest(normalized));
      expect(
        proposedProfile['normalized_sha256'],
        isNot(proposedProfile['sha256']),
      );
      expect(proposedProfile['normalized_bytes'], normalized.length);
      expect(proposedProfile['id'], id);
      expect(proposedProfile['version'], version);
      expect(proposedProfile['destination'], destination);
      expect(proposedProfile['destination_status'], 'available');
      expect(
        data['resources'],
        unorderedEquals([
          {
            'path': binary,
            'sha256': digest(binaryBytes),
            'bytes': binaryBytes.length,
            'destination': '$resourceRoot/$binary',
            'destination_status': 'available',
          },
          {
            'path': empty,
            'sha256': digest([]),
            'bytes': 0,
            'destination': '$resourceRoot/$empty',
            'destination_status': 'available',
          },
        ]),
      );
      expect(jsonEncode(report), isNot(contains(privateDetail)));
      expect(jsonEncode(report), isNot(contains(root.path)));
      expect(snapshot(), before);
      final active = (await run(['list'], 0))['data'] as Map;
      expect(active['active'], id);
      expect(active['active_version'], '1.0.0');
      expect(active['installed'], hasLength(1));
    },
  );

  test(
    'previews profile-only bundles and requires approval without dry run',
    () async {
      descriptor([]);
      final before = snapshot();

      final report = await previewInstall(0);
      final data = report['data'] as Map;
      expect(data['status'], 'preview');
      expect(data['resources'], isEmpty);
      expect(data, isNot(contains('license')));

      final apply = await run(['install', descriptorPath], 7);
      expect(apply['status'], 'approval_required');
      expect(snapshot(), before);
    },
  );

  test(
    'refuses missing and mismatched bundle inputs and escaping members',
    () async {
      const resource = 'sample.bin';
      final asset = write('incoming/$resource', [1, 2, 3]);
      final expected = member(resource, asset);
      descriptor([expected]);
      asset.writeAsBytesSync([4, 5, 6]);
      var before = snapshot();
      expect((await previewInstall(2))['status'], 'invalid_input');
      expect(snapshot(), before);

      asset.deleteSync();
      before = snapshot();
      expect((await previewInstall(2))['status'], 'invalid_input');
      expect(
        (await previewInstall(2, path: 'missing.json'))['status'],
        'invalid_input',
      );
      expect(snapshot(), before);

      final outside = write('outside.bin', [7]);
      descriptor([member('../outside.bin', outside)]);
      before = snapshot();
      final report = await previewInstall(2);
      expect(report['status'], 'invalid_input');
      expect(jsonEncode(report), isNot(contains(root.path)));
      expect(snapshot(), before);
    },
  );

  test('reports effective project and active-profile protections', () async {
    const protected = 'assets/protected/sample.bin';
    const available = 'assets/available.bin';
    final blockedFile = write('incoming/$protected', [1]);
    final allowedFile = write('incoming/$available', [2]);
    descriptor([
      member(protected, blockedFile),
      member(available, allowedFile),
    ]);
    await selectOlderProfile(protectedPath: '$resourceRoot/assets/protected');
    write(
      configurationFile,
      utf8.encode('''
schema_version: 1
profile: $id
profile_version: 1.0.0
protected_paths: [$destination]
'''),
    );
    final before = snapshot();

    final report = await previewInstall(4);

    final data = report['data'] as Map;
    expect(data['status'], 'blocked');
    expect(data['profile'], containsPair('destination_status', 'protected'));
    final resources = {
      for (final item in data['resources'] as List) item['path']: item,
    };
    expect(
      resources[protected],
      containsPair('destination_status', 'protected'),
    );
    expect(
      resources[available],
      containsPair('destination_status', 'available'),
    );
    expect(snapshot(), before);
  });

  test(
    'reports occupied profile and resource destinations before any writes',
    () async {
      const resource = 'assets/sample.bin';
      final asset = write('incoming/$resource', [1, 2, 3]);
      descriptor([member(resource, asset)]);
      await run(['import', profilePath], 0);
      write('$resourceRoot/$resource', [1, 2, 3]);
      final before = snapshot();

      final report = await previewInstall(4);

      final data = report['data'] as Map;
      expect(data['status'], 'blocked');
      expect(data['profile'], containsPair('destination_status', 'occupied'));
      expect(
        (data['resources'] as List).single,
        containsPair('destination_status', 'occupied'),
      );
      expect(snapshot(), before);
    },
  );

  test(
    'reports linked profile destinations and resource parents as unsafe',
    () async {
      const resource = 'assets/sample.bin';
      final source = write('incoming/$resource', [1, 2, 3]);
      final retainedFile = write('existing/profile.json', [4]);
      final retainedAsset = write('existing/assets/sample.bin', [5]);
      descriptor([member(resource, source)]);
      final profileLink = Link(
        p.joinAll([root.path, ...destination.split('/')]),
      );
      profileLink.createSync(retainedFile.path, recursive: true);
      final assetsLink = Link(
        p.joinAll([root.path, ...resourceRoot.split('/'), 'assets']),
      );
      assetsLink.createSync(retainedAsset.parent.path, recursive: true);
      final before = snapshot();

      final report = await previewInstall(4);

      final data = report['data'] as Map;
      expect(data['status'], 'blocked');
      expect(data['profile'], containsPair('destination_status', 'unsafe'));
      expect(
        (data['resources'] as List).single,
        containsPair('destination_status', 'unsafe'),
      );
      expect(profileLink.targetSync(), retainedFile.path);
      expect(assetsLink.targetSync(), retainedAsset.parent.path);
      expect(snapshot(), before);
    },
    skip: Platform.isWindows
        ? 'Windows link creation needs a developer-mode or privileged runner.'
        : false,
  );

  test(
    'exports deterministic bytes and round-trips into another project',
    () async {
      const parent = 'sharing/team';
      const descriptor = '$parent/bundle.json';
      const binary = 'assets/sample.bin';
      const template = 'templates/fixture.txt';
      const templateText = 'Internal fixture template prose.';
      const binaryBytes = [0, 0x0d, 0x0a, 0xff, 0x80];
      final templateBytes = utf8.encode('$templateText\r\n');
      await run(['import', profilePath], 0);
      final newer = utf8.encode(
        profile.readAsStringSync().replaceFirst(version, '2.0.0'),
      );
      write('incoming/newer.yaml', newer);
      await run(['import', 'incoming/newer.yaml'], 0);
      write(
        configurationFile,
        utf8.encode('''
schema_version: 1
profile: $id
profile_version: 2.0.0
'''),
      );
      write(binary, binaryBytes);
      write(template, templateBytes);
      final selectedProfile = File(
        p.joinAll([root.path, ...destination.split('/')]),
      ).readAsBytesSync();
      final before = snapshot();
      final dryRun = await run(
        exportArguments(
          descriptor,
          [template, binary],
          license: 'MIT',
          dryRun: true,
        ),
        0,
      );
      final preview = dryRun['data'] as Map;
      expect(preview['dry_run'], isTrue);
      expect(preview['descriptor'], descriptor);
      expect(preview['id'], id);
      expect(preview['version'], version);
      expect(
        preview['files'],
        unorderedEquals([
          '$parent/profile.json',
          '$parent/$binary',
          '$parent/$template',
          descriptor,
        ]),
      );
      expect((preview['files'] as List).last, descriptor);
      expect(snapshot(), before);

      final result = await run(
        exportArguments(descriptor, [binary, template], license: 'MIT'),
        0,
      );
      expect(result['data'], {...preview, 'dry_run': false});
      expect(jsonEncode(result), isNot(contains(privateDetail)));
      expect(jsonEncode(result), isNot(contains(templateText)));
      File exported(String relative) => File(
        p.joinAll([root.path, ...parent.split('/'), ...relative.split('/')]),
      );
      final descriptorBytes = exported('bundle.json').readAsBytesSync();
      expect(preview['descriptor_sha256'], digest(descriptorBytes));
      expect(jsonDecode(utf8.decode(descriptorBytes)), {
        'schema_version': 1,
        'profile': {'path': 'profile.json', 'sha256': digest(selectedProfile)},
        'resources': [
          {'path': binary, 'sha256': digest(binaryBytes)},
          {'path': template, 'sha256': digest(templateBytes)},
        ],
        'license': 'MIT',
      });
      expect(exported('profile.json').readAsBytesSync(), selectedProfile);
      expect(exported(binary).readAsBytesSync(), binaryBytes);
      expect(exported(template).readAsBytesSync(), templateBytes);
      final after = snapshot();
      for (final entry in before.entries) {
        expect(after[entry.key], entry.value, reason: entry.key);
      }

      final receiver = Directory.systemTemp.createTempSync(
        'devkit bundle receiver ',
      );
      addTearDown(() => receiver.deleteSync(recursive: true));
      for (final member in ['bundle.json', 'profile.json', binary, template]) {
        final copy = File(p.joinAll([receiver.path, ...member.split('/')]));
        copy.parent.createSync(recursive: true);
        exported(member).copySync(copy.path);
      }
      final received = await run(
        ['inspect-bundle', 'bundle.json'],
        0,
        projectPath: receiver.path,
      );
      final inspection = received['data'] as Map;
      expect(inspection['status'], 'available');
      expect(inspection['descriptor_sha256'], preview['descriptor_sha256']);
      expect(inspection['profile']['id'], id);
      expect(inspection['profile']['version'], version);
      expect(inspection['profile']['destination_status'], 'available');
      expect(inspection['resources'], [
        {
          'path': binary,
          'sha256': digest(binaryBytes),
          'bytes': binaryBytes.length,
        },
        {
          'path': template,
          'sha256': digest(templateBytes),
          'bytes': templateBytes.length,
        },
      ]);
      expect(inspection['license'], 'MIT');
      expect(Directory(p.join(receiver.path, '.devkit')).existsSync(), isFalse);
    },
  );

  test(
    'rejects occupied and protected output members before any writes',
    () async {
      const asset = 'assets/sample.bin';
      await run(['import', profilePath], 0);
      write(asset, [0xff]);
      write('occupied/$asset', [0x12]);
      write(
        'existing/bundle.json',
        utf8.encode('retain the existing descriptor'),
      );
      write(
        configurationFile,
        utf8.encode('''
schema_version: 1
protected_paths: [protected/assets]
'''),
      );
      final before = snapshot();
      for (final output in ['occupied', 'existing', 'protected']) {
        for (final dryRun in [true, false]) {
          final report = await run(
            exportArguments('$output/bundle.json', [asset], dryRun: dryRun),
            2,
          );
          expect(report['status'], 'invalid_input');
          expect(snapshot(), before, reason: output);
        }
      }
    },
  );

  test(
    'rejects unavailable, escaping, and directory resource selections',
    () async {
      await run(['import', profilePath], 0);
      write('assets/sample.bin', [0xff]);
      final before = snapshot();
      for (final resource in [
        'assets',
        'missing.bin',
        '../outside.bin',
        '.git/config',
      ]) {
        final report = await run(
          exportArguments('sharing/bundle.json', [resource]),
          2,
        );
        expect(report['status'], 'invalid_input');
        expect(snapshot(), before, reason: resource);
      }
    },
  );

  test(
    'rejects linked resource files and parent directories before writes',
    () async {
      await run(['import', profilePath], 0);
      final asset = write('assets/sample.bin', [0xff]);
      Link(p.join(root.path, 'linked.bin')).createSync(asset.path);
      Link(p.join(root.path, 'linked-assets')).createSync(asset.parent.path);
      final before = snapshot();
      for (final resource in ['linked.bin', 'linked-assets/sample.bin']) {
        final report = await run(
          exportArguments('sharing/bundle.json', [resource]),
          2,
        );
        expect(report['status'], 'invalid_input');
        expect(jsonEncode(report), isNot(contains(root.path)));
        expect(snapshot(), before, reason: resource);
      }
    },
    skip: Platform.isWindows
        ? 'Windows link creation needs a developer-mode or privileged runner.'
        : false,
  );

  test('refuses recognized credential shapes without exposing them', () async {
    await run(['import', profilePath], 0);
    const resource = 'assets/fixture.txt';
    const header =
        '-----BEGIN '
        'PRIVATE KEY-----';
    write(resource, utf8.encode('$header\nSynthetic fixture marker only.\n'));
    final before = snapshot();
    for (final dryRun in [true, false]) {
      final report = await run(
        exportArguments('sharing/bundle.json', [resource], dryRun: dryRun),
        2,
      );
      expect(report['message'], contains('credential shape'));
      expect(jsonEncode(report), isNot(contains(header)));
      expect(snapshot(), before);
    }
  });
}
