import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/changes.dart';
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
    for (final invalid in [
      jsonEncode({..._manifest, 'id': 'another'}),
      jsonEncode({..._manifest, 'version': '2.0.0'}),
      '{"schema_version":1,"id":"app","version":"1.2.0","version":"1.2.3"}',
      _profileYaml,
      '[{"schema_version":1}]',
    ]) {
      write(path, invalid);
      expect(
        () => catalog.load('app', '1.2.3'),
        throwsA(isA<FormatException>()),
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
