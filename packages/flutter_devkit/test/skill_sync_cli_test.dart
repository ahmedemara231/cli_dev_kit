import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const _config = 'schema_version: 1\nprofile: minimal\n';
const _source = 'incoming/verify';
const _catalog = '.devkit/skill-versions';
const _sync = ['skill', 'sync', _source];

String _manifest(String version) =>
    '''
---
name: verify
description: Review a local change.
metadata: {version: '$version'}
---
manifest_body_marker
''';

void main() {
  late Directory root;

  setUp(() => root = Directory.systemTemp.createTempSync('devkit-skill-sync-'));
  tearDown(() => root.deleteSync(recursive: true));

  File file(String relative) =>
      File(p.joinAll([root.path, ...relative.split('/')]));

  Future<Map<String, dynamic>> cli(List<String> command, int expected) async {
    final output = StringBuffer();
    final errors = StringBuffer();
    final code = await DevKitCli(stdout: output, stderr: errors).run([
      '--project',
      root.path,
      '--offline',
      '--no-ai',
      '--json',
      ...command,
    ]);
    final result = jsonDecode(output.toString()) as Map<String, dynamic>;
    expect(errors.toString(), isEmpty);
    expect(code, expected, reason: result.toString());
    expect(result['exit_code'], expected);
    expect(output.toString(), isNot(contains('manifest_body_marker')));
    return result['data'] as Map<String, dynamic>;
  }

  test(
    'syncs new versions without rewriting identical bundles or selection',
    () async {
      const initial = '$_catalog/1.2.3/verify';
      const settings = '${_config}skills: [$initial/SKILL.md]\n';
      final config = file('devkit.yaml')..writeAsStringSync(settings);
      final manifest = file('$_source/SKILL.md')
        ..createSync(recursive: true)
        ..writeAsStringSync(_manifest('1.2.3'));
      const bytes = [0, 255, 128];
      final asset = file('$_source/assets/sample.bin')
        ..createSync(recursive: true)
        ..writeAsBytesSync(bytes);
      const initialPlan = {
        'skill': 'verify',
        'version': '1.2.3',
        'manifest': '$initial/SKILL.md',
        'discoverable': true,
      };
      const expectedFiles = ['$initial/assets/sample.bin', '$initial/SKILL.md'];
      expect(await cli([..._sync, '--dry-run'], 0), {
        ...initialPlan,
        'outcome': 'planned',
        'dry_run': true,
        'files': expectedFiles,
      });
      expect(file('$initial/SKILL.md').existsSync(), isFalse);
      expect(await cli(_sync, 0), {
        ...initialPlan,
        'outcome': 'installed',
        'dry_run': false,
        'files': expectedFiles,
      });

      final installedManifest = file('$initial/SKILL.md');
      final installedAsset = file('$initial/assets/sample.bin');
      final installed = [installedManifest, installedAsset];
      for (final entry in installed) {
        entry.setLastModifiedSync(DateTime.utc(2001));
      }
      final timestamps = installed
          .map((entry) => entry.lastModifiedSync())
          .toList();
      for (final dryRun in [false, true]) {
        expect(await cli([..._sync, if (dryRun) '--dry-run'], 0), {
          ...initialPlan,
          'outcome': 'unchanged',
          'dry_run': dryRun,
          'files': <String>[],
        });
      }

      const next = '$_catalog/1.2.4/verify';
      manifest.writeAsStringSync(_manifest('1.2.4'));
      asset.writeAsBytesSync([255, 128, 0]);
      final nextResult = await cli(_sync, 0);
      expect(nextResult['outcome'], 'installed');
      expect(nextResult['manifest'], '$next/SKILL.md');
      expect(nextResult['discoverable'], isFalse);
      expect(file('$next/assets/sample.bin').readAsBytesSync(), [255, 128, 0]);
      expect(installed.map((entry) => entry.lastModifiedSync()), timestamps);
      expect(installedManifest.readAsStringSync(), _manifest('1.2.3'));
      expect(installedAsset.readAsBytesSync(), bytes);
      final list = await cli(['skill', 'list'], 0);
      expect(
        (list['skills'] as List).single,
        containsPair('path', '$initial/SKILL.md'),
      );
      expect(config.readAsStringSync(), settings);
    },
  );

  test(
    'rejects protected installs and divergent bytes for an existing version',
    () async {
      const destination = '$_catalog/1.2.3/verify';
      final config = file('devkit.yaml')
        ..writeAsStringSync('${_config}protected_paths: [$destination]\n');
      final manifest = file('$_source/SKILL.md')
        ..createSync(recursive: true)
        ..writeAsStringSync(_manifest('1.2.3'));
      const bytes = [0, 255, 128];
      final asset = file('$_source/assets/sample.bin')
        ..createSync(recursive: true)
        ..writeAsBytesSync(bytes);

      await cli(_sync, 2);
      expect(file('$destination/SKILL.md').existsSync(), isFalse);
      expect(file('$destination/assets/sample.bin').existsSync(), isFalse);
      config.writeAsStringSync(_config);
      await cli(_sync, 0);

      asset.writeAsBytesSync([0, 128, 255]);
      await cli(_sync, 2);
      asset.writeAsBytesSync(bytes);
      manifest.writeAsStringSync('${_manifest('1.2.3')}\n');
      await cli([..._sync, '--dry-run'], 2);
      manifest.writeAsStringSync(_manifest('1.2.3'));
      file('$_source/assets/added.bin').writeAsBytesSync([1]);
      await cli(_sync, 2);

      expect(
        file('$destination/SKILL.md').readAsStringSync(),
        _manifest('1.2.3'),
      );
      expect(file('$destination/assets/sample.bin').readAsBytesSync(), bytes);
      expect(file('$destination/assets/added.bin').existsSync(), isFalse);
    },
  );
}
