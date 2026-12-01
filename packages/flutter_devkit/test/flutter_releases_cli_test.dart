import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:flutter_devkit/src/dart_release_inventory.dart';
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
        List<String> command,
        int expected,
      ) async {
        final output = StringBuffer();
        final errors = StringBuffer();
        final code = await DevKitCli(
          stdout: output,
          stderr: errors,
        ).run(['--json', '--offline', '--project', fixture.path, ...command]);
        expect(code, expected, reason: output.toString());
        expect(errors.toString(), isEmpty);
        return (jsonDecode(output.toString()) as Map<String, dynamic>)['data']
            as Map<String, dynamic>;
      }

      const fetch = ['upgrade', 'fetch-archive', 'linux', 'cache.json'];
      final dryRun = await call([...fetch, '--dry-run'], 0);
      expect(dryRun['dry_run'], isTrue);
      expect(dryRun['archive_platform'], 'linux');
      expect(
        dryRun['official_url'],
        'https://storage.googleapis.com/flutter_infra_release/releases/releases_linux.json',
      );
      await call(fetch, 5);
      expect(File(p.join(fixture.path, 'cache.json')).existsSync(), isFalse);
      for (final output in ['archive.json', '../escape.json', 'cache.dart']) {
        await call([...fetch.take(3), output, '--dry-run'], 2);
      }
      await call(['upgrade', 'fetch-archive', 'other', 'out.json'], 2);
      const fetchDart = ['upgrade', 'fetch-dart-archive', 'dart.json'];
      final dartPreview = await call([...fetchDart, '--dry-run'], 0);
      expect(dartPreview['official_url'], DartReleaseInventory.officialUrl);
      await call(fetchDart, 5);
      final dartCache = File(p.join(fixture.path, 'dart.json'));
      expect(dartCache.existsSync(), isFalse);

      const releases = [
        'upgrade',
        'releases',
        'archive.json',
        '--from',
        '3.44.0',
        '--to',
        '3.44.1',
      ];
      final result = await call(releases, 0);
      expect(
        (result['releases'] as List).map((row) => (row as Map)['version']),
        ['3.44.0', '3.44.1'],
      );
      final page = utf8.encode(
        jsonEncode({
          'prefixes': [
            'channels/stable/release/3.12.0/',
            'channels/stable/release/3.12.1/',
          ],
        }),
      );
      dartCache.writeAsStringSync(
        jsonEncode({
          'schema_version': 1,
          'kind': 'dart_stable_release_inventory',
          'source_url': DartReleaseInventory.officialUrl,
          'retrieved_at': '2026-12-01T16:00:00.000Z',
          'pages': [
            {
              'base64': base64.encode(page),
              'sha256': '${sha256.convert(page)}',
            },
          ],
        }),
      );
      final withInventory = await call([
        ...releases,
        '--dart-archive',
        'dart.json',
      ], 0);
      final range =
          (withInventory['release_guidance'] as Map)['dart_range'] as Map;
      expect(range['status'], 'inventory_available');
      expect(range['inventory_versions'], ['3.12.0', '3.12.1']);
      expect(range['inventory_versions_without_reviewed_findings'], [
        '3.12.0',
        '3.12.1',
      ]);
      expect((range['inventory_source'] as Map)['path'], 'dart.json');
      final inventoryBytes = dartCache.readAsBytesSync();
      final withInventoryPlan = await call([
        'upgrade',
        'flutter',
        '--release-archive',
        'archive.json',
        '--from',
        '3.44.0',
        '--to',
        '3.44.1',
        '--dart-archive',
        'dart.json',
      ], 4);
      expect(
        (withInventoryPlan['release_archive'] as Map)['release_guidance'],
        withInventory['release_guidance'],
      );
      expect(dartCache.readAsBytesSync(), inventoryBytes);
      await call([...fetchDart, '--dry-run'], 2);
      await call(['upgrade', 'flutter', '--dart-archive', 'dart.json'], 2);
      expect(
        (await call([...releases, '--arch', 'arm64'], 4))['status'],
        'partial',
      );
      final plan = await call([
        'upgrade',
        'flutter',
        '--release-archive',
        'archive.json',
        '--from',
        '3.44.0',
        '--to',
        '3.44.1',
      ], 4);
      expect(plan['status'], 'partial');
      final evidence = plan['release_archive'] as Map;
      expect(evidence['baseline_source'], 'explicit');
      expect(evidence['status'], 'available');
      expect((evidence['releases'] as List), hasLength(2));
      expect(evidence['release_guidance'], result['release_guidance']);
      expect(
        (evidence['release_guidance']
            as Map)['flutter_without_reviewed_findings'],
        ['3.44.0', '3.44.1'],
      );
      expect(
        (plan['steps'] as List).any(
          (step) =>
              (step as Map)['id'] == 'release_evidence' &&
              step['status'] == 'pending',
        ),
        isTrue,
      );
      await call(['upgrade', 'flutter', '--from', '3.44.0'], 2);
      await call([
        'upgrade',
        'flutter',
        '--release-archive',
        'archive.json',
      ], 2);
      final macArchive = File(p.join(fixture.path, 'macos.json'));
      final macBytes = original
          .replaceAll(
            'stable/linux/flutter_linux_',
            'stable/macos/flutter_macos_',
          )
          .replaceAll('.tar.xz', '.zip');
      macArchive.writeAsStringSync(macBytes);
      final macReport = await call([
        'upgrade',
        'releases',
        'macos.json',
        '--platform',
        'macos',
        '--from',
        '3.44.0',
        '--to',
        '3.44.1',
      ], 0);
      expect(macReport['archive_platform'], 'macos');
      final macPlan = await call([
        'upgrade',
        'flutter',
        '--release-archive',
        'macos.json',
        '--archive-platform',
        'macos',
        '--from',
        '3.44.0',
        '--to',
        '3.44.1',
      ], 4);
      expect((macPlan['release_archive'] as Map)['archive_platform'], 'macos');
      await call(['upgrade', 'flutter', '--archive-platform', 'macos'], 2);
      expect(macArchive.readAsStringSync(), macBytes);
      expect(archive.readAsStringSync(), original);
      expect(
        fixture.listSync().map((file) => p.basename(file.path)),
        unorderedEquals(['archive.json', 'macos.json', 'dart.json']),
      );
    },
  );
}
