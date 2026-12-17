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

  Matcher formatMessage(String message) => throwsA(
    isA<FormatException>().having(
      (error) => error.message,
      'message',
      contains(message),
    ),
  );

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

  test(
    'reports file metadata for an exact skill without reading support files',
    () async {
      const base = 'team/write-feature';
      write('$base/SKILL.md', manifest);
      write('$base/references/z.md', 'private reference body');
      write('$base/references/a/details.md').writeAsBytesSync([255]);
      write('$base/assets/icon.bin').writeAsBytesSync([0, 28, 254]);
      write('$base/examples/example.yaml', 'private example body');
      write('$base/scripts/prepare.sh', 'touch executed');
      write('$base/unmounted/ignored.md');
      final guidance = GuidanceService(root, {
        'skills': [base],
      });
      final data = await guidance.inspectSkillResources('write-feature');
      expect(data['resources'], {
        'status': 'complete',
        'files': [
          {'kind': 'asset', 'path': 'assets/icon.bin'},
          {'kind': 'example', 'path': 'examples/example.yaml'},
          {'kind': 'reference', 'path': 'references/a/details.md'},
          {'kind': 'reference', 'path': 'references/z.md'},
          {'kind': 'script', 'path': 'scripts/prepare.sh'},
        ],
        'skipped': {},
      });
      expect(
        guidance.inspectSkill('write-feature').containsKey('resources'),
        isFalse,
      );
      expect(jsonEncode(data), isNot(contains('private reference body')));
      expect(File(p.join(root.path, 'executed')).existsSync(), isFalse);
    },
  );

  test(
    'limits depth and withholds arbitrary subsets on entry overflow',
    () async {
      const base = 'skills/write-feature';
      write('$base/SKILL.md', manifest);
      write('$base/references/near.md');
      final deep = List.filled(8, 'level').join('/');
      write('$base/references/$deep/deep.md');
      final guidance = GuidanceService(root, {});
      final bounded = await guidance.inspectSkillResources('write-feature');
      expect(bounded['resources'], {
        'status': 'partial',
        'files': [
          {'kind': 'reference', 'path': 'references/near.md'},
        ],
        'skipped': {'depth_limit': 1},
      });
      for (var i = 0; i < 513; i++) {
        write('$base/assets/item-$i');
      }
      final overflow = await guidance.inspectSkillResources('write-feature');
      expect(overflow['resources'], {
        'status': 'partial',
        'files': [],
        'skipped': {'entry_limit': 1},
      });
    },
  );

  test(
    'does not list links, hidden files or ambiguous portable paths',
    () async {
      const base = 'skills/write-feature';
      write('$base/SKILL.md', manifest);
      final outside = write('unselected/private-name.md');
      final hidden = write('$base/references/.private-file');
      final safe = write('$base/references/public.md');
      write('$base/references/bad\u202ename.md');
      Link(p.join(hidden.parent.path, 'linked.md')).createSync(outside.path);
      Link(p.join(root.path, base, 'assets')).createSync(outside.parent.path);
      final data = await GuidanceService(
        root,
        {},
      ).inspectSkillResources('write-feature');
      expect(data['resources'], {
        'status': 'partial',
        'files': [
          {'kind': 'reference', 'path': 'references/public.md'},
        ],
        'skipped': {'hidden_path': 1, 'invalid_path': 1, 'symbolic_link': 2},
      });
      expect(jsonEncode(data), isNot(contains('private-name.md')));
      expect(safe.existsSync(), isTrue);
    },
    skip: Platform.isWindows
        ? 'Symbolic links require extra permissions on Windows.'
        : false,
  );

  test(
    'compares instruction bytes separately from manifest formatting',
    () async {
      const old = 'archive/old/write-feature';
      const next = 'archive/new/write-feature';
      write('$old/SKILL.md', manifest);
      write(
        '$next/SKILL.md',
        manifest.replaceFirst('metadata:', '# YAML comment\nmetadata:'),
      );
      final oldResource = write('$old/assets/binary.dat')
        ..writeAsBytesSync([0, 255, 254]);
      final nextResource = write('$next/assets/binary.dat')
        ..writeAsBytesSync([0, 255, 254]);
      final guidance = GuidanceService(root, {});
      final equivalent = await guidance.diffSkills(old, next);
      expect(equivalent['status'], 'complete');
      expect(equivalent['metadata_changed_fields'], isEmpty);
      expect(equivalent['instructions'], 'unchanged');
      expect((equivalent['resources'] as Map)['changed'], isEmpty);

      nextResource.writeAsBytesSync([1, 255, 254]);
      final revised = await guidance.diffSkills('$old/SKILL.md', next);
      expect((revised['resources'] as Map)['changed'], ['assets/binary.dat']);
      expect(oldResource.readAsBytesSync(), [0, 255, 254]);
    },
  );

  test(
    'reports oversized instruction and resource contents as unverified',
    () async {
      const old = 'archive/old/write-feature';
      const next = 'archive/new/write-feature';
      write('$old/SKILL.md', manifest);
      write('$next/SKILL.md', manifest + ('x' * (1024 * 1024)));
      write('$old/assets/large.bin');
      write('$next/assets/large.bin')
          .writeAsBytesSync(List.filled(1024 * 1024 + 1, 255));
      final guidance = GuidanceService(root, {});
      final diff = await guidance.diffSkills(old, next);
      expect(diff['status'], 'partial');
      expect(diff['instructions'], 'unverified');
      expect((diff['resources'] as Map)['unverified'], ['assets/large.bin']);
      expect((diff['resources'] as Map)['changed'], isEmpty);
      await expectLater(
        guidance.diffSkills('../old', next),
        throwsFormatException,
      );
    },
  );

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

  test(
    'bounds managed catalog enumeration without an order-dependent subset',
    () async {
      final guidance = GuidanceService(root, {});
      expect(await guidance.listManagedSkills(), {
        'status': 'complete',
        'skills': [],
        'skipped': {},
      });
      for (var version = 0; version < 1025; version++) {
        Directory(
          p.join(root.path, '.devkit', 'skill-versions', '1.0.$version'),
        ).createSync(recursive: true);
      }
      expect(await guidance.listManagedSkills(), {
        'status': 'partial',
        'skills': [],
        'skipped': {'entry_limit': 1},
      });
    },
  );

  test(
    'leaves a linked managed catalog unresolved',
    () async {
      final outside = write('other/1.0.0/write-feature/SKILL.md', manifest);
      Directory(p.join(root.path, '.devkit')).createSync();
      Link(p.join(root.path, '.devkit', 'skill-versions'))
          .createSync(p.join(root.path, 'other'));
      final guidance = GuidanceService(root, {});
      expect(await guidance.listManagedSkills(), {
        'status': 'partial',
        'skills': [],
        'skipped': {'blocked_catalog_path': 1},
      });
      expect(outside.readAsStringSync(), manifest);
    },
    skip: Platform.isWindows ? 'Symbolic links can require elevation.' : false,
  );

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

  test('inspects and validates exact skills from the existing inventory', () {
    write('team/write-feature/SKILL.md', manifest);
    write('team/write-feature/scripts/example.sh', 'touch executed');
    write('team/write-feature/references/private.md', 'reference contents');
    write('skills/ignored/SKILL.md', manifest);
    final guidance = GuidanceService(root, {
      'skills': ['team/write-feature', 'team/write-feature/SKILL.md'],
    });

    final inspected = guidance.inspectSkill('write-feature');
    expect(inspected, guidance.listSkills().single);
    expect(guidance.validateSkills(), [inspected]);
    expect(guidance.validateSkills('write-feature'), [inspected]);
    expect(
      jsonEncode(inspected),
      allOf(
        isNot(contains('Run the local example')),
        isNot(contains('reference contents')),
      ),
    );
    expect(File(p.join(root.path, 'executed')).existsSync(), isFalse);
    expect(
      () => guidance.inspectSkill('write'),
      formatMessage('Unknown skill "write"'),
    );
    expect(
      () => guidance.inspectSkill('ignored'),
      formatMessage('Unknown skill "ignored"'),
    );
    expect(
      () => guidance.inspectSkill('../write-feature'),
      formatMessage('Supply a skill name'),
    );
  });

  test('validates the selected skill and detects duplicate exact names', () {
    final valid = write('skills/write-feature/SKILL.md', manifest);
    write('.devkit/skills/other/SKILL.md', 'unrelated bad manifest');
    final guidance = GuidanceService(root, {});

    expect(guidance.inspectSkill('write-feature')['name'], 'write-feature');
    expect(guidance.validateSkills('write-feature'), hasLength(1));
    expect(
      guidance.validateSkills,
      formatMessage('.devkit/skills/other/SKILL.md'),
    );

    valid.writeAsStringSync(manifest.replaceFirst('write-feature', 'renamed'));
    expect(
      () => guidance.validateSkills('write-feature'),
      formatMessage(
        'name in skills/write-feature/SKILL.md must match its directory',
      ),
    );

    valid.writeAsStringSync(manifest);
    write('.devkit/skills/write-feature/SKILL.md', manifest);
    expect(
      () => guidance.inspectSkill('write-feature'),
      formatMessage('Duplicate skill "write-feature"'),
    );
  });

  test('reports a configured skill whose manifest is missing', () {
    write('team/write-feature/SKILL.md', manifest);
    final guidance = GuidanceService(root, {
      'skills': ['team/write-feature', 'team/missing'],
    });

    expect(guidance.inspectSkill('write-feature')['name'], 'write-feature');
    expect(
      () => guidance.validateSkills('missing'),
      formatMessage('Missing regular skill manifest at team/missing/SKILL.md'),
    );
    expect(guidance.validateSkills, formatMessage('team/missing/SKILL.md'));
  });

  test('points validation errors at the malformed manifest', () {
    final file = write(
      'skills/write-feature/SKILL.md',
      '---\nname: write-feature\ndescription: @invalid\n---\n',
    );
    final guidance = GuidanceService(root, {});

    expect(
      () => guidance.validateSkills('write-feature'),
      formatMessage('Invalid YAML in skills/write-feature/SKILL.md at line 3'),
    );
    file.writeAsStringSync(
      '---\nname: write-feature\ndescription: !!private-marker example\n---\n',
    );
    expect(
      () => guidance.validateSkills('write-feature'),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          allOf(contains('at line 3'), isNot(contains('private-marker'))),
        ),
      ),
    );
    file.writeAsBytesSync([255]);
    expect(
      () => guidance.validateSkills('write-feature'),
      formatMessage('skills/write-feature/SKILL.md must use UTF-8'),
    );
  });

  test('reads a split closing delimiter and skips a large invalid body', () {
    const opening =
        '\uFEFF---\r\nname: write-feature\r\ndescription: Example.\r\n#';
    final padding = 'x' * (4095 - utf8.encode(opening).length - 2);
    final file = write(
      'skills/write-feature/SKILL.md',
      '$opening$padding\r\n---\r\n',
    );
    file.writeAsBytesSync(List.filled(300 * 1024, 255), mode: FileMode.append);

    final guidance = GuidanceService(root, {});
    expect(guidance.listSkills().single['description'], 'Example.');
    expect(guidance.inspectSkill('write-feature')['name'], 'write-feature');
    expect(guidance.validateSkills('write-feature'), hasLength(1));
  });

  test('rejects metadata beyond the 256 KiB front matter limit', () {
    final file = write(
      'skills/write-feature/SKILL.md',
      '---\nname: write-feature\ndescription: Example.\n'
          'metadata:\n  value: ${'a' * (256 * 1024)}\n---\n',
    );
    final guidance = GuidanceService(root, {});

    expect(
      () => guidance.validateSkills('write-feature'),
      formatMessage(
        'YAML front matter in skills/write-feature/SKILL.md exceeds 256 KiB',
      ),
    );
    file.writeAsStringSync('---\nname: write-feature\ndescription: Example.\n');
    expect(
      () => guidance.validateSkills('write-feature'),
      formatMessage(
        'Missing YAML front matter in skills/write-feature/SKILL.md',
      ),
    );
  });

  test('accepts a closing delimiter at EOF after CR line endings', () {
    write(
      'skills/write-feature/SKILL.md',
      '---\rname: write-feature\rdescription: Example.\r---',
    );

    expect(
      GuidanceService(root, {}).listSkills().single['description'],
      'Example.',
    );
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

  test('inspects only an exact rule definition and does not evaluate it', () {
    final rule = deterministic(
      'PATH-001',
      'required_paths',
      {
        'paths': ['lib/missing.dart'],
        'unused': 'unrelated value',
      },
      scope: ['lib/**'],
    );
    final guidance = GuidanceService(root, {
      'rules': [rule, deterministic('UNRELATED', 'unrecognized', {})],
    });

    expect(guidance.inspectRule('PATH-001'), {
      'id': 'PATH-001',
      'severity': 'error',
      'enforcement': 'deterministic',
      'scope': ['lib/**'],
      'validator': 'required_paths',
      'config': {
        'paths': ['lib/missing.dart'],
      },
    });
    expect(
      () => guidance.inspectRule('PATH'),
      formatMessage('Unknown rule "PATH"'),
    );
    expect(
      () => guidance.inspectRule('path-001'),
      formatMessage('Unknown rule "path-001"'),
    );
    expect(
      () => guidance.inspectRule('UNRELATED'),
      formatMessage('Unsupported deterministic validator'),
    );
    expect(guidance.listRules, throwsFormatException);
    final duplicates = GuidanceService(root, {
      'rules': [rule, rule],
    });
    expect(
      () => duplicates.inspectRule('PATH-001'),
      formatMessage('Duplicate rule identifier PATH-001'),
    );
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
      final outsideManifest = File(p.join(outside.path, 'SKILL.md'))
        ..writeAsStringSync(
          manifest.replaceFirst('name: write-feature', 'name: external'),
        );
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
        () => guidance.inspectSkill('external'),
        formatMessage('Unknown skill "external"'),
      );
      final configuredLink = GuidanceService(root, {
        'skills': ['skills/external'],
      });
      expect(
        () => configuredLink.validateSkills('external'),
        formatMessage(
          'Missing regular skill manifest at skills/external/SKILL.md',
        ),
      );
      expect(configuredLink.listSkills, throwsFormatException);
      expect(guidance.validate().map((finding) => finding['status']), [
        'failed',
        'failed',
      ]);

      Directory(p.join(root.path, '.devkit', 'skills', 'external'))
          .createSync(recursive: true);
      Link(p.join(root.path, '.devkit', 'skills', 'external', 'SKILL.md'))
          .createSync(outsideManifest.path);
      expect(
        () => guidance.inspectSkill('external'),
        formatMessage('Unknown skill "external"'),
      );
    },
    skip: Platform.isWindows
        ? 'Creating symlinks may require elevation.'
        : false,
  );
}
