import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/architecture.dart';
import 'package:flutter_devkit/src/project.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;
  late ArchitectureService service;

  setUp(() {
    root = Directory.systemTemp.createTempSync('devkit architecture ');
    service = ArchitectureService(Project.find(path: root.path));
  });
  tearDown(() => root.deleteSync(recursive: true));

  File write(String path, String contents) {
    final file = File(p.joinAll([root.path, ...path.split('/')]));
    file.parent.createSync(recursive: true);
    return file..writeAsStringSync(contents);
  }

  Map<String, Object?> observed(Map<String, Object?> report) =>
      report['observed'] as Map<String, Object?>;

  List<Map<String, Object?>> findings(Map<String, Object?> report) =>
      (report['findings'] as List).cast<Map<String, Object?>>();

  test('reports missing optional documents for a generic project', () async {
    final report = await service.discover();

    expect(observed(report), {
      'library_roots': [],
      'infrastructure_candidates': [],
      'configured_roots': [],
      'protected_paths': [],
      'configured_rule_ids': [],
      'symbols': [],
      'roles': [],
    });
    expect(report['inferred_conventions'], isEmpty);
    expect(findings(report), [
      {
        'source': 'pubspec.yaml',
        'status': 'missing_pubspec',
        'severity': 'info',
      },
      {
        'source': 'devkit.yaml',
        'status': 'missing_configuration',
        'severity': 'info',
      },
    ]);
    expect(root.listSync(), isEmpty);
  });

  test('reports configured symbols, roles and profile definitions', () async {
    write('pubspec.yaml', 'name: sample\nenvironment:\n  sdk: ^3.13.0\n');
    write(
      '.dart_tool/package_config.json',
      jsonEncode({
        'configVersion': 2,
        'packages': [
          {
            'name': 'sample',
            'rootUri': '../',
            'packageUri': 'lib/',
            'languageVersion': '3.13',
          },
        ],
      }),
    );
    write('lib/shared/client.dart', 'class Client {}\n');
    write(
      'lib/src/shared/unconfigured.dart',
      'class OutsideConfiguredRoots {}\n',
    );
    write(
      '.devkit/profiles/sample/1.0.0.json',
      jsonEncode({
        'schema_version': 1,
        'id': 'sample',
        'version': '1.0.0',
        'protected_paths': ['lib/shared'],
        'rules': [
          {'id': 'PROFILE-1', 'severity': 'info', 'enforcement': 'manual'},
        ],
      }),
    );
    final config = write('devkit.yaml', '''
schema_version: 1
profile: sample
profile_version: 1.0.0
infrastructure_roots: [lib/shared, lib/missing]
protected_paths: [lib/retained]
infrastructure_roles:
  network: {symbol: Client, library_uri: 'package:sample/shared/client.dart'}
  storage: {symbol: Unavailable}
rules:
  - {id: PROJECT-1, severity: warning, enforcement: manual}
''');
    final original = config.readAsStringSync();
    final report = await service.discover();
    final facts = observed(report);

    expect(facts['library_roots'], ['lib', 'lib/src']);
    expect(facts['infrastructure_candidates'], [
      'lib/shared',
      'lib/src/shared',
    ]);
    expect(facts['configured_roots'], ['lib/missing', 'lib/shared']);
    expect(facts['protected_paths'], ['lib/retained', 'lib/shared']);
    expect(facts['configured_rule_ids'], ['PROFILE-1', 'PROJECT-1']);
    expect(facts['symbols'], [
      {
        'name': 'Client',
        'kind': 'class',
        'source': 'lib/shared/client.dart',
        'line': 1,
      },
    ]);
    expect(facts['roles'], [
      {
        'role': 'network',
        'symbol': 'Client',
        'status': 'resolved',
        'source': 'lib/shared/client.dart',
        'line': 1,
      },
      {'role': 'storage', 'symbol': 'Unavailable', 'status': 'missing'},
    ]);
    expect(findings(report).map((finding) => finding['status']), [
      'missing_root',
      'role_missing',
    ]);
    expect(report['inferred_conventions'], [
      {
        'kind': 'infrastructure_directory_names',
        'paths': ['lib/shared', 'lib/src/shared'],
        'interpretation': 'These directory names may indicate shared code.',
      },
    ]);
    expect(await service.discover(), report);
    expect(config.readAsStringSync(), original);
  });

  test(
    'bounds dependency names and withholds input values and unsafe keys',
    () async {
      final token = 'ghp_${'a' * 36}';
      final oversized = 'b' * 65;
      write(
        'pubspec.yaml',
        jsonEncode({
          'name': 'safe_package',
          'description': 'unshared package description',
          'dependencies': {
            for (var i = 129; i >= 0; i--)
              'dep_${i.toString().padLeft(3, '0')}': '^1.0.0',
            token: 'any',
            oversized: 'any',
            '/outside/private-package': 'any',
          },
          'dev_dependencies': {
            'test': {'git': 'https://private.example/repo'},
          },
          'dependency_overrides': {
            'component': {'path': '/outside/private-root'},
          },
        }),
      );
      final report = await service.discover();
      final pubspec = observed(report)['pubspec'] as Map;

      expect(pubspec['name'], 'safe_package');
      expect(pubspec['dependency_names'], [
        for (var i = 0; i < 128; i++) 'dep_${i.toString().padLeft(3, '0')}',
      ]);
      expect(pubspec['dev_dependency_names'], ['test']);
      expect(pubspec['dependency_override_names'], ['component']);
      expect(
        findings(report).map((row) => row['status']),
        containsAll(['entries_truncated', 'dependency_names_omitted']),
      );
      final json = jsonEncode(report);
      for (final private in [
        token,
        oversized,
        'outside',
        'private.example',
        'unshared package description',
      ]) {
        expect(json, isNot(contains(private)));
      }
    },
  );

  test(
    'reports unsafe configuration without exposing its source values',
    () async {
      write('devkit.yaml', '''
schema_version: 1
profile: minimal
infrastructure_roots: ['../../private-root']
''');
      write('pubspec.yaml', 'name: [private-package');
      final report = await service.discover();

      expect(observed(report)['configured_roots'], isEmpty);
      expect(findings(report).map((row) => row['status']), [
        'invalid_pubspec',
        'invalid_configuration',
      ]);
      expect(jsonEncode(report), isNot(contains('private-')));
    },
  );

  test(
    'skips linked evidence files and directories',
    () async {
      final outside = Directory.systemTemp.createTempSync(
        'devkit architecture outside',
      );
      addTearDown(() => outside.deleteSync(recursive: true));
      final manifest = File(p.join(outside.path, 'pubspec.yaml'))
        ..writeAsStringSync('name: outside_package\n');
      Directory(p.join(outside.path, 'core')).createSync();
      Link(p.join(root.path, 'pubspec.yaml')).createSync(manifest.path);
      Link(p.join(root.path, 'lib')).createSync(outside.path);
      final report = await service.discover();

      expect(observed(report)['library_roots'], isEmpty);
      expect(observed(report)['infrastructure_candidates'], isEmpty);
      expect(findings(report).first['status'], 'invalid_pubspec');
      expect(jsonEncode(report), isNot(contains('outside_package')));
    },
    skip: Platform.isWindows
        ? 'Creating symlinks may require elevation.'
        : false,
  );
}
