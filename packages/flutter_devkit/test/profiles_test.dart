import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/changes.dart';
import 'package:flutter_devkit/src/config_edit_writer.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:flutter_devkit/src/generation.dart';
import 'package:flutter_devkit/src/profiles.dart';
import 'package:flutter_devkit/src/project.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;
  late Project project;
  late ProfileCatalog catalog;

  File write(String path, String text) {
    final file = File(p.joinAll([root.path, ...path.split('/')]));
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(text);
    return file;
  }

  void install(Map<String, Object?> fields) {
    write('manifest.json', jsonEncode(fields));
    CreateFiles(project).apply(catalog.importProfile('manifest.json'));
  }

  setUp(() {
    root = Directory.systemTemp.createTempSync('devkit profile fixture ');
    project = Project.find(path: root.path);
    catalog = ProfileCatalog(project);
  });

  tearDown(() => root.deleteSync(recursive: true));

  test('checks inline template integrity at import and on catalog reload', () {
    const body = 'class {{class_name}}Receipt {}';
    final digest = sha256.convert(utf8.encode(body)).toString();
    final manifest = {
      'schema_version': 1,
      'id': 'shop',
      'version': '1.0.0',
      'generators': {
        'receipt': {
          'content': body,
          'naming': '{{name}}.dart',
          'output': 'lib',
          'template_version': '2.0.1-rc.1+build.2',
          'template_sha256': digest,
        },
      },
    };
    write(
      'altered.json',
      jsonEncode(manifest).replaceFirst('Receipt', 'Invoice'),
    );
    expect(() => catalog.importProfile('altered.json'), throwsFormatException);
    expect(catalog.list(), isEmpty);
    install(manifest);
    final profile = catalog.load('shop', '1.0.0');
    expect(profile['generators'], manifest['generators']);
    final service = GenerationService(root, profile);
    expect(service.render('receipt', 'cart'), {
      'lib/cart.dart': 'class CartReceipt {}',
    });
    final record = File(
      p.join(root.path, '.devkit', 'profiles', 'shop', '1.0.0.json'),
    );
    record.writeAsStringSync(
      record.readAsStringSync().replaceFirst('Receipt', 'Invoice'),
    );
    expect(() => catalog.load('shop', '1.0.0'), throwsFormatException);
  });

  const catalogRole = {
    'symbol': 'CatalogClient',
    'source': 'lib/src/client.dart',
    'library_uri': 'package:demo/demo.dart',
    'required_methods': ['load', 'save'],
    'required_static_fields': {'zones': 'List<String>'},
  };
  const roleManifest = {
    'schema_version': 1,
    'id': 'catalog',
    'version': '1.0.0',
    'infrastructure_roles': {'client': catalogRole},
  };

  test('pinned role definitions round-trip and retain project-owned scope', () {
    install(roleManifest);
    final exported = catalog
        .exportManifest('catalog', '1.0.0', 'out.json')
        .values
        .single;
    expect(
      jsonDecode(exported)['infrastructure_roles'],
      roleManifest['infrastructure_roles'],
    );
    expect(catalog.bundleManifest(utf8.encode(exported)).normalized, exported);
    const unpinned = {'profile': 'catalog'};
    expect(catalog.effectiveConfig(unpinned), unpinned);
    const pinned = {...unpinned, 'profile_version': '1.0.0'};
    final effective = catalog.effectiveConfig(pinned);
    expect(
      effective['infrastructure_roles'],
      roleManifest['infrastructure_roles'],
    );
    expect(effective, isNot(contains('infrastructure_roots')));

    final remapped = catalog.effectiveConfig({
      ...pinned,
      'infrastructure_roots': ['lib/shared'],
      'infrastructure_roles': {
        'client': {'symbol': 'LocalClient'},
        'clock': {'symbol': 'Clock'},
      },
    });
    expect(remapped['infrastructure_roots'], ['lib/shared']);
    expect(remapped['infrastructure_roles'], {
      'client': {
        'symbol': 'LocalClient',
        'required_methods': ['load', 'save'],
        'required_static_fields': {'zones': 'List<String>'},
      },
      'clock': {'symbol': 'Clock'},
    });
    final custom = catalog.effectiveConfig({
      ...pinned,
      'infrastructure_roles': {
        'client': {
          'symbol': 'LocalClient',
          'required_methods': ['fetch'],
        },
      },
    });
    expect(custom['infrastructure_roles']['client'], {
      'symbol': 'LocalClient',
      'required_methods': ['fetch'],
      'required_static_fields': {'zones': 'List<String>'},
    });
    final localFields = catalog.effectiveConfig({
      ...pinned,
      'infrastructure_roles': {
        'client': {
          'symbol': 'LocalClient',
          'required_static_fields': {'regions': 'Set<int>'},
        },
      },
    });
    expect(localFields['infrastructure_roles']['client'], {
      'symbol': 'LocalClient',
      'required_methods': ['load', 'save'],
      'required_static_fields': {'regions': 'Set<int>'},
    });
    expect(
      catalog.load('catalog', '1.0.0')['infrastructure_roles'],
      roleManifest['infrastructure_roles'],
    );
  });

  test('pinned variable requirements survive remapping and reject conflicting members', () {
    install({
      ...roleManifest,
      'infrastructure_roles': {
        'queue': {'symbol': 'items', 'required_variable_type': 'Set<int>'},
      },
    });
    Map remap(Map<String, Object?> overrides) =>
        catalog.effectiveConfig({
              'profile': 'catalog',
              'profile_version': '1.0.0',
              'infrastructure_roles': {
                'queue': {'symbol': 'localItems', ...overrides},
              },
            })['infrastructure_roles']['queue']
            as Map;
    expect(remap({}), {
      'symbol': 'localItems',
      'required_variable_type': 'Set<int>',
    });
    expect(
      remap({'required_variable_type': 'List<int>'})['required_variable_type'],
      'List<int>',
    );
    for (final conflict in <Map<String, Object?>>[
      {
        'required_methods': ['load'],
      },
      {
        'required_static_fields': {'zones': 'int'},
      },
      for (final type in [null, 42, '', ' String', 'String\n'])
        {'required_variable_type': type},
    ]) {
      expect(() => remap(conflict), throwsFormatException);
    }
  });

  test('profile diff reports role changes without disclosing signatures', () {
    install(roleManifest);
    install({
      ...roleManifest,
      'version': '2.0.0',
      'infrastructure_roles': {
        'client': {
          ...catalogRole,
          'required_methods': ['secretMethod'],
        },
      },
    });
    final diff = catalog.diff('catalog', '1.0.0', '2.0.0');
    expect(diff['fields'], {'infrastructure_roles': 'changed'});
    expect((diff['infrastructure_roles'] as Map)['changed'], ['client']);
    expect(jsonEncode(diff), isNot(contains('secretMethod')));
    expect(jsonEncode(diff), isNot(contains('client.dart')));
  });

  test('profile roles reject unsafe or malformed selections at admission and reload', () {
    final marker = 'ghp_${'x' * 36}';
    for (final role in [
      {...catalogRole, 'source': '../outside.dart'},
      {...catalogRole, 'source': 'lib/$marker.dart'},
      {...catalogRole, 'symbol': '_Hidden'},
      {
        ...catalogRole,
        'required_methods': ['read', 'read'],
      },
      for (final fields in [
        {},
        ['zones'],
        {'_zones': 'List<String>'},
        {'bad.name': 'String'},
        {'zones': 42},
        {'zones': ''},
        {'zones': ' String'},
        {'zones': marker},
      ])
        {...catalogRole, 'required_static_fields': fields},
      {...catalogRole, 'library_uri': 'https://example.invalid/client.dart'},
      {...catalogRole, 'library_uri': 'package:demo/%2e%2e/client.dart'},
      {...catalogRole, 'command': 'run'},
    ]) {
      final bytes = jsonEncode({
        ...roleManifest,
        'infrastructure_roles': {'client': role},
      });
      write('incoming.json', bytes);
      write('.devkit/profiles/catalog/1.0.0.json', bytes);
      for (final attempt in [
        () => catalog.importProfile('incoming.json'),
        () => catalog.load('catalog', '1.0.0'),
        () => catalog.bundleManifest(utf8.encode(bytes)),
      ]) {
        expect(
          attempt,
          throwsA(
            isA<FormatException>().having(
              (e) => e.message,
              'message',
              isNot(contains(marker)),
            ),
          ),
        );
      }
    }
    write(
      'unsafe.json',
      jsonEncode({
        ...roleManifest,
        'infrastructure_roots': ['lib'],
      }),
    );
    expect(() => catalog.importProfile('unsafe.json'), throwsFormatException);
  });

  const widgetRoles = {
    'list': {
      'loading': 'busy',
      'empty': 'placeholder',
      'error': 'list_failure',
      'retry': 'try_again',
    },
    'form': {
      'submitting': 'busy',
      'error': 'form_failure',
      'success': 'confirmation',
      'submit': 'send',
    },
  };
  const widgetManifest = {
    'schema_version': 1,
    'id': 'catalog',
    'version': '1.0.0',
    'api_widget_roles': widgetRoles,
    'protected_paths': ['lib/shared'],
  };
  const widgetPin = {'profile': 'catalog', 'profile_version': '1.0.0'};

  test('API widget roles round-trip without granting discovery roots', () {
    install(widgetManifest);
    final exported = catalog
        .exportManifest('catalog', '1.0.0', 'out.json')
        .values
        .single;
    expect(jsonDecode(exported)['api_widget_roles'], widgetRoles);
    expect(catalog.bundleManifest(utf8.encode(exported)).normalized, exported);
    final effective = catalog.effectiveConfig(widgetPin);
    expect(effective['api_widget_roles'], widgetRoles);
    expect(effective, isNot(contains('infrastructure_roots')));
    expect(effective, isNot(contains('infrastructure_roles')));
    expect(
      catalog.effectiveConfig({'profile': 'catalog'}),
      isNot(contains('api_widget_roles')),
    );
  });

  test('API widget roles merge only matching slots on the exact pin', () {
    install(widgetManifest);
    install({
      ...widgetManifest,
      'version': '2.0.0',
      'api_widget_roles': {
        'form': {'submit': 'new_action'},
      },
    });
    const local = {
      'list': {'error': 'local_notice'},
      'form': {'success': 'local_confirmation'},
    };
    const config = {
      'api_widget_roles': local,
      'infrastructure_roots': ['lib/project'],
      'infrastructure_roles': {
        'busy': {'symbol': 'ProjectSpinner'},
      },
      'protected_paths': ['lib/project'],
    };
    expect(catalog.effectiveConfig(config), config);
    final effective = catalog.effectiveConfig({...config, ...widgetPin});
    expect(effective['api_widget_roles'], {
      'list': {...widgetRoles['list']!, 'error': 'local_notice'},
      'form': {...widgetRoles['form']!, 'success': 'local_confirmation'},
    });
    expect(effective['infrastructure_roots'], ['lib/project']);
    expect(effective['infrastructure_roles'], config['infrastructure_roles']);
    expect(effective['protected_paths'], ['lib/shared', 'lib/project']);
    expect(catalog.load('catalog', '1.0.0')['api_widget_roles'], widgetRoles);
    final next = catalog.effectiveConfig({
      ...config,
      ...widgetPin,
      'profile_version': '2.0.0',
    });
    expect(next['api_widget_roles'], {
      'list': local['list'],
      'form': {'submit': 'new_action', 'success': 'local_confirmation'},
    });
  });

  test('API widget roles diff discloses only changed slot names', () {
    install(roleManifest);
    install({
      ...roleManifest,
      'version': '2.0.0',
      'api_widget_roles': {
        'list': {'error': 'private_notice', 'loading': 'private_spinner'},
        'form': {'error': 'private_notice'},
      },
    });
    install({
      ...roleManifest,
      'version': '3.0.0',
      'api_widget_roles': {
        'form': {'error': 'private_other', 'success': 'private_success'},
        'list': {'error': 'private_notice'},
      },
    });
    final added = catalog.diff('catalog', '1.0.0', '2.0.0');
    expect(added['fields'], {'api_widget_roles': 'added'});
    expect((added['api_widget_roles'] as Map)['added'], [
      'form.error',
      'list.error',
      'list.loading',
    ]);
    final diff = catalog.diff('catalog', '2.0.0', '3.0.0');
    expect(diff['fields'], {'api_widget_roles': 'changed'});
    expect(diff['api_widget_roles'], {
      'added': ['form.success'],
      'removed': ['list.loading'],
      'changed': ['form.error'],
    });
    expect(jsonEncode([added, diff]), isNot(contains('private_')));
  });

  test(
    'API widget roles reject unsafe project, import and tampered record data',
    () {
      final marker = 'ghp_${'x' * 36}';
      for (final value in <Object?>[
        null,
        [],
        'private_input',
        {'private_input': {}},
        {'list': null},
        {'form': []},
        {
          'list': {'submit': 'private_input'},
        },
        {
          'form': {'loading': 'private_input'},
        },
        {
          'form': {'private_input': 'send'},
        },
        for (final role in [
          null,
          42,
          false,
          {},
          [],
          '',
          ' ',
          ' busy',
          'busy ',
          'busy\nnow',
          'busy\x00now',
          'busy\x7fnow',
          'busy\u0080now',
          'https://example.invalid/?token=private_input',
          marker,
        ])
          {
            'list': {'loading': role},
          },
      ]) {
        final config = {'api_widget_roles': value};
        final bytes = jsonEncode({...widgetManifest, ...config});
        write('incoming.json', bytes);
        write('.devkit/profiles/catalog/1.0.0.json', bytes);
        for (final attempt in [
          () => catalog.effectiveConfig(config),
          () => catalog.importProfile('incoming.json'),
          () => catalog.bundleManifest(utf8.encode(bytes)),
          () => catalog.load('catalog', '1.0.0'),
          () => catalog.exportManifest('catalog', '1.0.0', 'out.json'),
          () => catalog.effectiveConfig(widgetPin),
        ]) {
          expect(
            attempt,
            throwsA(
              isA<FormatException>().having(
                (e) => e.toString(),
                'diagnostic',
                allOf(
                  isNot(contains(marker)),
                  isNot(contains('private_input')),
                ),
              ),
            ),
          );
        }
      }
    },
  );

  test('plans and records an independently versioned YAML manifest', () {
    final source = write('incoming/profile.yaml', _profileYaml);
    final plan = catalog.importProfile('incoming/profile.yaml');

    expect(plan.keys, ['.devkit/profiles/team-app/1.2.3-rc.1+build.4.json']);
    expect(catalog.list(), isEmpty);
    expect(source.readAsStringSync(), _profileYaml);

    CreateFiles(project).apply(plan);
    expect(catalog.list(), [
      {
        'id': 'team-app',
        'version': '1.2.3-rc.1+build.4',
        'path': '.devkit/profiles/team-app/1.2.3-rc.1+build.4.json',
        'description': 'Team project profile.',
      },
    ]);

    final loaded = catalog.load('team-app', '1.2.3-rc.1+build.4');
    expect(loaded['generators'], contains('receipt'));
    expect(loaded['protected_paths'], ['lib/shared']);
    expect(
      () => CreateFiles(project).apply(plan),
      throwsA(isA<FormatException>()),
    );
  });

  test('diff compares exact versions and omits manifest content', () async {
    install(_manifest);
    install({
      ..._manifest,
      'version': '1.2.4',
      'description': 'private fixture profile detail',
      'generators': {
        'receipt': _generator('lib/revised'),
        'added': _generator('lib/added'),
      },
      'rules': [_manualRule('REVIEW', severity: 'error'), _manualRule('ADDED')],
      'protected_paths': ['lib/next'],
    });
    final config = write(configurationFile, 'invalid YAML: [');
    final output = StringBuffer();
    final errors = StringBuffer();
    final exit = await DevKitCli(stdout: output, stderr: errors).run([
      '--project',
      project.path,
      '--json',
      'profile',
      'diff',
      'app',
      '1.2.3',
      '1.2.4',
    ]);
    expect(exit, 0, reason: errors.toString());
    final report = jsonDecode(output.toString()) as Map;
    expect(report['data'], {
      'id': 'app',
      'before': {'version': '1.2.3', 'path': '.devkit/profiles/app/1.2.3.json'},
      'after': {'version': '1.2.4', 'path': '.devkit/profiles/app/1.2.4.json'},
      'status': 'changed',
      'fields': {
        'description': 'added',
        'generators': 'changed',
        'rules': 'changed',
        'protected_paths': 'changed',
      },
      'generators': {
        'added': ['added'],
        'removed': ['inherited'],
        'changed': ['receipt'],
      },
      'rules': {
        'added': ['ADDED'],
        'removed': ['PROFILE_ONLY'],
        'changed': ['REVIEW'],
      },
    });
    expect(
      output.toString(),
      isNot(contains('private fixture profile detail')),
    );
    expect(output.toString(), isNot(contains('lib/next')));
    expect(config.readAsStringSync(), 'invalid YAML: [');
  });

  test('diff ignores mapping order and rejects mismatched record identity', () {
    install(_manifest);
    install({
      ..._manifest,
      'version': '1.2.4',
      'generators': {
        'inherited': _generator('lib/inherited'),
        'receipt': _generator('lib/profile_templates'),
      },
    });
    expect(catalog.diff('app', '1.2.3', '1.2.4')['status'], 'equivalent');
    write('.devkit/profiles/app/1.2.4.json', jsonEncode(_manifest));
    expect(
      () => catalog.diff('app', '1.2.3', '1.2.4'),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          'Could not compare the exact installed profile records.',
        ),
      ),
    );
  });

  test(
    'previews an exact profile pin and its effective settings without writing',
    () async {
      install(_manifest);
      const initial = '''
schema_version: 1
profile: minimal
protected_paths: [lib/project]
unknown: keep_this_project_field
''';
      final config = write(configurationFile, initial);
      final app = write('lib/project/existing.dart', 'class Existing {}');
      Future<Map> run(List<String> arguments, int expected) async {
        final output = StringBuffer();
        final errors = StringBuffer();
        final code = await DevKitCli(stdout: output, stderr: errors).run([
          '--project',
          project.path,
          '--json',
          'profile',
          'use',
          ...arguments,
        ]);
        expect(code, expected, reason: '$output\n$errors');
        return jsonDecode(output.toString()) as Map;
      }

      final preview =
          (await run(['app', '1.2.3', '--dry-run'], 0))['data'] as Map;
      expect(preview['status'], 'proposed');
      expect(preview['dry_run'], isTrue);
      expect(preview['path'], configurationFile);
      expect(preview['before']['id'], 'minimal');
      expect(preview['before']['protected_paths'], ['lib/project']);
      expect(preview['after'], {
        'id': 'app',
        'version': '1.2.3',
        'generators': ['inherited', 'receipt'],
        'rules': ['REVIEW', 'PROFILE_ONLY'],
        'protected_paths': ['lib/project', 'lib/shared'],
      });
      expect((await run(['app', '1.2.3'], 7))['status'], 'approval_required');
      expect(
        (await run(['app', '1.2.99', '--dry-run'], 2))['status'],
        'invalid_input',
      );
      expect(config.readAsStringSync(), initial);
      expect(app.readAsStringSync(), 'class Existing {}');

      config.writeAsStringSync(initial.replaceFirst('lib/project', '.devkit'));
      final protected = config.readAsStringSync();
      final blocked = await run(['app', '1.2.3', '--dry-run'], 2);
      expect(blocked['message'], contains('protected path'));
      expect(config.readAsStringSync(), protected);

      config.writeAsStringSync(
        'schema_version: 1\nprofile: app\nprofile_version: 1.2.3\n',
      );
      final same = (await run(['app', '1.2.3', '--dry-run'], 0))['data'] as Map;
      expect(same['status'], 'unchanged');
      expect(same['before'], same['after']);
      expect(app.readAsStringSync(), 'class Existing {}');
    },
  );

  test(
    'applies reviewed profile selection with exact digests and private backup',
    () async {
      install(_manifest);
      final original = [
        0xef,
        0xbb,
        0xbf,
        ...utf8.encode(
          '# retained project comment\r\n'
          'schema_version: 1\r\n'
          'profile: minimal # pin annotation\r\n'
          'unknown: {retain: true}\r\n',
        ),
      ];
      final config = write(configurationFile, '')..writeAsBytesSync(original);
      final app = write('lib/existing.dart', 'class Existing {}');
      final record = File(
        project.resolve(catalog.exactRecordPath('app', '1.2.3')),
      );
      final recordBytes = record.readAsBytesSync();

      Future<Map> run(List<String> arguments, int expected) async {
        final output = StringBuffer();
        final errors = StringBuffer();
        final code = await DevKitCli(stdout: output, stderr: errors).run([
          '--project',
          project.path,
          '--json',
          'profile',
          'use',
          'app',
          '1.2.3',
          ...arguments,
        ]);
        expect(code, expected, reason: '$output\n$errors');
        return jsonDecode(output.toString()) as Map;
      }

      final preview = (await run(['--dry-run'], 0))['data'] as Map;
      expect(preview['baseline_sha256'], sha256.convert(original).toString());
      expect(preview['profile_sha256'], sha256.convert(recordBytes).toString());
      final reviewed = [
        '--expect-baseline',
        preview['baseline_sha256'] as String,
        '--expect-candidate',
        preview['candidate_sha256'] as String,
        '--expect-profile',
        preview['profile_sha256'] as String,
      ];
      expect(config.readAsBytesSync(), original);
      expect(
        (await run(reviewed.take(4).toList(), 2))['status'],
        'invalid_input',
      );

      record.writeAsBytesSync([...recordBytes, 10]);
      expect((await run(reviewed, 2))['message'], contains('reviewed digest'));
      expect(config.readAsBytesSync(), original);
      expect(
        Directory(project.resolve('.devkit/config-edits')).existsSync(),
        isFalse,
      );
      record.writeAsBytesSync(recordBytes);

      config.writeAsBytesSync([...original, 13, 10]);
      expect((await run(reviewed, 2))['message'], contains('reviewed digests'));
      expect(
        Directory(project.resolve('.devkit/config-edits')).existsSync(),
        isFalse,
      );
      config.writeAsBytesSync(original);

      final applied = (await run(reviewed, 0))['data'] as Map;
      expect(applied['status'], 'applied');
      expect(applied['candidate_sha256'], preview['candidate_sha256']);
      final bytes = config.readAsBytesSync();
      expect(bytes.take(3), [0xef, 0xbb, 0xbf]);
      expect(sha256.convert(bytes).toString(), preview['candidate_sha256']);
      final text = utf8.decode(bytes);
      expect(text, contains('# retained project comment\r\n'));
      expect(text, contains('# pin annotation\r\n'));
      expect(text, isNot(matches(RegExp(r'(?<!\r)\n'))));
      final selected = project.config();
      expect(selected['profile'], 'app');
      expect(selected['profile_version'], '1.2.3');
      expect(selected['unknown'], {'retain': true});
      expect(
        File(project.resolve(applied['backup'] as String)).readAsBytesSync(),
        original,
      );
      expect(app.readAsStringSync(), 'class Existing {}');
    },
    skip: !ConfigEditWriter.isSupported,
  );

  test(
    'previews only newer installed versions of the active exact profile',
    () async {
      for (final version in ['1.2.2', '1.2.3', '1.2.3+rebuild', '1.2.4']) {
        install({
          ..._manifest,
          'version': version,
          if (version == '1.2.4') 'protected_paths': ['lib/future'],
        });
      }
      const original =
          'schema_version: 1\nprofile: app\nprofile_version: 1.2.3\n';
      final config = write(configurationFile, original);
      Future<Map> run(
        String version,
        int expected, {
        bool dryRun = true,
      }) async {
        final output = StringBuffer();
        final errors = StringBuffer();
        final code = await DevKitCli(stdout: output, stderr: errors).run([
          '--project',
          project.path,
          '--json',
          'profile',
          'update',
          'app',
          version,
          if (dryRun) '--dry-run',
        ]);
        expect(code, expected, reason: '$output\n$errors');
        return jsonDecode(output.toString()) as Map;
      }

      final data = (await run('1.2.4', 0))['data'] as Map;
      expect(data['status'], 'proposed');
      expect(data['after']['version'], '1.2.4');
      expect(data['comparison']['fields'], {'protected_paths': 'changed'});
      expect(
        data['baseline_sha256'],
        sha256.convert(utf8.encode(original)).toString(),
      );
      expect(data['candidate_sha256'], isNot(data['baseline_sha256']));
      expect(
        (await run('1.2.4', 7, dryRun: false))['status'],
        'approval_required',
      );
      for (final version in ['1.2.2', '1.2.3', '1.2.3+rebuild']) {
        expect(
          (await run(version, 2))['message'],
          contains('newer semantic version'),
        );
      }
      expect(config.readAsStringSync(), original);

      config.writeAsStringSync('schema_version: 1\nprofile: app\n');
      expect(
        (await run('1.2.4', 2))['message'],
        contains('active exact pinned profile'),
      );
      expect(config.readAsStringSync(), 'schema_version: 1\nprofile: app\n');
    },
  );

  test(
    'applies an exact reviewed update and rechecks stale active configuration',
    () async {
      install(_manifest);
      install({..._manifest, 'version': '1.2.4'});
      const original =
          'schema_version: 1\nprofile: app # retain\nprofile_version: 1.2.3\n';
      final config = write(configurationFile, original);
      final source = write('lib/fixture.dart', 'class Fixture {}');
      Future<Map> run(List<String> arguments, int expected) async {
        final output = StringBuffer();
        final errors = StringBuffer();
        final code = await DevKitCli(stdout: output, stderr: errors).run([
          '--project',
          project.path,
          '--json',
          'profile',
          'update',
          'app',
          '1.2.4',
          ...arguments,
        ]);
        expect(code, expected, reason: '$output\n$errors');
        return jsonDecode(output.toString()) as Map;
      }

      final review = (await run(['--dry-run'], 0))['data'] as Map;
      final approved = [
        '--expect-baseline',
        review['baseline_sha256'] as String,
        '--expect-candidate',
        review['candidate_sha256'] as String,
        '--expect-profile',
        review['profile_sha256'] as String,
      ];
      config.writeAsStringSync('$original# pending edit\n');
      expect((await run(approved, 2))['message'], contains('reviewed digests'));
      expect(
        Directory(project.resolve('.devkit/config-edits')).existsSync(),
        isFalse,
      );
      config.writeAsStringSync(original);

      final report = (await run(approved, 0))['data'] as Map;
      expect(report['status'], 'applied');
      expect(report['candidate_sha256'], review['candidate_sha256']);
      expect(project.config()['profile_version'], '1.2.4');
      expect(config.readAsStringSync(), contains('profile: app # retain'));
      expect(
        File(project.resolve(report['backup'] as String)).readAsStringSync(),
        original,
      );
      expect(source.readAsStringSync(), 'class Fixture {}');
      expect(
        (await run(approved, 2))['message'],
        contains('newer semantic version'),
      );
    },
    skip: !ConfigEditWriter.isSupported,
  );

  test(
    'validates optional profile Dart SDK constraints as advisory evidence',
    () async {
      install({..._manifest, 'dart_sdk': 'any'});
      install({..._manifest, 'version': '1.2.4', 'dart_sdk': '>=999.0.0'});
      expect(catalog.validate(id: 'app', version: '1.2.3')['dart_sdk'], {
        'status': 'compatible',
        'constraint': 'any',
      });
      expect(catalog.validate(id: 'app', version: '1.2.4')['dart_sdk'], {
        'status': 'incompatible',
        'constraint': '>=999.0.0',
      });
      expect(catalog.diff('app', '1.2.3', '1.2.4')['fields'], {
        'dart_sdk': 'changed',
      });
      expect(
        () => install({
          ..._manifest,
          'version': '1.2.5',
          'dart_sdk': 'invalid_fixture',
        }),
        throwsA(isA<FormatException>()),
      );
      final config = write(
        configurationFile,
        'schema_version: 1\nprofile: app\nprofile_version: 1.2.3\n',
      );
      expect(catalog.validate()['dart_sdk'], {
        'status': 'compatible',
        'constraint': 'any',
      });
      final output = StringBuffer();
      final errors = StringBuffer();
      final exit = await DevKitCli(stdout: output, stderr: errors).run([
        '--project',
        project.path,
        '--json',
        'profile',
        'use',
        'app',
        '1.2.4',
        '--dry-run',
      ]);
      expect(exit, 0, reason: errors.toString());
      final report = jsonDecode(output.toString()) as Map;
      expect(report['data']['dart_sdk'], {
        'status': 'incompatible',
        'constraint': '>=999.0.0',
      });
      expect(config.readAsStringSync(), contains('profile_version: 1.2.3'));
    },
  );

  test(
    'creates an explicit importable manifest with matching dry-run evidence',
    () async {
      const relative = 'profiles/sample.yaml';
      final destination = File(project.resolve(relative));
      final cli = ['profile', 'create', 'sample', '2.1.0', relative];
      Future<Map> run(List<String> args, int expected) async {
        final output = StringBuffer();
        final errors = StringBuffer();
        final code = await DevKitCli(
          stdout: output,
          stderr: errors,
        ).run(['--project', project.path, '--json', ...args]);
        expect(code, expected, reason: '$output\n$errors');
        return jsonDecode(output.toString()) as Map;
      }

      final preview = (await run([...cli, '--dry-run'], 0))['data'] as Map;
      expect(preview['files'], [relative]);
      expect(destination.existsSync(), isFalse);
      final actual = (await run(cli, 0))['data'] as Map;
      final bytes = destination.readAsBytesSync();
      expect(actual['sha256'], preview['sha256']);
      expect(
        (actual['sha256'] as Map)[relative],
        sha256.convert(bytes).toString(),
      );
      expect((jsonDecode(utf8.decode(bytes)) as Map)['id'], 'sample');
      expect(catalog.list(), isEmpty);
      await run(['profile', 'import', relative], 0);
      expect(catalog.load('sample', '2.1.0')['version'], '2.1.0');
      expect(File(project.resolve(configurationFile)).existsSync(), isFalse);

      await run(cli, 2);
      expect(destination.readAsBytesSync(), bytes);
      write(
        configurationFile,
        'schema_version: 1\nprofile: minimal\nprotected_paths: [profiles]\n',
      );
      await run([
        'profile',
        'create',
        'sample',
        '2.2.0',
        'profiles/new.json',
      ], 2);
      expect(File(project.resolve('profiles/new.json')).existsSync(), isFalse);
      await run(['profile', 'create', 'sample', '^2.2.0', 'other.json'], 2);
      await run(['profile', 'create', 'sample', '2.2.0', '../other.json'], 2);
    },
  );

  test(
    'exports an exact profile and imports identical manifest data',
    () async {
      install(_manifest);
      install({
        ..._manifest,
        'version': '1.2.4',
        'description': 'Portable profile fixture.',
        'dart_sdk': '>=3.0.0 <4.0.0',
        'flutter_sdk': '^3.50.0',
      });
      const original = '''
schema_version: 1
profile: app
profile_version: 1.2.3
protected_paths: [locked]
''';
      final config = write(configurationFile, original);
      final selectedRecord = File(
        project.resolve(catalog.exactRecordPath('app', '1.2.4')),
      );
      final selectedBytes = selectedRecord.readAsBytesSync();
      final receiver = Directory(project.resolve('receiver'))..createSync();
      const relative = 'receiver/team.yaml';
      final destination = File(project.resolve(relative));
      const command = ['profile', 'export', 'app', '1.2.4', relative];

      Future<Map<String, dynamic>> run(
        List<String> args,
        int expected, {
        String? projectPath,
      }) async {
        final output = StringBuffer();
        final errors = StringBuffer();
        final code = await DevKitCli(
          stdout: output,
          stderr: errors,
        ).run(['--project', projectPath ?? project.path, '--json', ...args]);
        expect(code, expected, reason: '$output\n$errors');
        return jsonDecode(output.toString()) as Map<String, dynamic>;
      }

      final preview = (await run([...command, '--dry-run'], 0))['data'] as Map;
      expect(preview['files'], [relative]);
      expect(destination.existsSync(), isFalse);
      final actual = (await run(command, 0))['data'] as Map;
      final exportedBytes = destination.readAsBytesSync();
      expect(actual['sha256'], preview['sha256']);
      expect(actual['sha256'], {
        relative: sha256.convert(exportedBytes).toString(),
      });

      await run(
        ['profile', 'import', 'team.yaml'],
        0,
        projectPath: receiver.path,
      );
      final imported = ProfileCatalog(Project.find(path: receiver.path));
      expect(imported.load('app', '1.2.4'), catalog.load('app', '1.2.4'));
      expect(
        File(p.join(receiver.path, configurationFile)).existsSync(),
        isFalse,
      );

      await run(command, 2);
      for (final blocked in ['locked/export.json', 'lib/shared/export.json']) {
        await run([
          'profile',
          'export',
          'app',
          '1.2.4',
          blocked,
          '--dry-run',
        ], 2);
        await run(['profile', 'export', 'app', '1.2.4', blocked], 2);
        expect(File(project.resolve(blocked)).existsSync(), isFalse);
      }
      await run(['profile', 'export', 'app', '1.2.4', '../escape.json'], 2);
      await run(['profile', 'export', 'app', '1.2.4', 'untyped.txt'], 2);
      const catalogOutput = '.DEVKIT/profiles/app/1.2.5.json';
      await run(['profile', 'export', 'app', '1.2.4', catalogOutput], 2);
      expect(File(project.resolve(catalogOutput)).existsSync(), isFalse);
      await run(['profile', 'export', 'app', '^1.2.0', 'missing.json'], 2);
      await run(['profile', 'export', 'app', '1.2.5', 'missing.json'], 2);
      expect(File(project.resolve('missing.json')).existsSync(), isFalse);
      expect(destination.readAsBytesSync(), exportedBytes);
      expect(selectedRecord.readAsBytesSync(), selectedBytes);
      expect(config.readAsStringSync(), original);
    },
  );

  test('leaves unpinned inline config alone even for an installed profile', () {
    install(_manifest);
    final inline = <String, dynamic>{
      'profile': 'app',
      'generators': {'local': _generator('lib/local')},
      'protected_paths': ['lib/project'],
      'future_config': {'project_owned': true},
    };
    final result = catalog.effectiveConfig(inline);

    expect(result, same(inline));
    expect(result['generators'], contains('local'));
    expect(result['generators'], isNot(contains('receipt')));
    expect(result['protected_paths'], ['lib/project']);
  });

  test('merges only an exact pin while preserving project protections', () {
    install(_manifest);
    install({
      ..._manifest,
      'version': '1.2.4',
      'protected_paths': ['lib/other_version'],
    });
    final projectConfig = <String, dynamic>{
      'schema_version': 1,
      'profile': 'app',
      'profile_version': '1.2.3',
      'generators': {
        'receipt': _generator('lib/project_templates'),
        'project_task': _generator('lib/tasks'),
      },
      'rules': [
        _manualRule('REVIEW', severity: 'error'),
        _manualRule('PROJECT'),
      ],
      'protected_paths': ['lib/project'],
      'other': {'source': 'project'},
    };

    final merged = catalog.effectiveConfig(projectConfig);
    final generator = GenerationService(root, merged);
    expect(generator.types, ['inherited', 'project_task', 'receipt']);
    expect(generator.render('receipt', 'invoice').keys, [
      'lib/project_templates/invoice.dart',
    ]);
    expect(merged['rules'], [
      _manualRule('REVIEW', severity: 'error'),
      _manualRule('PROFILE_ONLY'),
      _manualRule('PROJECT'),
    ]);
    expect(merged['protected_paths'], ['lib/shared', 'lib/project']);
    expect(projectConfig['protected_paths'], ['lib/project']);
    expect(merged['other'], {'source': 'project'});
    expect(merged['profile_version'], '1.2.3');

    final writer = CreateFiles(
      project,
      protectedPaths: stringList(merged['protected_paths'], 'protected_paths'),
    );
    for (final path in ['lib/shared/g.dart', 'lib/project/g.dart']) {
      expect(() => writer.preflight([path]), throwsA(isA<FormatException>()));
    }
  });

  test('validates built-in and inline profiles without writing files', () {
    expect(catalog.validate(), {
      'valid': true,
      'id': 'minimal',
      'version': null,
      'source': 'built-in',
    });
    expect(root.listSync(), isEmpty);

    final inline = jsonEncode({
      'schema_version': 1,
      'profile': 'app',
      'generators': {'local': _generator('lib/local')},
    });
    final config = write(configurationFile, inline);

    expect(catalog.validate(), {
      'valid': true,
      'id': 'app',
      'version': null,
      'source': 'project',
    });
    expect(config.readAsStringSync(), inline);
    expect(root.listSync().map((entry) => entry.path), [config.path]);
  });

  test('validates an exact catalog record independently of the active pin', () {
    install(_manifest);
    final config = write(configurationFile, 'schema_version: [');
    const path = '.devkit/profiles/app/1.2.3.json';
    final record = File(project.resolve(path));
    final original = record.readAsStringSync();

    expect(catalog.validate(id: 'app', version: '1.2.3'), {
      'valid': true,
      'id': 'app',
      'version': '1.2.3',
      'source': 'catalog',
    });
    expect(
      catalog.validate,
      throwsA(_formatException(contains(configurationFile))),
    );
    expect(
      () => catalog.validate(id: 'app', version: '2.0.0'),
      throwsA(_formatException(contains('.devkit/profiles/app/2.0.0.json'))),
    );
    for (final validate in [
      () => catalog.validate(id: 'app'),
      () => catalog.validate(version: '1.2.3'),
    ]) {
      expect(
        validate,
        throwsA(_formatException(contains('identifier and an exact version'))),
      );
    }
    expect(config.readAsStringSync(), 'schema_version: [');
    expect(record.readAsStringSync(), original);
  });

  test('validates the active exact pin and its project overrides', () {
    install(_manifest);
    const pin = '''
schema_version: 1
profile: app
profile_version: 1.2.3
''';
    write(configurationFile, pin);

    expect(catalog.validate(), {
      'valid': true,
      'id': 'app',
      'version': '1.2.3',
      'source': 'catalog',
    });

    write(configurationFile, '${pin}generators: {receipt: invalid}');
    expect(
      catalog.validate,
      throwsA(
        _formatException(
          allOf(contains(configurationFile), contains('Generator "receipt"')),
        ),
      ),
    );
  });

  test('rejects missing pins and nonexact versions', () {
    install(_manifest);
    for (final version in [
      null,
      1,
      'missing',
      '1.2',
      '^1.2.3',
      '01.2.3',
      '1.2.03',
      '1.2.3-01',
      '1.2.3+',
      '1.2.3-',
      '1.2.3/../2.0.0',
      '1.2.3 ',
      '2.0.0',
    ]) {
      expect(
        () => catalog.effectiveConfig({
          'profile': 'app',
          'profile_version': version,
        }),
        throwsA(isA<FormatException>()),
        reason: '$version',
      );
    }
  });

  test(
    'rejects changed manifest structure and external template references',
    () {
      for (final addition in <Map<String, Object?>>[
        {'schema_version': 2},
        {'schema_version': 1.0},
        {'id': '../outside'},
        {'id': 'con'},
        {'description': 44},
        {
          'infrastructure_roots': ['custom'],
        },
        {
          'hooks': ['command'],
        },
        {
          'protected_paths': ['../outside'],
        },
        {
          'generators': {
            'external': {
              'template': 'templates/external.dart',
              'naming': '{{name}}.dart',
              'output': 'lib',
            },
          },
        },
        {
          'generators': {'list': _generator('lib')},
        },
        {
          'generators': {
            'external': {
              ..._generator('lib'),
              'hooks': ['command'],
            },
          },
        },
        {
          'rules': [_manualRule('REVIEW'), _manualRule('REVIEW')],
        },
        {
          'rules': [
            {..._manualRule('REVIEW'), 'hook': 'command'},
          ],
        },
        {
          'rules': [
            {
              'id': 'REQUIRE',
              'severity': 'error',
              'enforcement': 'deterministic',
              'validator': 'required_paths',
              'config': {
                'paths': ['lib'],
                'executable': 'command',
              },
            },
          ],
        },
      ]) {
        write('manifest.json', jsonEncode({..._manifest, ...addition}));
        expect(
          () => catalog.importProfile('manifest.json'),
          throwsA(isA<FormatException>()),
          reason: addition.toString(),
        );
      }
      expect(catalog.list(), isEmpty);
    },
  );

  test('rejects mismatched and malformed installed records', () {
    const path = '.devkit/profiles/app/1.2.3.json';
    for (final (invalid, diagnostic) in [
      (jsonEncode({..._manifest, 'id': 'another'}), 'Found another@1.2.3'),
      (jsonEncode({..._manifest, 'version': '2.0.0'}), 'Found app@2.0.0'),
      (jsonEncode({..._manifest, 'schema_version': 2}), 'schema_version: 1'),
      (
        '{"schema_version":1,"id":"app","version":"1.2.0","version":"1.2.3"}',
        'unique keys',
      ),
      (_profileYaml, 'Invalid profile record JSON'),
      ('[{"schema_version":1}]', 'profile JSON object'),
    ]) {
      write(path, invalid);
      expect(
        () => catalog.validate(id: 'app', version: '1.2.3'),
        throwsA(_formatException(allOf(contains(path), contains(diagnostic)))),
      );
      expect(catalog.list, throwsA(isA<FormatException>()));
    }
  });

  test('lists installed versions and profiles in lexical order', () {
    for (final (id, version) in [
      ('other', '1.0.0'),
      ('app', '2.0.0'),
      ('app', '1.0.0'),
    ]) {
      install({..._manifest, 'id': id, 'version': version});
    }

    expect(
      catalog.list().map((entry) => '${entry['id']}@${entry['version']}'),
      ['app@1.0.0', 'app@2.0.0', 'other@1.0.0'],
    );
  });

  test(
    'rejects linked profile sources and linked records',
    () {
      final source = write('real/manifest.json', jsonEncode(_manifest));
      Link(p.join(root.path, 'linked.json')).createSync(source.path);
      final target = File(
        p.join(root.path, '.devkit', 'profiles', 'app', '1.2.3.json'),
      );
      target.parent.createSync(recursive: true);
      Link(target.path).createSync(source.path);

      expect(
        () => catalog.importProfile('linked.json'),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => catalog.load('app', '1.2.3'),
        throwsA(isA<FormatException>()),
      );
      expect(catalog.list, throwsA(isA<FormatException>()));
    },
    skip: Platform.isWindows
        ? 'Windows link creation needs a developer-mode or privileged runner.'
        : false,
  );
}

Matcher _formatException(Matcher message) =>
    isA<FormatException>().having((error) => error.message, 'message', message);

const _profileYaml = '''
schema_version: 1
id: team-app
version: 1.2.3-rc.1+build.4
description: Team project profile.
generators:
  receipt:
    content: 'class {{class_name}}Receipt {}'
    output: 'lib/receipts'
    naming: '{{name}}_receipt.dart'
rules:
  - id: REVIEW
    severity: warning
    enforcement: manual
protected_paths:
  - lib/shared
''';

final _manifest = <String, Object?>{
  'schema_version': 1,
  'id': 'app',
  'version': '1.2.3',
  'generators': {
    'receipt': _generator('lib/profile_templates'),
    'inherited': _generator('lib/inherited'),
  },
  'rules': [_manualRule('REVIEW'), _manualRule('PROFILE_ONLY')],
  'protected_paths': ['lib/shared'],
};

Map<String, Object?> _generator(String path) => {
  'content': 'class {{class_name}} {}',
  'output': path,
  'naming': '{{name}}.dart',
};

Map<String, Object?> _manualRule(String id, {String severity = 'warning'}) => {
  'id': id,
  'severity': severity,
  'enforcement': 'manual',
};
