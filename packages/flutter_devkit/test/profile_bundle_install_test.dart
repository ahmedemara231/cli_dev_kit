import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:flutter_devkit/src/exclusive_file_publication.dart';
import 'package:flutter_devkit/src/project.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  const id = 'team-app';
  const version = '1.2.3-rc.1+build.4';
  const catalog = '.devkit/profiles/$id/$version.json';
  const receipt = '.devkit/profile-installs/$id/$version.json';
  const resourceRoot = '.devkit/profile-resources/$id/$version';
  const binary = 'assets/sample.bin';
  const empty = 'assets/empty.txt';
  const binaryBytes = [0, 0x0d, 0x0a, 0xff, 0x80];
  const description = 'First reviewed profile fixture';
  final timestamp = DateTime.utc(2024, 1, 2, 3, 4, 6);
  late Directory root;
  late String descriptor;
  late String descriptorDigest;

  String digest(List<int> bytes) => sha256.convert(bytes).toString();

  File file(String relative) =>
      File(p.joinAll([root.path, ...relative.split('/')]));

  File write(String relative, List<int> bytes) {
    final target = file(relative);
    target.parent.createSync(recursive: true);
    return target..writeAsBytesSync(bytes);
  }

  Map<String, Object?> snapshot() => {
    for (final entry in root.listSync(recursive: true, followLinks: false))
      p.relative(entry.path, from: root.path): entry is File
          ? digest(entry.readAsBytesSync())
          : entry.runtimeType.toString(),
  };

  String bundle(
    String directory, {
    String profileDescription = description,
    String? dartSdk,
    Map<String, List<int>> resources = const {empty: [], binary: binaryBytes},
  }) {
    final profile = utf8.encode('''
schema_version: 1
id: $id
version: $version
description: $profileDescription
${dartSdk == null ? '' : 'dart_sdk: "$dartSdk"\n'}''');
    write('$directory/profile.yaml', profile);
    final records = <Map<String, String>>[];
    for (final entry in resources.entries) {
      write('$directory/${entry.key}', entry.value);
      records.add({'path': entry.key, 'sha256': digest(entry.value)});
    }
    final path = '$directory/bundle.json';
    write(
      path,
      utf8.encode(
        jsonEncode({
          'schema_version': 1,
          'profile': {'path': 'profile.yaml', 'sha256': digest(profile)},
          'resources': records,
        }),
      ),
    );
    return path;
  }

  Future<({int code, Map<String, Object?> report})> run(
    List<String> args,
  ) async {
    final stdout = StringBuffer();
    final stderr = StringBuffer();
    final code = await DevKitCli(
      stdout: stdout,
      stderr: stderr,
    ).run(['--project', root.path, '--json', 'profile', ...args]);
    expect(stdout.toString(), isNotEmpty, reason: stderr.toString());
    final report = (jsonDecode(stdout.toString()) as Map)
        .cast<String, Object?>();
    return (code: code, report: report);
  }

  Future<Map<String, Object?>> success(List<String> args) async {
    final result = await run(args);
    expect(result.code, 0, reason: jsonEncode(result.report));
    expect(result.report['status'], 'ok');
    return result.report['data'] as Map<String, Object?>;
  }

  List<String> applyArguments({String? path, String? expected}) => [
    'install',
    path ?? descriptor,
    '--expect-descriptor',
    expected ?? descriptorDigest,
  ];

  Future<void> reject({String? path, String? expected}) async {
    final before = snapshot();
    final result = await run(applyArguments(path: path, expected: expected));
    expect(result.code, isNot(0), reason: jsonEncode(result.report));
    expect(result.report['status'], isNot('ok'));
    expect(snapshot(), before);
  }

  setUp(() {
    root = Directory.systemTemp.createTempSync('devkit bundle install ');
    descriptor = bundle('incoming');
    descriptorDigest = digest(file(descriptor).readAsBytesSync());
  });

  tearDown(() => root.deleteSync(recursive: true));

  test(
    'reports captured constraints even with a conflicting installed profile',
    () async {
      final approved = bundle('approved', dartSdk: 'any');
      final expected = digest(file(approved).readAsBytesSync());
      final applied = await success(
        applyArguments(path: approved, expected: expected),
      );
      expect(
        (applied['profile'] as Map)['dart_sdk'],
        containsPair('status', 'compatible'),
      );
      final candidate = bundle('candidate', dartSdk: '>=999.0.0');
      final before = snapshot();
      final blocked = await run(['install', candidate, '--dry-run']);
      expect(blocked.code, 4);
      final proposed = (blocked.report['data'] as Map)['profile'] as Map;
      expect(proposed['dart_sdk'], containsPair('status', 'incompatible'));
      final verified = await success([
        'verify-install',
        approved,
        '--expect-descriptor',
        expected,
      ]);
      expect(verified['status'], 'matches');
      expect(
        verified['profile'],
        containsPair('dart_sdk', {'constraint': 'any', 'status': 'compatible'}),
      );
      expect(snapshot(), before);
    },
  );

  List<String> verifyArgs() => [
    'verify-install',
    descriptor,
    '--expect-descriptor',
    descriptorDigest,
  ];

  Future<Map> verify(int expected) async {
    final before = snapshot();
    final result = await run(verifyArgs());
    expect(snapshot(), before);
    expect(result.code, expected, reason: jsonEncode(result.report));
    expect(jsonEncode(result.report), isNot(contains(description)));
    final data = result.report['data'] as Map;
    expect(data['status'], expected == 0 ? 'matches' : 'drift');
    expect(data.containsKey('dry_run'), isFalse);
    expect(data['trust_status'], 'pending');
    expect(data['compatibility_status'], 'pending');
    return data;
  }

  test(
    'verifies a local receipt, catalog and binary resources without repair',
    () async {
      final absent = await verify(4);
      expect(absent['receipt_status'], 'missing');
      expect((absent['profile'] as Map)['destination_status'], 'missing');
      await success(applyArguments());
      final complete = await verify(0);
      expect(complete['receipt_status'], 'matches');
      expect(
        (complete['resources'] as List).map((r) => r['destination_status']),
        everyElement('matches'),
      );
      write(
        configurationFile,
        utf8.encode(
          'schema_version: 1\nprofile: $id\nprofile_version: $version\n',
        ),
      );
      write(catalog, utf8.encode('damaged'));
      write('$resourceRoot/$binary', [1, ...binaryBytes.skip(1)]);
      file('$resourceRoot/$empty').deleteSync();
      final damaged = await verify(4);
      expect(damaged['receipt_status'], 'matches');
      expect((damaged['profile'] as Map)['destination_status'], 'changed');
      expect(
        {
          for (final r in damaged['resources'] as List)
            r['path']: r['destination_status'],
        },
        {binary: 'changed', empty: 'missing'},
      );
    },
  );

  test(
    'does not take output paths from a modified installation receipt',
    () async {
      await success(applyArguments());
      write(receipt, utf8.encode('{"outputs":{"../private":"unreviewed"}}'));
      final changed = await verify(4);
      expect(changed['receipt_status'], 'changed');
      expect(jsonEncode(changed), isNot(contains('private')));
      expect((changed['profile'] as Map)['destination_status'], 'matches');
      file(receipt).deleteSync();
      expect((await verify(4))['receipt_status'], 'missing');
      Directory(file(receipt).path).createSync();
      expect((await verify(4))['receipt_status'], 'unavailable');
    },
  );

  test(
    'does not follow a linked installation root with identical content',
    () async {
      await success(applyArguments());
      final path = file(resourceRoot).path;
      final moved = Directory(path).renameSync('${path}_old');
      Link(path).createSync(moved.path);
      final report = await verify(4);
      expect(
        (report['resources'] as List).map((r) => r['destination_status']),
        everyElement('unavailable'),
      );
    },
    skip: Platform.isWindows,
  );

  test(
    'requires the reviewed descriptor and refuses invalid source evidence',
    () async {
      for (final args in [
        ['verify-install', descriptor],
        [...verifyArgs(), '--dry-run'],
        [...verifyArgs().take(3), 'bad'],
        [...verifyArgs().take(3), '0' * 64],
      ]) {
        final before = snapshot();
        expect((await run(args)).code, 2);
        expect(snapshot(), before);
      }
      write('incoming/$binary', [10]);
      final before = snapshot();
      expect((await run(verifyArgs())).code, 2);
      expect(snapshot(), before);
    },
  );

  test(
    'publishes reviewed bytes once and leaves the active profile selected',
    () async {
      const older = 'incoming/older.yaml';
      write(older, utf8.encode('schema_version: 1\nid: $id\nversion: 1.0.0\n'));
      await success(['import', older]);
      write(
        configurationFile,
        utf8.encode(
          'schema_version: 1\nprofile: $id\nprofile_version: 1.0.0\n',
        ),
      );
      final before = snapshot();
      final preview = await success(['install', descriptor, '--dry-run']);
      expect(preview['descriptor_sha256'], descriptorDigest);
      expect(preview['receipt_path'], receipt);
      expect(preview['receipt_status'], 'available');
      expect(snapshot(), before);

      final installed = await success(applyArguments());

      expect(installed['status'], 'installed');
      expect(installed['descriptor_sha256'], descriptorDigest);
      final installedProfile = installed['profile'] as Map;
      final proposedProfile = preview['profile'] as Map;
      expect(installedProfile, {
        ...proposedProfile,
        'destination_status': 'published',
      });
      expect(installedProfile['destination'], catalog);
      expect(
        digest(file(catalog).readAsBytesSync()),
        proposedProfile['normalized_sha256'],
      );
      expect(installed['resources'], [
        for (final resource in preview['resources'] as List)
          {...resource as Map, 'destination_status': 'published'},
      ]);
      expect(file('$resourceRoot/$binary').readAsBytesSync(), binaryBytes);
      expect(file('$resourceRoot/$empty').lengthSync(), 0);
      final receiptBytes = file(receipt).readAsStringSync();
      expect(receiptBytes, contains(descriptorDigest));
      expect(receiptBytes, isNot(contains(description)));
      expect(receiptBytes, isNot(contains(root.path)));
      final after = snapshot();
      for (final entry in before.entries) {
        expect(after[entry.key], entry.value, reason: entry.key);
      }
      final active = await success(['list']);
      expect(active['active'], id);
      expect(active['active_version'], '1.0.0');
      expect(active['installed'], hasLength(2));

      final published = [
        receipt,
        '$resourceRoot/$empty',
        '$resourceRoot/$binary',
        catalog,
      ];
      for (final path in published) {
        file(path).setLastModifiedSync(timestamp);
      }
      final exactTimes = published
          .map((path) => file(path).lastModifiedSync())
          .toList();
      final retry = await success(applyArguments());
      expect(retry['status'], 'already_installed');
      expect(snapshot(), after);
      expect(
        published.map((path) => file(path).lastModifiedSync()),
        exactTimes,
      );

      // Equivalent bundle data with new descriptor bytes needs independent approval
      // and must not acquire the existing installation's receipt.
      final original = file(descriptor).readAsStringSync();
      write(descriptor, utf8.encode('$original\n'));
      await reject(expected: digest(file(descriptor).readAsBytesSync()));
    },
  );

  test(
    'rejects incorrect approvals and descriptor or member drift before writes',
    () async {
      final original = file(descriptor).readAsBytesSync();
      await reject(expected: '0' * 64);
      await reject(expected: 'bad');
      write(descriptor, [...original, 0x0a]);
      await reject();
      write(descriptor, original);

      write('incoming/$binary', [1, 2, 3]);
      await reject();
      write('incoming/$binary', binaryBytes);
      write('incoming/profile.yaml', utf8.encode('changed manifest'));
      await reject();
      expect(file(receipt).existsSync(), isFalse);
      expect(file(catalog).existsSync(), isFalse);
    },
  );

  test(
    'refuses unowned occupied destinations even if resource bytes match',
    () async {
      for (final (relative, bytes) in [
        ('$resourceRoot/$binary', binaryBytes),
        (catalog, utf8.encode('{}')),
      ]) {
        final retained = write(relative, bytes);
        await reject();
        expect(file(receipt).existsSync(), isFalse);
        retained.deleteSync();
      }
      write(receipt, utf8.encode('unrecognized receipt bytes'));
      await reject();
      expect(file(catalog).existsSync(), isFalse);
      expect(file('$resourceRoot/$binary').existsSync(), isFalse);
    },
  );

  test(
    'refuses protected outputs and unsafe destination parents before writes',
    () async {
      for (final protected in [receipt, catalog, '$resourceRoot/$binary']) {
        write(
          configurationFile,
          utf8.encode('schema_version: 1\nprotected_paths: [$protected]\n'),
        );
        await reject();
      }
      file(configurationFile).deleteSync();

      write('$resourceRoot/assets', [9]);
      await reject();
      expect(file(receipt).existsSync(), isFalse);
      expect(file(catalog).existsSync(), isFalse);
    },
  );

  test('retries only matching, unchanged pending receipt outputs', () async {
    await success(applyArguments());
    final oldCatalog = file(catalog).readAsBytesSync();
    final existing = file('$resourceRoot/$empty');
    final missing = file('$resourceRoot/$binary');
    final retainedReceipt = file(receipt).readAsBytesSync();

    // Model a durable intermediate state in an isolated fixture. The receipt
    // and one resource have landed, but the second resource and catalog have not.
    file(catalog).deleteSync();
    missing.deleteSync();
    expect(Directory(p.dirname(file(catalog).path)).listSync(), isEmpty);

    final alternate = bundle(
      'alternate',
      profileDescription: 'Competing fixture',
    );
    await reject(
      path: alternate,
      expected: digest(file(alternate).readAsBytesSync()),
    );

    write(
      configurationFile,
      utf8.encode('schema_version: 1\nprotected_paths: [$receipt]\n'),
    );
    await reject();
    file(configurationFile).deleteSync();

    existing.writeAsBytesSync([5, 6, 7]);
    await reject();
    expect(file(catalog).existsSync(), isFalse);
    expect(missing.existsSync(), isFalse);
    existing.writeAsBytesSync([]);
    existing.setLastModifiedSync(timestamp);
    final resourceTime = existing.lastModifiedSync();

    final recovered = await success(applyArguments());
    expect(recovered['status'], 'installed');
    expect(file(catalog).readAsBytesSync(), oldCatalog);
    expect(missing.existsSync(), isTrue);
    expect(missing.readAsBytesSync(), binaryBytes);
    expect(existing.lengthSync(), 0);
    expect(existing.lastModifiedSync(), resourceTime);
    expect(file(receipt).readAsBytesSync(), retainedReceipt);
  });

  test(
    'competing reviewed installs publish only one descriptor and its resources',
    () async {
      const alternateBytes = [0x10, 0x20, 0x30];
      const alternateDescription = 'Second reviewed profile fixture';
      final alternate = bundle(
        'alternate',
        profileDescription: alternateDescription,
        resources: const {binary: alternateBytes, empty: []},
      );
      final alternateDigest = digest(file(alternate).readAsBytesSync());
      final primaryPreview = await success([
        'install',
        descriptor,
        '--dry-run',
      ]);
      final alternatePreview = await success([
        'install',
        alternate,
        '--dry-run',
      ]);
      final compilerTemp = Directory.systemTemp.createTempSync(
        'devkit bundle race ',
      );
      addTearDown(() => compilerTemp.deleteSync(recursive: true));
      final kernel = p.join(compilerTemp.path, 'devkit.dill');
      final build = await Process.run(Platform.resolvedExecutable, [
        '--suppress-analytics',
        'compile',
        'kernel',
        'bin/devkit.dart',
        '-o',
        kernel,
      ]);
      expect(build.exitCode, 0, reason: '${build.stdout}\n${build.stderr}');

      Future<ProcessResult> apply(List<String> args) => Process.run(
        Platform.resolvedExecutable,
        [kernel, '--project', root.path, '--json', 'profile', ...args],
      );
      final results = await Future.wait([
        apply(applyArguments()),
        apply(applyArguments(path: alternate, expected: alternateDigest)),
      ]);
      expect(
        results.where((result) => result.exitCode == 0),
        hasLength(1),
        reason: results
            .map((result) => '${result.stdout}\n${result.stderr}')
            .join('\n'),
      );
      final primaryWon = results.first.exitCode == 0;
      final winner = primaryWon ? results.first : results.last;
      final loser = primaryWon ? results.last : results.first;
      final winnerData = jsonDecode(winner.stdout as String)['data'] as Map;
      expect(winnerData['status'], 'installed');
      expect(jsonDecode(loser.stdout as String)['status'], isNot('ok'));
      final preview = primaryWon ? primaryPreview : alternatePreview;
      final winnerHash = primaryWon ? descriptorDigest : alternateDigest;
      final loserHash = primaryWon ? alternateDigest : descriptorDigest;
      expect(winnerData['descriptor_sha256'], winnerHash);
      expect(
        digest(file(catalog).readAsBytesSync()),
        (preview['profile'] as Map)['normalized_sha256'],
      );
      expect(
        file('$resourceRoot/$binary').readAsBytesSync(),
        primaryWon ? binaryBytes : alternateBytes,
      );
      expect(file('$resourceRoot/$empty').lengthSync(), 0);
      expect(file(receipt).readAsStringSync(), contains(winnerHash));
      expect(file(receipt).readAsStringSync(), isNot(contains(loserHash)));
    },
    skip: !isExclusiveFilePublicationSupported,
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
