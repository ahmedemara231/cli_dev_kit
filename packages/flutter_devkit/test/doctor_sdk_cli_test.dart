import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  test('doctor reports SDK cache and pin evidence without running Flutter', () async {
    final scratch = Directory.systemTemp.createTempSync('devkit doctor ');
    addTearDown(() => scratch.deleteSync(recursive: true));
    final project = Directory(p.join(scratch.path, 'project'))..createSync();
    final executable = p.join(scratch.path, 'devkit.dill');
    final compiled = await Process.run(Platform.resolvedExecutable, [
      'compile',
      'kernel',
      'bin/devkit.dart',
      '-o',
      executable,
    ]);
    expect(
      compiled.exitCode,
      0,
      reason: '${compiled.stdout}\n${compiled.stderr}',
    );
    final sdk = Directory(p.join(scratch.path, 'Flutter SDK'));
    final bin = Directory(p.join(sdk.path, 'bin'));
    final marker = File(p.join(scratch.path, 'flutter invoked'));
    final launcher =
        File(p.join(bin.path, Platform.isWindows ? 'flutter.bat' : 'flutter'))
          ..createSync(recursive: true)
          ..writeAsStringSync(
            Platform.isWindows
                ? '@echo off\r\necho invoked>"%DEVKIT_TEST_FLUTTER_MARKER%"\r\nexit /b 99\r\n'
                : '#!/bin/sh\nprintf "invoked\\n" > "\$DEVKIT_TEST_FLUTTER_MARKER"\nexit 99\n',
          );
    if (!Platform.isWindows) {
      final chmod = await Process.run('chmod', ['+x', launcher.path]);
      expect(chmod.exitCode, 0, reason: chmod.stderr as String);
    }
    final cache = File(p.join(bin.path, 'cache', 'flutter.version.json'))
      ..createSync(recursive: true)
      ..writeAsStringSync(
        jsonEncode({'frameworkVersion': '3.50.1', 'dartSdkVersion': '3.14.1'}),
      );
    File(p.join(project.path, '.fvmrc'))
        .writeAsStringSync('{"flutter":"3.50.1"}');
    for (final platform in ['android', 'web']) {
      Directory(p.join(project.path, platform)).createSync();
    }
    File(p.join(project.path, 'windows')).writeAsStringSync('not a directory');
    if (!Platform.isWindows) {
      final outside = Directory(p.join(scratch.path, 'outside'))..createSync();
      Link(p.join(project.path, 'ios')).createSync(outside.path);
    }
    final environment = {
      for (final entry in Platform.environment.entries)
        if (!const {'PATH', 'FLUTTER_ROOT'}.contains(entry.key.toUpperCase()))
          entry.key: entry.value,
      'PATH': bin.path,
      'FLUTTER_ROOT': sdk.path,
      'DEVKIT_TEST_FLUTTER_MARKER': marker.path,
    };

    Future<Map<String, dynamic>> cli(List<String> command, int exitCode) async {
      final result = await Process.run(
        Platform.resolvedExecutable,
        [
          executable,
          '--project',
          project.path,
          ...command,
          '--offline',
          '--no-ai',
          '--json',
        ],
        environment: environment,
        includeParentEnvironment: false,
      );
      expect(
        result.exitCode,
        exitCode,
        reason: '${result.stdout}\n${result.stderr}',
      );
      expect(result.stderr, isEmpty);
      final report = jsonDecode(result.stdout as String) as Map;
      expect(report['exit_code'], exitCode);
      return (report['data'] as Map).cast<String, dynamic>();
    }

    final doctor = await cli(['doctor'], 0);
    expect(doctor['flutter'], launcher.path);
    expect(doctor['dart'], Platform.version.split(' ').first);
    expect(doctor['host'], Platform.operatingSystem);
    expect(doctor['platform_directories'], ['android', 'web']);
    final init = await cli(['init', '--dry-run'], 0);
    expect(
      (init['discovery'] as Map)['platform_directories'],
      doctor['platform_directories'],
    );
    final evidence = doctor['flutter_sdk'] as Map;
    expect(evidence['status'], 'cached');
    expect(evidence['source'], 'FLUTTER_ROOT');
    expect(evidence['flutter_version'], '3.50.1');
    expect(evidence['bundled_dart_version'], '3.14.1');
    expect(evidence['project_flutter_pin'], '3.50.1');
    expect(evidence['matches_project_version_pin'], isTrue);
    expect((await cli(['upgrade', 'flutter'], 4))['sdk'], evidence);
    expect(marker.existsSync(), isFalse);

    final profileFile = File(p.join(project.path, 'profile.yaml'));
    for (final (version, constraint) in [
      ('1.0.0', '>=3.50.0 <4.0.0'),
      ('1.0.1', '>=4.0.0'),
    ]) {
      profileFile.writeAsStringSync(
        'schema_version: 1\nid: fixture\nversion: $version\nflutter_sdk: "$constraint"\n',
      );
      final bundle = File(p.join(project.path, 'bundle.json'));
      bundle.writeAsStringSync(
        jsonEncode({
          'schema_version': 1,
          'profile': {
            'path': 'profile.yaml',
            'sha256': sha256.convert(profileFile.readAsBytesSync()).toString(),
          },
          'resources': [],
        }),
      );
      final preview = await cli([
        'profile',
        'install',
        'bundle.json',
        '--dry-run',
      ], 0);
      expect(preview['compatibility_status'], 'pending');
      expect(preview['trust_status'], 'pending');
      expect((preview['profile'] as Map)['flutter_sdk'], {
        'constraint': constraint,
        'status': version == '1.0.0' ? 'compatible' : 'incompatible',
        'cached_version': '3.50.1',
      });
      expect(
        File(p.join(project.path, preview['receipt_path'] as String))
            .existsSync(),
        isFalse,
      );
      await cli(['profile', 'import', 'profile.yaml'], 0);
    }
    expect(
      (await cli([
        'profile',
        'validate',
        'fixture',
        '1.0.0',
      ], 0))['flutter_sdk'],
      {
        'status': 'compatible',
        'constraint': '>=3.50.0 <4.0.0',
        'cached_version': '3.50.1',
      },
    );
    expect(
      (await cli([
        'profile',
        'validate',
        'fixture',
        '1.0.1',
      ], 0))['flutter_sdk'],
      {
        'status': 'incompatible',
        'constraint': '>=4.0.0',
        'cached_version': '3.50.1',
      },
    );

    cache.deleteSync();
    final collision = await cli([
      'profile',
      'inspect-bundle',
      'bundle.json',
    ], 4);
    expect((collision['profile'] as Map)['flutter_sdk'], {
      'constraint': '>=4.0.0',
      'status': 'unavailable',
    });
    expect(
      (await cli([
        'profile',
        'validate',
        'fixture',
        '1.0.0',
      ], 0))['flutter_sdk'],
      {'status': 'unavailable', 'constraint': '>=3.50.0 <4.0.0'},
    );
    final missing = await cli(['doctor'], 0);
    expect(missing['flutter'], launcher.path);
    final unavailable = missing['flutter_sdk'] as Map;
    expect(unavailable['status'], 'unavailable');
    expect(unavailable['project_flutter_pin'], '3.50.1');
    expect(unavailable, isNot(contains('flutter_version')));
    expect(marker.existsSync(), isFalse);
  }, timeout: const Timeout(Duration(minutes: 2)));
}
