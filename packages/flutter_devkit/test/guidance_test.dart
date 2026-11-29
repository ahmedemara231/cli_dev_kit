import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/guidance.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;

  setUp(() => root = Directory.systemTemp.createTempSync('devkit-guidance-'));
  tearDown(() => root.deleteSync(recursive: true));

  File write(String path, [String contents = '']) {
    return File(p.joinAll([root.path, ...path.split('/')]))
      ..createSync(recursive: true)
      ..writeAsStringSync(contents);
  }

  const manifest = '''
---
name: write-feature
description: Write a feature within the approved project scope.
metadata:
  version: '1.0.0'
---
# Instructions

Run the local example script.
''';

  Map<String, Object?> deterministic(
    String id,
    String validator,
    Map<String, Object?> config, {
    List<String>? scope,
    List<String>? exceptions,
  }) => {
    'id': id,
    'severity': 'error',
    'enforcement': 'deterministic',
    'validator': validator,
    'config': config,
    if (scope != null) 'scope': scope,
    if (exceptions != null) 'exceptions': exceptions,
  };

  test('inventories only manifest metadata in known skill roots', () {
    write(
      'skills/write-feature/SKILL.md',
      '\uFEFF${manifest.replaceAll('\n', '\r\n')}',
    );
    write('skills/write-feature/scripts/example.sh', 'touch executed');
    write('unrelated/other-skill/SKILL.md', 'invalid manifest');
    write('skills/group/nested/SKILL.md', 'invalid manifest');

    final listed = GuidanceService(root, {}).listSkills();

    expect(listed, [
      {
        'name': 'write-feature',
        'description': 'Write a feature within the approved project scope.',
        'path': 'skills/write-feature/SKILL.md',
        'metadata': {'version': '1.0.0'},
      },
    ]);
    expect(jsonEncode(listed), isNot(contains('Run the local example script')));
    expect(File(p.join(root.path, 'executed')).existsSync(), isFalse);
  });

  test('explicit manifests can be outside the conventional roots', () {
    write('team/write-feature/SKILL.md', manifest);
    write('skills/ignore/SKILL.md', 'invalid manifest');

    final guidance = GuidanceService(root, {
      'skills': ['team/write-feature', 'team/write-feature/SKILL.md'],
    });

    expect(guidance.listSkills().single['path'], 'team/write-feature/SKILL.md');
  });

  test('reads Unicode skill names and checks compatibility length', () {
    final skill = write(
      'skills/ترجمة/SKILL.md',
      manifest.replaceFirst('name: write-feature', 'name: ترجمة'),
    );
    final guidance = GuidanceService(root, {});
    expect(guidance.listSkills().single['name'], 'ترجمة');

    skill.writeAsStringSync(
      skill.readAsStringSync().replaceFirst(
        'metadata:',
        'compatibility: ${'x' * 501}\nmetadata:',
      ),
    );
    expect(guidance.listSkills, throwsFormatException);
  });

  test('detects manifest errors and duplicate skill names', () {
    write('skills/write-feature/SKILL.md', manifest);
    final duplicate = write('.devkit/skills/write-feature/SKILL.md', manifest);
    final guidance = GuidanceService(root, {});

    expect(
      guidance.listSkills,
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains('Duplicate skill'),
        ),
      ),
    );

    duplicate.writeAsStringSync('---\n{}\n---\n');
    expect(guidance.listSkills, throwsFormatException);
    duplicate.writeAsStringSync('');
    expect(guidance.listSkills, throwsFormatException);
  });

  test('checks template names inside scope and honors exceptions', () {
    write('lib/screens/feature_sign_in_screen.dart');
    write('lib/screens/LegacyScreen.dart');
    write('lib/screens/sub/Misnamed.dart');
    write('lib/Core.dart');
    final guidance = GuidanceService(root, {
      'rules': [
        deterministic(
          'SCREEN-001',
          'file_name_pattern',
          {'target': 'screen', 'pattern': 'feature_{name}_screen.dart'},
          scope: ['lib/screens/**/*.dart'],
          exceptions: ['lib/screens/LegacyScreen.dart'],
        ),
      ],
    });

    expect(guidance.listRules().single['validator'], 'file_name_pattern');
    expect(guidance.validate(), [
      {
        'id': 'SCREEN-001',
        'severity': 'error',
        'status': 'failed',
        'evidence': 'File name does not match the rule.',
        'path': 'lib/screens/sub/Misnamed.dart',
      },
    ]);
    File(p.join(root.path, 'lib/screens/sub/Misnamed.dart')).deleteSync();
    expect(guidance.validate().single['status'], 'passed');
  });

  test('anchors regex checks and handles alternative names', () {
    write('lib/example.dart');
    final guidance = GuidanceService(root, {
      'rules': [
        deterministic('NAME-001', 'file_name_pattern', {
          'regex': r'ex|example\.dart',
        }),
      ],
    });
    expect(guidance.validate().single['status'], 'passed');

    write('lib/example.dart.backup.dart');
    expect(guidance.validate().single['path'], 'lib/example.dart.backup.dart');
  });

  test('checks both missing required paths and present forbidden paths', () {
    write('pubspec.yaml');
    write('lib/generated/sample.dart');
    final guidance = GuidanceService(root, {
      'rules': [
        deterministic('PATH-001', 'required_paths', {
          'paths': ['pubspec.yaml', 'lib/**/missing.dart'],
        }),
        deterministic('PATH-002', 'forbidden_paths', {
          'paths': ['lib/generated/*.dart'],
        }),
      ],
    });

    final findings = guidance.validate();
    expect(findings.map((finding) => finding['status']), ['failed', 'failed']);
    expect(findings.map((finding) => finding['path']), [
      'lib/**/missing.dart',
      'lib/generated/sample.dart',
    ]);
  });

  test('returns pending for empty scopes and unresolved evidence', () {
    final guidance = GuidanceService(root, {
      'rules': [
        deterministic('NAME-001', 'file_name_pattern', {'regex': 'valid'}),
        deterministic('CORE-001', 'protected_paths', {
          'paths': ['lib/core/**'],
        }),
        for (final enforcement in ['semantic', 'behavioral', 'manual'])
          {'id': enforcement, 'enforcement': enforcement, 'severity': 'error'},
      ],
    });

    expect(
      guidance.validate().map((finding) => finding['status']),
      List.filled(5, 'pending'),
    );
  });

  test('rejects duplicate IDs, unknown validators and unsafe selectors', () {
    const unknown = 'unrecognized';
    final base = deterministic('NAME-001', 'file_name_pattern', {'regex': 'a'});
    for (final entries in [
      [base, base],
      [deterministic('NAME-001', unknown, {})],
      [
        deterministic('NAME-001', 'file_name_pattern', {'regex': '('}),
      ],
      [
        deterministic('PATH-001', 'required_paths', {
          'paths': ['../secret'],
        }),
      ],
      [
        deterministic('PATH-001', 'required_paths', {
          'paths': ['lib/.. /secret'],
        }),
      ],
      [
        deterministic('PATH-001', 'forbidden_paths', {
          'paths': ['**/*.dart'],
        }),
      ],
    ]) {
      expect(
        GuidanceService(root, {'rules': entries}).listRules,
        throwsFormatException,
      );
    }
    for (final path in ['../outside/feature', '/absolute', r'C:\external']) {
      expect(
        GuidanceService(root, {
          'skills': [path],
        }).listSkills,
        throwsFormatException,
      );
    }
  });

  test(
    'does not inspect files outside a symlinked manifest or source directory',
    () {
      final outside = Directory.systemTemp.createTempSync('devkit-external-');
      addTearDown(() => outside.deleteSync(recursive: true));
      File(p.join(outside.path, 'SKILL.md')).writeAsStringSync('invalid');
      File(p.join(outside.path, 'sample.dart')).createSync();
      Directory(p.join(root.path, 'skills')).createSync();
      Link(p.join(root.path, 'skills', 'external')).createSync(outside.path);
      Directory(p.join(root.path, 'lib')).createSync();
      Link(p.join(root.path, 'lib', 'external')).createSync(outside.path);

      final guidance = GuidanceService(root, {
        'rules': [
          deterministic('PATH-001', 'required_paths', {
            'paths': ['lib/external/sample.dart', 'lib/**/sample.dart'],
          }),
        ],
      });
      expect(guidance.listSkills(), isEmpty);
      expect(
        GuidanceService(root, {
          'skills': ['skills/external'],
        }).listSkills,
        throwsFormatException,
      );
      expect(guidance.validate().map((finding) => finding['status']), [
        'failed',
        'failed',
      ]);
    },
    skip: Platform.isWindows
        ? 'Creating symlinks may require elevation.'
        : false,
  );
}
