import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;

  setUp(
    () => root = Directory.systemTemp.createTempSync('devkit feature spec '),
  );
  tearDown(() => root.deleteSync(recursive: true));

  File write(String relative, String content) {
    final file = File(p.joinAll([root.path, ...relative.split('/')]));
    file.parent.createSync(recursive: true);
    return file..writeAsStringSync(content);
  }

  Map<String, String> snapshot() => {
    for (final entry in root.listSync(recursive: true, followLinks: false))
      p.relative(entry.path, from: root.path): switch (entry) {
        File() => base64Encode(entry.readAsBytesSync()),
        Directory() => 'directory',
        Link() => entry.targetSync(),
        _ => throw StateError('Unexpected fixture entry type.'),
      },
  };

  Future<Map<String, dynamic>> cli(List<String> args, int expected) async {
    final output = StringBuffer();
    final errors = StringBuffer();
    final code = await DevKitCli(
      stdout: output,
      stderr: errors,
    ).run(['--project', root.path, '--json', '--offline', '--no-ai', ...args]);
    final result = jsonDecode(output.toString()) as Map<String, dynamic>;
    expect(errors.toString(), isEmpty);
    expect(code, expected, reason: result.toString());
    expect(result['exit_code'], expected);
    return result;
  }

  Future<Map<String, dynamic>> run(List<String> args, int expected) =>
      cli(['feature', 'spec', 'validate', ...args], expected);

  test(
    'make treats the second positional as a literal generator name',
    () async {
      write('devkit.yaml', '''
schema_version: 1
profile: minimal
generators:
  read:
    output: '{{feature_path}}/queries'
    naming: '{{name}}_read.dart'
    content: 'class {{class_name}}Read {}'
''');
      final before = snapshot();
      final list = await cli(['make', 'list'], 0);
      expect(list['data']['types'], containsAll(['read', 'model']));
      for (final invalid in [
        ['make', 'list', 'feature'],
        ['make', 'read'],
        ['make', 'read', 'feature', 'properties'],
        ['make', 'read', '--spec', 'draft.yaml'],
        [
          'make',
          'read',
          'feature',
          '--var',
          'name=wrong',
          '--var',
          'name=replaced',
        ],
      ]) {
        await cli(invalid, 2);
        expect(snapshot(), before);
      }
      for (final (type, name, output) in [
        ('read', 'feature', 'lib/features/feature/queries/feature_read.dart'),
        (
          'read',
          'properties',
          'lib/features/properties/queries/properties_read.dart',
        ),
        ('read', 'list', 'lib/features/list/queries/list_read.dart'),
        ('model', 'user', 'lib/model/user_model.dart'),
      ]) {
        final command = ['make', type, name];
        final original = snapshot();
        final preview = await cli([...command, '--dry-run'], 0);
        expect(preview['data']['files'], [output]);
        expect(snapshot(), original);
        final actual = await cli(command, 0);
        expect(actual['data']['sha256'], preview['data']['sha256']);
        final generated = snapshot();
        await cli(command, 2);
        expect(snapshot(), generated);
      }
    },
  );

  test(
    'reserves list as a command and refuses repeat spec selectors',
    () async {
      write('devkit.yaml', '''
schema_version: 1
profile: minimal
generators:
  list:
    output: lib
    naming: '{{name}}.dart'
    content: 'class {{class_name}}List {}'
''');
      final original = snapshot();
      await cli(['make', 'list'], 2);
      await cli(['make', 'list', 'book'], 2);
      expect(snapshot(), original);
      write('devkit.yaml', 'schema_version: 1\nprofile: minimal\n');
      write(
        'pubspec.yaml',
        'name: demo\ndependencies: {flutter: {sdk: flutter}}\n',
      );
      write('draft,one.yaml', _v5Spec('books', 'business_rules: null\n'));
      write('draft.yaml', _v5Spec('catalog', 'business_rules: null\n'));
      final before = snapshot();
      for (final options in [
        ['--spec=draft.yaml', '--spec', 'draft,one.yaml'],
        ['--spec', 'draft.yaml', '--spec=draft.yaml'],
        ['--spec=', '--spec=draft.yaml'],
      ]) {
        await cli(['make', 'feature', ...options, '--journal'], 2);
        expect(snapshot(), before);
      }
      final valid = await cli([
        'make',
        'feature',
        '--spec=draft,one.yaml',
        '--dry-run',
      ], 0);
      expect(valid['data']['files'], ['lib/features/books/books_screen.dart']);
      expect(snapshot(), before);
    },
  );

  test(
    'makes a guarded feature scaffold from an exact validated draft',
    () async {
      await cli(['init'], 0);
      const path = 'draft space/inventory.yaml';
      final draftText = _v5Spec('inventory', '''
business_rules:
  - {id: stock_review, requirement: Withheld_business_marker.}
''').replaceFirst('profile: null', 'profile: minimal');
      final draft = write(path, '# Exact active draft bytes.\n$draftText');
      final draftBytes = draft.readAsBytesSync();
      const make = ['make', 'feature', '--spec', path, '--journal'];
      final unsupported = snapshot();
      await cli(make, 2);
      expect(snapshot(), unsupported);

      write(
        'pubspec.yaml',
        'name: fixture\ndependencies:\n  flutter:\n    sdk: flutter\n',
      );
      write(
        'draft space/mismatch.yaml',
        draftText.replaceFirst('profile: minimal', 'profile: other'),
      );
      write(
        'draft space/version.yaml',
        draftText.replaceFirst(
          'profile_version: null',
          'profile_version: 1.2.3',
        ),
      );
      write(
        'draft space/invalid.yaml',
        draftText.replaceFirst('schema_version: 5', 'schema_version: 13'),
      );
      final before = snapshot();
      for (final source in [
        'mismatch.yaml',
        'version.yaml',
        'invalid.yaml',
        'missing.yaml',
      ]) {
        await cli(['make', 'feature', '--spec', 'draft space/$source'], 2);
      }
      await cli(['make', 'model', '--spec', path], 2);
      await cli(['make', 'feature', 'different_name', '--spec', path], 2);
      expect(snapshot(), before);

      const output = 'lib/features/inventory/inventory_screen.dart';
      final direct =
          (await cli(['make', 'feature', 'inventory', '--dry-run'], 0))['data']
              as Map;
      final validation = (await run([path], 0))['data'] as Map;
      final planned = (await cli([...make, '--dry-run'], 0))['data'] as Map;
      final digest = planned['plan_sha256'] as String;
      expect(digest, matches(RegExp(r'^[0-9a-f]{64}$')));
      expect(digest, isNot(direct['plan_sha256']));
      expect(planned, {
        ...direct,
        'plan_sha256': digest,
        'feature_specification': {
          ...validation,
          'path': path,
          'sha256': sha256.convert(draftBytes).toString(),
        },
        'generation_scope': 'scaffold',
        'verification': 'pending',
      });
      expect(planned['files'], [output]);
      expect(
        jsonEncode(planned),
        isNot(matches('Withheld_business_marker|First_requirement_marker')),
      );
      expect(snapshot(), before);

      final reviewed = [...make, '--expect-plan', digest];
      draft.writeAsStringSync(draftText);
      final changed = snapshot();
      final rechecked = (await cli([...make, '--dry-run'], 0))['data'];
      expect(rechecked['sha256'], planned['sha256']);
      expect(rechecked['plan_sha256'], isNot(digest));
      await cli(reviewed, 2);
      expect(snapshot(), changed);
      draft.writeAsBytesSync(draftBytes);
      final written = (await cli(reviewed, 0))['data'] as Map;
      final target = File(p.joinAll([root.path, ...output.split('/')]));
      final bytes = target.readAsBytesSync();
      final transaction = written['transaction_id'] as String;
      expect(written, {
        ...planned,
        'dry_run': false,
        'transaction_id': transaction,
      });
      expect(written['sha256'], {output: sha256.convert(bytes).toString()});
      expect(utf8.decode(bytes), contains('class InventoryScreen'));
      expect(
        utf8.decode(bytes),
        isNot(matches('Withheld_business_marker|First_requirement_marker')),
      );
      final journal = (await cli([
        'transaction',
        'inspect',
        transaction,
      ], 0))['data'];
      expect(journal['status'], 'complete');
      expect(journal['paths'].single['path'], output);
      expect(draft.readAsBytesSync(), draftBytes);
      expect((await cli(['feature', 'list'], 0))['data']['features'], isEmpty);
      final after = snapshot();
      await cli(make, 2);
      expect(snapshot(), after);
    },
  );

  test(
    'validates an explicit draft without initializing or importing it',
    () async {
      write('draft space/inventory.yaml', _spec);
      final before = snapshot();

      final result = await run(['draft space/inventory.yaml'], 0);
      expect(result['data'], {..._summary, 'source': 'draft'});
      expect(jsonEncode(result), isNot(contains('_marker')));
      expect(jsonEncode(result), isNot(contains('figma.com')));
      expect(snapshot(), before);
    },
  );

  test(
    'validates a recorded feature only at its matching scope and name',
    () async {
      write('.devkit/features/catalog/inventory.yaml', _spec);
      write('.devkit/features/other/inventory.yaml', _spec);
      write('.devkit/features/catalog/archived.yaml', _spec);
      final aliased = write(
        '.devkit/features/catalog/alias.yaml',
        _spec.replaceFirst('name: inventory', 'name: alias'),
      );
      aliased
          .renameSync(p.join(aliased.parent.path, 'alias.tmp'))
          .renameSync(p.join(aliased.parent.path, 'Alias.yaml'));
      final before = snapshot();

      final result = await run(['catalog', 'inventory'], 0);
      expect(result['data'], {..._summary, 'source': 'stored'});
      expect(jsonEncode(result), isNot(contains('_marker')));
      await run(['other', 'inventory'], 2);
      await run(['catalog', 'archived'], 2);
      await run(['catalog', 'alias'], 2);
      await run(['catalog', 'missing'], 2);
      expect(snapshot(), before);
    },
  );

  test('rejects malformed, unsupported, and out-of-scope input', () async {
    write('malformed.yaml', 'requirements: [unclosed_content_marker\n');
    write(
      'unsupported.yaml',
      _spec.replaceFirst('schema_version: 1', 'schema_version: 13'),
    );
    write(
      'empty_acceptance.yaml',
      _spec.replaceFirst('[Acceptance_marker.]', '[]'),
    );
    final before = snapshot();

    final malformed = await run(['malformed.yaml'], 2);
    expect(jsonEncode(malformed), isNot(contains('unclosed_content_marker')));
    await run(['unsupported.yaml'], 2);
    await run(['empty_acceptance.yaml'], 2);
    await run(['../outside.yaml'], 2);
    await run(['../catalog', 'inventory'], 2);
    await run([], 2);
    await run(['catalog', 'inventory', 'extra'], 2);
    expect(snapshot(), before);
  });

  test('rejects a spec document larger than the shared read limit', () async {
    final source = write('oversized.yaml', _spec);
    final handle = source.openSync(mode: FileMode.append);
    try {
      handle.truncateSync(16 * 1024 * 1024 + 1);
    } finally {
      handle.closeSync();
    }
    final before = source.statSync();

    final result = await run(['oversized.yaml'], 2);
    expect(result['message'], contains('document size limit'));
    expect(source.lengthSync(), before.size);
    expect(source.lastModifiedSync(), before.modified);
    expect(root.listSync(), hasLength(1));
  });

  test(
    'rejects linked drafts and linked stored records',
    () async {
      final target = write('real.yaml', _spec);
      Link(p.join(root.path, 'draft.yaml')).createSync(target.path);
      final catalog = Directory(
        p.join(root.path, '.devkit', 'features', 'catalog'),
      )..createSync(recursive: true);
      Link(p.join(catalog.path, 'inventory.yaml')).createSync(target.path);
      final before = snapshot();

      final draft = await run(['draft.yaml'], 2);
      final stored = await run(['catalog', 'inventory'], 2);
      expect(jsonEncode(draft), isNot(contains('_marker')));
      expect(jsonEncode(stored), isNot(contains('_marker')));
      expect(snapshot(), before);
    },
    skip: Platform.isWindows
        ? 'Creating symbolic links may require privileges.'
        : false,
  );

  test(
    'keeps exact recorded profile provenance in a mixed spec catalog',
    () async {
      write('profile.yaml', 'schema_version: 1\nid: active\nversion: 9.8.7\n');
      await cli(['profile', 'import', 'profile.yaml'], 0);
      write(
        'devkit.yaml',
        'schema_version: 1\nprofile: active\nprofile_version: 9.8.7\n',
      );
      write('v1.yaml', _spec);
      await cli(['feature', 'import', 'v1.yaml'], 0);
      final legacy = File(
        p.join(root.path, '.devkit', 'features', 'catalog', 'inventory.yaml'),
      );
      final originalV1 = legacy.readAsBytesSync();
      const version = '1.2.3-rc.1+Build.4';
      final sources = <String, (String?, String?)>{
        'recorded': ('team_reference', version),
        'unversioned': ('team_reference', null),
        'unknown': (null, null),
      };
      for (final MapEntry(key: name, value: (profile, profileVersion))
          in sources.entries) {
        write(
          '$name.yaml',
          _v2Spec(name, 'profile: $profile\nprofile_version: $profileVersion'),
        );
        final before = snapshot();
        final draft = await run(['$name.yaml'], 0);
        expect(draft['data'], {
          ..._summary,
          'schema_version': 2,
          'name': name,
          'profile': profile,
          'profile_version': profileVersion,
          'source': 'draft',
        });
        expect(snapshot(), before);
        await cli(['feature', 'import', '$name.yaml'], 0);
      }

      final before = snapshot();
      final listed = await cli(['feature', 'list'], 0);
      final entries = ((listed['data'] as Map)['features'] as List).cast<Map>();
      expect(entries.map((entry) => entry['name']), [
        'inventory',
        'recorded',
        'unknown',
        'unversioned',
      ]);
      final v1 = await run(['catalog', 'inventory'], 0);
      expect(v1['data'], {..._summary, 'source': 'stored'});
      for (final MapEntry(key: name, value: (profile, profileVersion))
          in sources.entries) {
        final stored = await run(['catalog', name], 0);
        expect(stored['data'], {
          ..._summary,
          'schema_version': 2,
          'name': name,
          'profile': profile,
          'profile_version': profileVersion,
          'source': 'stored',
        });
        expect(jsonEncode(stored), isNot(contains('_marker')));
      }
      expect(legacy.readAsBytesSync(), originalV1);
      expect(snapshot(), before);
    },
  );

  test('rejects invalid v2 provenance and v2-only fields on v1', () async {
    const credential = 'sk-abcdefghijklmnopqrstuvwxyz';
    final rejected = <String, String>{
      'missing_profile': 'profile_version: null',
      'missing_version': 'profile: minimal',
      'invalid_profile': 'profile: Invalid\nprofile_version: null',
      'invalid_profile_type': 'profile: 2\nprofile_version: null',
      'partial_version': 'profile: minimal\nprofile_version: 1.2',
      'version_range': 'profile: minimal\nprofile_version: ^1.2.3',
      'version_without_profile': 'profile: null\nprofile_version: 1.2.3',
      'credential_profile': 'profile: $credential\nprofile_version: null',
      'credential_version':
          'profile: minimal\nprofile_version: 1.2.3+$credential',
    };
    for (final entry in rejected.entries) {
      write('${entry.key}.yaml', _v2Spec('inventory', entry.value));
    }
    write(
      'v1_with_provenance.yaml',
      '$_spec\nprofile: minimal\nprofile_version: null\n',
    );
    final before = snapshot();

    for (final name in [...rejected.keys, 'v1_with_provenance']) {
      final result = await run(['$name.yaml'], 2);
      expect(jsonEncode(result), isNot(contains(credential)));
    }
    expect(snapshot(), before);
  });

  test('round-trips typed v3 sections and reports only validation metadata', () async {
    const firstNavigation = {
      'id': 'open_inventory',
      'kind': 'entry',
      'destination': '/catalog/Navigation_destination_marker',
    };
    const transition = {
      'id': 'open_details',
      'kind': 'transition',
      'destination': 'Details_destination_marker.',
    };
    const unknownNavigation = {
      'id': 'after_create',
      'kind': 'post_success',
      'destination': null,
    };
    const knownPermission = {
      'id': 'read_inventory',
      'requirement': 'Permission_requirement_marker.',
    };
    const unknownPermission = {'id': 'edit_inventory', 'requirement': null};
    const fixtures = [
      ('recorded', [firstNavigation, transition], [knownPermission], 0, 0),
      (
        'partial',
        [firstNavigation, unknownNavigation],
        [knownPermission, unknownPermission],
        1,
        1,
      ),
      ('none', [], [], 0, 0),
      ('unknown', null, null, null, null),
    ];

    Map<String, Object?> metadata(String status, List? entries, int? unknown) =>
        {
          'status': status,
          'entries': entries?.length,
          'unknown_entries': unknown,
        };

    Map<String, Object?> expected(
      String name,
      List? navigation,
      List? permissions,
      int? navUnknown,
      int? permUnknown,
      String source,
    ) => {
      ..._summary,
      'schema_version': 3,
      'name': name,
      'profile': 'catalog_fixture',
      'profile_version': '1.2.3-rc.1+Build.4',
      'source': source,
      'navigation': metadata(name, navigation, navUnknown),
      'permissions': metadata(name, permissions, permUnknown),
    };

    for (final (name, navigation, permissions, navUnknown, permUnknown)
        in fixtures) {
      write(
        '$name.yaml',
        _v3Spec(
          name,
          'navigation: ${jsonEncode(navigation)}\npermissions: ${jsonEncode(permissions)}\n',
          provenance:
              'profile: catalog_fixture\nprofile_version: 1.2.3-rc.1+Build.4',
        ),
      );
      final before = snapshot();
      final draft = await run(['$name.yaml'], 0);
      expect(
        draft['data'],
        expected(
          name,
          navigation,
          permissions,
          navUnknown,
          permUnknown,
          'draft',
        ),
      );
      expect(jsonEncode(draft), isNot(contains('_marker')));
      expect(snapshot(), before);
    }

    await cli(['init'], 0);
    for (final (name, navigation, permissions, navUnknown, permUnknown)
        in fixtures) {
      final original = snapshot()['$name.yaml'];
      await cli(['feature', 'import', '$name.yaml'], 0);
      final before = snapshot();
      final stored = await run(['catalog', name], 0);
      expect(
        stored['data'],
        expected(
          name,
          navigation,
          permissions,
          navUnknown,
          permUnknown,
          'stored',
        ),
      );
      expect(jsonEncode(stored), isNot(contains('_marker')));
      final inspected =
          (await cli(['feature', 'inspect', 'catalog', name], 0))['data']
              as Map;
      expect(inspected, containsPair('navigation', navigation));
      expect(inspected, containsPair('permissions', permissions));
      expect(inspected, containsPair('status', 'verification_pending'));
      expect(before['$name.yaml'], original);
      expect(snapshot(), before);
    }
  });

  test(
    'round-trips typed v4 API bindings and reports only validation metadata',
    () async {
      await cli(['init'], 0);
      const recorded = {
        'id': 'list_items',
        'contract': 'inventory_api',
        'operation': 'listInventoryMarker',
      };
      const partial = {
        'id': 'update_item',
        'contract': 'inventory_api',
        'operation': null,
      };
      for (final (name, entries, unknown)
          in <(String, List<Map<String, Object?>>?, int?)>[
            ('unknown', null, null),
            ('none', [], 0),
            ('partial', [recorded, partial], 1),
            ('recorded', [recorded], 0),
          ]) {
        final draft = '$name.yaml';
        write(draft, _v4Spec(name, 'apis: ${jsonEncode(entries)}\n'));
        final before = snapshot();
        final result = await run([draft], 0);
        final evidence = {
          'status': name,
          'entries': entries?.length,
          'unknown_entries': unknown,
        };
        expect(result['data']['schema_version'], 4);
        expect(result['data']['apis'], evidence);
        expect(jsonEncode(result), isNot(contains('listInventoryMarker')));
        expect(snapshot(), before);
        await cli(['feature', 'import', draft], 0);
        final inspected =
            (await cli(['feature', 'inspect', 'catalog', name], 0))['data']
                as Map;
        expect(inspected['apis'], entries);
        expect(inspected['path'], '.devkit/features/catalog/$name.yaml');
        expect((await run(['catalog', name], 0))['data']['apis'], evidence);
      }
    },
  );

  test(
    'rejects invalid v4 API declarations and API fields on v3 records',
    () async {
      const binding = {
        'id': 'list_items',
        'contract': 'inventory_api',
        'operation': 'listInventoryMarker',
      };
      final invalidRows = [
        binding,
        [
          {'id': 'list_items', 'contract': 'inventory_api'},
        ],
        [
          {'id': 'list_items', 'operation': 'listItems'},
        ],
        [binding, binding],
        [
          {...binding, 'endpoint': 'withheld_extra'},
        ],
        [
          {...binding, 'contract': '../outside'},
        ],
        [
          {
            ...binding,
            'operation': 'https://example.invalid/withheld_operation',
          },
        ],
        [
          {...binding, 'operation': ' leadingSpace'},
        ],
        [
          {...binding, 'operation': 'ghp_${'x' * 40}'},
        ],
      ];
      write('missing.yaml', _v4Spec('inventory', ''));
      write(
        'legacy.yaml',
        _v3Spec(
          'inventory',
          'navigation: null\npermissions: null\napis: null\n',
        ),
      );
      for (final (index, entries) in invalidRows.indexed) {
        write(
          'invalid_$index.yaml',
          _v4Spec('inventory', 'apis: ${jsonEncode(entries)}\n'),
        );
      }
      final before = snapshot();
      for (final draft in [
        'missing.yaml',
        'legacy.yaml',
        for (final (index, _) in invalidRows.indexed) 'invalid_$index.yaml',
      ]) {
        final result = await run([draft], 2);
        expect(
          jsonEncode(result),
          isNot(matches('listInventoryMarker|withheld_|ghp_')),
        );
      }
      expect(snapshot(), before);
    },
  );

  test('explicit v3 to v4 migration preserves old fields and initializes API unknowns', () async {
    await cli(['init'], 0);
    const source = '.devkit/features/catalog/inventory.yaml';
    const target = 'candidates/inventory.yaml';
    write(
      source,
      _v3Spec('inventory', '''
navigation: [{id: open_items, kind: entry, destination: /items}]
permissions: [{id: read_items, requirement: null}]
''', provenance: 'profile: catalog_fixture\nprofile_version: 1.2.3'),
    );
    final before = snapshot();
    final legacy =
        (await cli(['feature', 'inspect', 'catalog', 'inventory'], 0))['data']
            as Map;
    expect(legacy.containsKey('apis'), isFalse);
    expect(
      ((await run(['catalog', 'inventory'], 0))['data'] as Map).containsKey(
        'apis',
      ),
      isFalse,
    );
    const migrate = ['feature', 'spec', 'migrate', source, target, '--to', '4'];
    final planned = await cli([...migrate, '--dry-run'], 0);
    expect(snapshot(), before);
    final written = await cli(migrate, 0);
    final candidate = File(p.joinAll([root.path, ...target.split('/')]));
    final bytes = candidate.readAsBytesSync();
    expect(written['data']['sha256'], {
      target: sha256.convert(bytes).toString(),
    });
    expect(written['data']['sha256'], planned['data']['sha256']);
    expect(jsonDecode(utf8.decode(bytes)), {
      ...(Map.of(legacy)
        ..remove('path')
        ..remove('status')),
      'schema_version': 4,
      'apis': null,
    });
    expect((await run([target], 0))['data']['apis'], {
      'status': 'unknown',
      'entries': null,
      'unknown_entries': null,
    });
    expect(
      (await cli(['feature', 'inspect', 'catalog', 'inventory'], 0))['data'],
      legacy,
    );
    final after = snapshot();
    for (final file in before.entries) {
      expect(after[file.key], file.value);
    }
    await cli(migrate, 2);
    expect(snapshot(), after);
  });

  test(
    'round-trips v5 business rules and reports only evidence in validation',
    () async {
      await cli(['init'], 0);
      const recorded = {
        'id': 'available_stock',
        'requirement': 'Withheld_rule_marker.',
      };
      const unresolved = {'id': 'minimum_order', 'requirement': null};
      for (final (name, rules, unknown)
          in <(String, List<Map<String, Object?>>?, int?)>[
            ('unknown', null, null),
            ('none', [], 0),
            ('partial', [recorded, unresolved], 1),
            ('recorded', [recorded], 0),
          ]) {
        final draft = '$name.yaml';
        write(draft, _v5Spec(name, 'business_rules: ${jsonEncode(rules)}\n'));
        final before = snapshot();
        final report = await run([draft], 0);
        final evidence = {
          'status': name,
          'entries': rules?.length,
          'unknown_entries': unknown,
        };
        expect(report['data']['schema_version'], 5);
        expect(report['data']['business_rules'], evidence);
        expect(jsonEncode(report), isNot(contains('Withheld_rule_marker')));
        expect(snapshot(), before);
        await cli(['feature', 'import', draft], 0);
        final inspected = (await cli([
          'feature',
          'inspect',
          'catalog',
          name,
        ], 0))['data'];
        expect(inspected['business_rules'], rules);
        expect(
          (await run(['catalog', name], 0))['data']['business_rules'],
          evidence,
        );
      }
    },
  );

  test(
    'rejects missing and invalid v5 business rules and v5-only fields on v4',
    () async {
      const rule = {
        'id': 'available_stock',
        'requirement': 'Withheld_rule_marker.',
      };
      final invalidRules = [
        rule,
        [rule, rule],
        [
          {'id': 'available_stock'},
        ],
        [
          {...rule, 'id': 'unscoped/rule'},
        ],
        [
          {...rule, 'requirement': 4},
        ],
        [
          {...rule, 'requirement': ' '},
        ],
        [
          {...rule, 'extra': 'withheld_extra'},
        ],
      ];
      write('missing.yaml', _v5Spec('inventory', ''));
      write(
        'legacy.yaml',
        _v4Spec('inventory', 'apis: null\nbusiness_rules: null\n'),
      );
      for (final (index, rules) in invalidRules.indexed) {
        write(
          'invalid_$index.yaml',
          _v5Spec('inventory', 'business_rules: ${jsonEncode(rules)}\n'),
        );
      }
      final before = snapshot();
      for (final draft in [
        'missing.yaml',
        'legacy.yaml',
        for (final (index, _) in invalidRules.indexed) 'invalid_$index.yaml',
      ]) {
        final result = await run([draft], 2);
        expect(
          jsonEncode(result),
          isNot(matches('Withheld_rule_marker|withheld_extra')),
        );
      }
      expect(snapshot(), before);
    },
  );

  test(
    'explicit v4 to v5 migration preserves API bindings and old record shape',
    () async {
      await cli(['init'], 0);
      const input = '.devkit/features/catalog/inventory.yaml';
      const output = 'candidates/inventory.yaml';
      final source = write(
        input,
        _v4Spec('inventory', '''
apis:
  - {id: list_items, contract: inventory_api, operation: listItems}
  - {id: add_item, contract: inventory_api, operation: null}
'''),
      );
      final sourceBytes = source.readAsBytesSync();
      final legacy =
          (await cli(['feature', 'inspect', 'catalog', 'inventory'], 0))['data']
              as Map;
      expect(legacy.containsKey('business_rules'), isFalse);
      expect(
        ((await run(['catalog', 'inventory'], 0))['data'] as Map).containsKey(
          'business_rules',
        ),
        isFalse,
      );

      const migrate = [
        'feature',
        'spec',
        'migrate',
        input,
        output,
        '--to',
        '5',
      ];
      final before = snapshot();
      final planned = await cli([...migrate, '--dry-run'], 0);
      expect(snapshot(), before);
      final written = await cli(migrate, 0);
      final bytes = File(p.join(root.path, output)).readAsBytesSync();
      expect(written['data']['sha256'], {
        output: sha256.convert(bytes).toString(),
      });
      expect(written['data']['sha256'], planned['data']['sha256']);
      expect(jsonDecode(utf8.decode(bytes)), {
        ...(Map.of(legacy)
          ..remove('path')
          ..remove('status')),
        'schema_version': 5,
        'business_rules': null,
      });
      expect((await run([output], 0))['data']['business_rules'], {
        'status': 'unknown',
        'entries': null,
        'unknown_entries': null,
      });
      expect(source.readAsBytesSync(), sourceBytes);
      expect(
        (await cli(['feature', 'inspect', 'catalog', 'inventory'], 0))['data'],
        legacy,
      );
      final after = snapshot();
      await cli(migrate, 2);
      expect(snapshot(), after);
    },
  );

  test('round-trips v6 related features and distinguishes unknown and empty values', () async {
    await cli(['init'], 0);
    const known = {'id': 'stock_history', 'feature': 'reports/stock_history'};
    const unresolved = {'id': 'order_limits', 'feature': null};
    for (final (name, entries, unknown)
        in <(String, List<Map<String, Object?>>?, int?)>[
          ('unknown', null, null),
          ('none', [], 0),
          ('partial', [known, unresolved], 1),
          ('recorded', [known], 0),
        ]) {
      final draft = '$name.yaml';
      write(draft, _v6Spec(name, 'related_features: ${jsonEncode(entries)}\n'));
      final before = snapshot();
      final validated = await run([draft], 0);
      final evidence = {
        'status': name,
        'entries': entries?.length,
        'unknown_entries': unknown,
      };
      expect(validated['data']['schema_version'], 6);
      expect(validated['data']['related_features'], evidence);
      expect(jsonEncode(validated), isNot(contains('reports/stock_history')));
      expect(snapshot(), before);
      await cli(['feature', 'import', draft], 0);
      final inspected = await cli(['feature', 'inspect', 'catalog', name], 0);
      expect(inspected['data']['related_features'], entries);
      expect(
        (await run(['catalog', name], 0))['data']['related_features'],
        evidence,
      );
    }
  });

  test(
    'rejects malformed v6 related features and v6-only fields on v5',
    () async {
      write('missing.yaml', _v6Spec('inventory', ''));
      write(
        'legacy.yaml',
        _v5Spec('inventory', 'business_rules: null\nrelated_features: null\n'),
      );
      const unsafe = [
        'reports',
        'reports/stock/extra',
        '../stock',
        'Reports/stock',
        'reports/CON',
        'reports/con',
        'reports/stock\\more',
      ];
      for (final (index, identity) in unsafe.indexed) {
        final entries = [
          {'id': 'history', 'feature': identity},
        ];
        write(
          'unsafe_$index.yaml',
          _v6Spec('inventory', 'related_features: ${jsonEncode(entries)}\n'),
        );
      }
      write(
        'incomplete.yaml',
        _v6Spec('inventory', 'related_features: [{id: history}]\n'),
      );
      final before = snapshot();
      for (final draft in [
        'missing.yaml',
        'legacy.yaml',
        'incomplete.yaml',
        for (final (index, _) in unsafe.indexed) 'unsafe_$index.yaml',
      ]) {
        await run([draft], 2);
      }
      expect(snapshot(), before);
    },
  );

  test(
    'migrates v5 to a create-only v6 candidate preserving typed fields',
    () async {
      await cli(['init'], 0);
      const input = '.devkit/features/catalog/inventory.yaml';
      const output = 'candidates/inventory.yaml';
      final spec =
          _v5Spec('inventory', '''
business_rules:
  - {id: available_stock, requirement: Check stock before ordering.}
''').replaceFirst(
            'apis: null',
            'apis: [{id: read_items, contract: inventory_api, operation: listItems}]',
          );
      final source = write(input, spec);
      final sourceBytes = source.readAsBytesSync();
      const inspect = ['feature', 'inspect', 'catalog', 'inventory'];
      final legacy = (await cli(inspect, 0))['data'] as Map;
      expect(legacy.containsKey('related_features'), isFalse);
      expect(
        ((await run(['catalog', 'inventory'], 0))['data'] as Map).containsKey(
          'related_features',
        ),
        isFalse,
      );
      const migrate = [
        'feature',
        'spec',
        'migrate',
        input,
        output,
        '--to',
        '6',
      ];
      final before = snapshot();
      final planned = await cli([...migrate, '--dry-run'], 0);
      expect(snapshot(), before);
      final written = await cli(migrate, 0);
      final bytes = File(p.joinAll([root.path, ...output.split('/')]))
          .readAsBytesSync();
      expect(written['data']['sha256'], {
        output: sha256.convert(bytes).toString(),
      });
      expect(written['data']['sha256'], planned['data']['sha256']);
      expect(jsonDecode(utf8.decode(bytes)), {
        ...(Map.of(legacy)
          ..remove('path')
          ..remove('status')),
        'schema_version': 6,
        'related_features': null,
      });
      expect((await run([output], 0))['data']['related_features'], {
        'status': 'unknown',
        'entries': null,
        'unknown_entries': null,
      });
      expect(source.readAsBytesSync(), sourceBytes);
      expect((await cli(inspect, 0))['data'], legacy);
      final after = snapshot();
      await cli(migrate, 2);
      expect(snapshot(), after);
    },
  );

  test('round-trips v7 tests with explicit evidence states', () async {
    await cli(['init'], 0);
    const known = {'id': 'list_assets', 'requirement': 'Withheld_test_marker.'};
    const unresolved = {'id': 'unknown_test', 'requirement': null};
    for (final (name, records, unknown)
        in <(String, List<Map<String, Object?>>?, int?)>[
          ('unknown', null, null),
          ('none', [], 0),
          ('partial', [known, unresolved], 1),
          ('recorded', [known], 0),
        ]) {
      final draft = '$name.yaml';
      write(draft, _v7Spec(name, 'tests: ${jsonEncode(records)}\n'));
      final before = snapshot();
      final validated = await run([draft], 0);
      final evidence = {
        'status': name,
        'entries': records?.length,
        'unknown_entries': unknown,
      };
      expect(validated['data']['schema_version'], 7);
      expect(validated['data']['tests'], evidence);
      expect(jsonEncode(validated), isNot(contains('Withheld_test_marker')));
      expect(snapshot(), before);
      await cli(['feature', 'import', draft], 0);
      final stored = await cli(['feature', 'inspect', 'catalog', name], 0);
      expect(stored['data']['tests'], records);
      expect((await run(['catalog', name], 0))['data']['tests'], evidence);
    }
  });

  test(
    'refuses malformed test requirements and tests on v6 specifications',
    () async {
      const row = {'id': 'read_assets', 'requirement': 'Withheld_test_marker.'};
      final invalid = [
        row,
        [row, row],
        [
          {'id': 'read_assets'},
        ],
        [
          {...row, 'requirement': 1},
        ],
        [
          {...row, 'requirement': ' '},
        ],
        [
          {...row, 'url': 'withheld_extra'},
        ],
        [
          {...row, 'id': 'invalid/id'},
        ],
      ];
      write('missing.yaml', _v7Spec('inventory', ''));
      write(
        'legacy.yaml',
        _v6Spec('inventory', 'related_features: null\ntests: null\n'),
      );
      for (final (index, rows) in invalid.indexed) {
        write(
          'invalid_$index.yaml',
          _v7Spec('inventory', 'tests: ${jsonEncode(rows)}\n'),
        );
      }
      final before = snapshot();
      for (final draft in [
        'missing.yaml',
        'legacy.yaml',
        for (final (index, _) in invalid.indexed) 'invalid_$index.yaml',
      ]) {
        expect(
          jsonEncode(await run([draft], 2)),
          isNot(matches('Withheld_test_marker|withheld_extra')),
        );
      }
      expect(snapshot(), before);
    },
  );

  test('migrates v6 to a create-only v7 candidate preserving typed declarations', () async {
    await cli(['init'], 0);
    const input = '.devkit/features/catalog/inventory.yaml';
    const output = 'candidates/inventory.yaml';
    final spec =
        _v6Spec(
              'inventory',
              'related_features: [{id: history, feature: reports/stock_history}]\n',
            )
            .replaceFirst(
              'apis: null',
              'apis: [{id: read_items, contract: inventory_api, operation: listItems}]',
            )
            .replaceFirst(
              'business_rules: null',
              'business_rules: [{id: check_stock, requirement: Verify stock.}]',
            );
    final source = write(input, spec);
    final sourceBytes = source.readAsBytesSync();
    const inspect = ['feature', 'inspect', 'catalog', 'inventory'];
    final legacy = (await cli(inspect, 0))['data'] as Map;
    expect(legacy.containsKey('tests'), isFalse);
    expect(
      ((await run(['catalog', 'inventory'], 0))['data'] as Map).containsKey(
        'tests',
      ),
      isFalse,
    );
    const migrate = ['feature', 'spec', 'migrate', input, output, '--to', '7'];
    final before = snapshot();
    final planned = await cli([...migrate, '--dry-run'], 0);
    expect(snapshot(), before);
    final written = await cli(migrate, 0);
    final bytes = File(p.joinAll([root.path, ...output.split('/')]))
        .readAsBytesSync();
    expect(written['data']['sha256'], {
      output: sha256.convert(bytes).toString(),
    });
    expect(written['data']['sha256'], planned['data']['sha256']);
    expect(jsonDecode(utf8.decode(bytes)), {
      ...(Map.of(legacy)
        ..remove('path')
        ..remove('status')),
      'schema_version': 7,
      'tests': null,
    });
    expect((await run([output], 0))['data']['tests'], {
      'status': 'unknown',
      'entries': null,
      'unknown_entries': null,
    });
    expect(source.readAsBytesSync(), sourceBytes);
    expect((await cli(inspect, 0))['data'], legacy);
    final after = snapshot();
    await cli(migrate, 2);
    expect(snapshot(), after);
  });

  test(
    'round-trips v8 guidance version requirements with exact versions',
    () async {
      await cli(['init'], 0);
      const skill = {'id': 'inventory-read', 'version': '1.2.3-rc.1+Build.4'};
      const rule = {'id': 'Inventory.Check', 'version': '2.3.4'};
      for (final (name, skills, rules, unknown)
          in <
            (
              String,
              List<Map<String, Object?>>?,
              List<Map<String, Object?>>?,
              int?,
            )
          >[
            ('unknown', null, null, null),
            ('none', [], [], 0),
            (
              'partial',
              [
                skill,
                {'id': 'inventory-write', 'version': null},
              ],
              [
                rule,
                {'id': 'Inventory.Validate', 'version': null},
              ],
              1,
            ),
            ('recorded', [skill], [rule], 0),
          ]) {
        final draft = '$name.yaml';
        final entries = {'skill_versions': skills, 'rule_versions': rules};
        write(
          draft,
          _v8Spec(
            name,
            [
              for (final item in entries.entries)
                '${item.key}: ${jsonEncode(item.value)}\n',
            ].join(),
          ),
        );
        final before = snapshot();
        final validated = await run([draft], 0);
        expect(validated['data']['schema_version'], 8);
        for (final item in entries.entries) {
          expect(validated['data'][item.key], {
            'status': name,
            'entries': item.value?.length,
            'unknown_entries': unknown,
          });
        }
        expect(
          jsonEncode(validated),
          isNot(matches('inventory-read|Inventory.Check|Build.4')),
        );
        expect(snapshot(), before);
        await cli(['feature', 'import', draft], 0);
        final inspected = await cli(['feature', 'inspect', 'catalog', name], 0);
        final stored = await run(['catalog', name], 0);
        for (final item in entries.entries) {
          expect(inspected['data'][item.key], item.value);
          expect(stored['data'][item.key], validated['data'][item.key]);
        }
      }
    },
  );

  test(
    'rejects malformed v8 guidance versions and v8-only fields on v7',
    () async {
      write(
        'legacy.yaml',
        _v7Spec(
          'inventory',
          'tests: null\nskill_versions: null\nrule_versions: null\n',
        ),
      );
      write(
        'missing_skill.yaml',
        _v8Spec('inventory', 'rule_versions: null\n'),
      );
      write(
        'missing_rule.yaml',
        _v8Spec('inventory', 'skill_versions: null\n'),
      );
      for (final (section, other, id, invalidId) in [
        ('skill_versions', 'rule_versions', 'inventory-read', 'inventory_read'),
        ('rule_versions', 'skill_versions', 'Inventory.Check', 'Rule/Check'),
      ]) {
        final row = {'id': id, 'version': '1.2.3'};
        final malformed = [
          row,
          [row, row],
          [
            {'id': id},
          ],
          [
            {...row, 'id': invalidId},
          ],
          [
            {...row, 'id': '../unsafe'},
          ],
          [
            {...row, 'version': '^1.2.3'},
          ],
          [
            {...row, 'version': '1.02.3'},
          ],
          [
            {...row, 'version': 1},
          ],
          [
            {...row, 'source': 'withheld_version_marker'},
          ],
        ];
        for (final (index, rows) in malformed.indexed) {
          write(
            '${section}_$index.yaml',
            _v8Spec(
              'inventory',
              '$other: null\n$section: ${jsonEncode(rows)}\n',
            ),
          );
        }
      }
      final before = snapshot();
      for (final path in before.keys.where((path) => path.endsWith('.yaml'))) {
        expect(
          jsonEncode(await run([path], 2)),
          isNot(contains('withheld_version_marker')),
        );
      }
      expect(snapshot(), before);
    },
  );

  test(
    'migrates v7 to a create-only v8 candidate preserving prior declarations',
    () async {
      await cli(['init'], 0);
      const input = '.devkit/features/catalog/inventory.yaml';
      const output = 'candidates/inventory.yaml';
      final spec =
          _v7Spec(
                'inventory',
                'tests: [{id: verify_list, requirement: Show inventory.}]\n',
              )
              .replaceFirst(
                'apis: null',
                'apis: [{id: read_items, contract: inventory_api, operation: listItems}]',
              )
              .replaceFirst(
                'related_features: null',
                'related_features: [{id: history, feature: reports/stock_history}]',
              );
      final source = write(input, spec);
      final sourceBytes = source.readAsBytesSync();
      const inspect = ['feature', 'inspect', 'catalog', 'inventory'];
      final legacy = (await cli(inspect, 0))['data'] as Map;
      expect(legacy.containsKey('skill_versions'), isFalse);
      expect(legacy.containsKey('rule_versions'), isFalse);
      const migrate = [
        'feature',
        'spec',
        'migrate',
        input,
        output,
        '--to',
        '8',
      ];
      final before = snapshot();
      final planned = await cli([...migrate, '--dry-run'], 0);
      expect(snapshot(), before);
      final written = await cli(migrate, 0);
      final bytes = File(p.joinAll([root.path, ...output.split('/')]))
          .readAsBytesSync();
      expect(written['data']['sha256'], {
        output: sha256.convert(bytes).toString(),
      });
      expect(written['data']['sha256'], planned['data']['sha256']);
      expect(jsonDecode(utf8.decode(bytes)), {
        ...(Map.of(legacy)
          ..remove('path')
          ..remove('status')),
        'schema_version': 8,
        'skill_versions': null,
        'rule_versions': null,
      });
      expect(source.readAsBytesSync(), sourceBytes);
      expect((await cli(inspect, 0))['data'], legacy);
      final after = snapshot();
      await cli(migrate, 2);
      expect(snapshot(), after);
    },
  );

  test(
    'round-trips v9 presentation and reports metadata-only evidence',
    () async {
      await cli(['init'], 0);
      const fixtures = <(String, Map<String, Object?>?, String, int?)>[
        ('unknown', null, 'unknown', null),
        (
          'partial',
          {'type': null, 'title_field': null, 'fields': null},
          'partial',
          null,
        ),
        (
          'nested',
          {
            'type': 'list',
            'fields': {
              'label': null,
              'count': {'format': null, 'component': null, 'visible': null},
            },
          },
          'partial',
          2,
        ),
        ('bare', {'type': 'grid'}, 'recorded', null),
        (
          'empty',
          {'type': 'list', 'fields': <String, Object?>{}},
          'recorded',
          0,
        ),
        (
          'recorded',
          {
            'type': 'list',
            'title_field': 'Inventory label',
            'subtitle_field': 'count',
            'image_field': 'asset.image',
            'fields': {
              'Inventory label': {
                'format': 'short_text',
                'component': 'body_text',
                'visible': true,
              },
              'count': {'visible': false},
            },
          },
          'recorded',
          2,
        ),
      ];
      for (final (name, data, status, count) in fixtures) {
        final draft = '$name.yaml';
        write(draft, _v9Spec(name, 'presentation: ${jsonEncode(data)}\n'));
        final report = await run([draft], 0);
        final evidence = {'status': status, 'field_count': count};
        expect(report['data']['schema_version'], 9);
        expect(report['data']['presentation'], evidence);
        expect(
          jsonEncode(report),
          isNot(matches('Inventory label|body_text|short_text')),
        );
        await cli(['feature', 'import', draft], 0);
        final inspected = await cli(['feature', 'inspect', 'catalog', name], 0);
        expect(inspected['data']['presentation'], data);
        expect(
          (await run(['catalog', name], 0))['data']['presentation'],
          evidence,
        );
      }
    },
  );

  test('rejects malformed v9 presentation and v9-only fields on v8', () async {
    const type = {'type': 'list'};
    final invalid = [
      [],
      {'fields': {}},
      {'type': 'List Mode'},
      {...type, 'title_field': '../unsafe'},
      {...type, 'subtitle_field': 'x' * 257},
      {...type, 'image_field': 1},
      {...type, 'extra': 'withheld_marker'},
      {...type, 'fields': []},
      {
        ...type,
        'fields': {'bad/name': null},
      },
      {
        ...type,
        'fields': {'field': {}},
      },
      for (final option in [
        {'format': 'bad-format'},
        {'component': 'UpperCase'},
        {'visible': 'false'},
        {'hidden': true},
      ])
        {
          ...type,
          'fields': {'field': option},
        },
    ];
    write(
      'legacy.yaml',
      _v8Spec(
        'inventory',
        'skill_versions: null\nrule_versions: null\npresentation: null\n',
      ),
    );
    write('missing.yaml', _v9Spec('inventory', ''));
    for (final (index, data) in invalid.indexed) {
      write(
        'invalid_$index.yaml',
        _v9Spec('inventory', 'presentation: ${jsonEncode(data)}\n'),
      );
    }
    final before = snapshot();
    for (final path in before.keys.where((path) => path.endsWith('.yaml'))) {
      expect(
        jsonEncode(await run([path], 2)),
        isNot(contains('withheld_marker')),
      );
    }
    expect(snapshot(), before);
  });

  test(
    'migrates v8 to a create-only v9 candidate preserving prior declarations',
    () async {
      await cli(['init'], 0);
      const input = '.devkit/features/catalog/inventory.yaml';
      const output = 'candidates/inventory.yaml';
      final spec =
          _v8Spec('inventory', '''
skill_versions: [{id: inventory-read, version: 1.2.3}]
rule_versions: [{id: Inventory.Check, version: null}]
''').replaceFirst(
            'tests: null',
            'tests: [{id: verify_list, requirement: Show inventory.}]',
          );
      final source = write(input, spec);
      final sourceBytes = source.readAsBytesSync();
      const inspect = ['feature', 'inspect', 'catalog', 'inventory'];
      final legacy = (await cli(inspect, 0))['data'] as Map;
      expect(legacy.containsKey('presentation'), isFalse);
      const migrate = [
        'feature',
        'spec',
        'migrate',
        input,
        output,
        '--to',
        '9',
      ];
      final before = snapshot();
      final planned = await cli([...migrate, '--dry-run'], 0);
      expect(snapshot(), before);
      final written = await cli(migrate, 0);
      final bytes = File(p.joinAll([root.path, ...output.split('/')]))
          .readAsBytesSync();
      expect(written['data']['sha256'], {
        output: sha256.convert(bytes).toString(),
      });
      expect(written['data']['sha256'], planned['data']['sha256']);
      expect(jsonDecode(utf8.decode(bytes)), {
        ...(Map.of(legacy)
          ..remove('path')
          ..remove('status')),
        'schema_version': 9,
        'presentation': null,
      });
      expect(source.readAsBytesSync(), sourceBytes);
      expect((await cli(inspect, 0))['data'], legacy);
      final after = snapshot();
      await cli(migrate, 2);
      expect(snapshot(), after);
    },
  );

  test(
    'round-trips v10 role binding intents with evidence-only validation',
    () async {
      await cli(['init'], 0);
      const package = {
        'id': 'read_store',
        'role': 'Inventory reader',
        'contract_id': 'package:inventory/src/store.dart#InventoryReader',
      };
      const project = {
        'id': 'write_store',
        'role': 'Inventory writer',
        'contract_id': 'project:lib/store.dart#InventoryWriter',
      };
      const unknownRole = {
        'id': 'resolve_role',
        'role': null,
        'contract_id': 'project:lib/store.dart#InventoryWriter',
      };
      const unknownContract = {
        'id': 'resolve_contract',
        'role': 'Inventory reader',
        'contract_id': null,
      };
      for (final (name, records, unknown)
          in <(String, List<Map<String, Object?>>?, int?)>[
            ('unknown', null, null),
            ('none', [], 0),
            ('partial', [package, unknownRole, unknownContract], 2),
            ('recorded', [package, project], 0),
          ]) {
        final draft = '$name.yaml';
        write(draft, _v10Spec(name, 'role_bindings: ${jsonEncode(records)}\n'));
        final before = snapshot();
        final report = await run([draft], 0);
        final evidence = {
          'status': name,
          'entries': records?.length,
          'unknown_entries': unknown,
        };
        expect(report['data']['schema_version'], 10);
        expect(report['data']['role_bindings'], evidence);
        expect(
          jsonEncode(report),
          isNot(
            matches('Inventory reader|InventoryWriter|inventory/src/store'),
          ),
        );
        expect(snapshot(), before);
        await cli(['feature', 'import', draft], 0);
        final inspected = await cli(['feature', 'inspect', 'catalog', name], 0);
        expect(inspected['data']['role_bindings'], records);
        expect(
          (await run(['catalog', name], 0))['data']['role_bindings'],
          evidence,
        );
      }
    },
  );

  test(
    'rejects unsafe or malformed role bindings and v10-only fields on v9',
    () async {
      const row = {
        'id': 'read_store',
        'role': 'Inventory reader',
        'contract_id': 'project:lib/store.dart#InventoryReader',
      };
      final invalid = [
        row,
        [row, row],
        [
          {'id': 'read_store', 'role': null},
        ],
        [
          {'id': 'read_store', 'contract_id': null},
        ],
        [
          {...row, 'id': 'folder/id'},
        ],
        [
          {...row, 'role': ' Leading role'},
        ],
        [
          {...row, 'role': 'Line\nbreak'},
        ],
        [
          {...row, 'role': 1},
        ],
        [
          {...row, 'unexpected': 'withheld_binding_marker'},
        ],
        for (final contract in [
          'InventoryReader',
          'https://example.invalid/store.dart#Reader',
          'project:../store.dart#Reader',
          'project:lib/store.dart#_Private',
          'package:inventory/%2Fstore.dart#Reader',
          'package:Inventory/store.dart#Reader',
        ])
          [
            {...row, 'contract_id': contract},
          ],
      ];
      write(
        'legacy.yaml',
        _v9Spec('inventory', 'presentation: null\nrole_bindings: null\n'),
      );
      write('missing.yaml', _v10Spec('inventory', ''));
      for (final (index, data) in invalid.indexed) {
        write(
          'invalid_$index.yaml',
          _v10Spec('inventory', 'role_bindings: ${jsonEncode(data)}\n'),
        );
      }
      final before = snapshot();
      for (final path in before.keys.where((path) => path.endsWith('.yaml'))) {
        expect(
          jsonEncode(await run([path], 2)),
          isNot(contains('withheld_binding_marker')),
        );
      }
      expect(snapshot(), before);
    },
  );

  test(
    'migrates v9 to a create-only v10 candidate retaining prior declarations',
    () async {
      await cli(['init'], 0);
      const input = '.devkit/features/catalog/inventory.yaml';
      const output = 'candidates/inventory.yaml';
      final spec =
          _v9Spec(
                'inventory',
                'presentation: {type: list, title_field: inventoryLabel}\n',
              )
              .replaceFirst(
                'tests: null',
                'tests: [{id: verify_list, requirement: Show inventory.}]',
              )
              .replaceFirst(
                'skill_versions: null',
                'skill_versions: [{id: inventory-read, version: 1.2.3}]',
              )
              .replaceFirst(
                'rule_versions: null',
                'rule_versions: [{id: Inventory.Check, version: 2.3.4}]',
              );
      final source = write(input, spec);
      final sourceBytes = source.readAsBytesSync();
      const inspect = ['feature', 'inspect', 'catalog', 'inventory'];
      final legacy = (await cli(inspect, 0))['data'] as Map;
      expect(legacy.containsKey('role_bindings'), isFalse);
      const migrate = [
        'feature',
        'spec',
        'migrate',
        input,
        output,
        '--to',
        '10',
      ];
      final before = snapshot();
      final planned = await cli([...migrate, '--dry-run'], 0);
      expect(snapshot(), before);
      final written = await cli(migrate, 0);
      final bytes = File(p.joinAll([root.path, ...output.split('/')]))
          .readAsBytesSync();
      expect(written['data']['sha256'], {
        output: sha256.convert(bytes).toString(),
      });
      expect(written['data']['sha256'], planned['data']['sha256']);
      expect(jsonDecode(utf8.decode(bytes)), {
        ...(Map.of(legacy)
          ..remove('path')
          ..remove('status')),
        'schema_version': 10,
        'role_bindings': null,
      });
      expect(source.readAsBytesSync(), sourceBytes);
      expect((await cli(inspect, 0))['data'], legacy);
      final after = snapshot();
      await cli(migrate, 2);
      expect(snapshot(), after);
    },
  );

  test('round-trips v11 pagination, cache and form declarations', () async {
    await cli(['init'], 0);
    const sections = ['pagination', 'cache', 'forms'];
    const pagination = [
      {'id': 'list_cursor', 'mode': 'cursor', 'api_binding': 'list_items'},
      {'id': 'list_offset', 'mode': 'offset', 'api_binding': 'list_items'},
      {'id': 'list_page', 'mode': 'page', 'api_binding': 'list_items'},
    ];
    const requirements = [
      {'id': 'check_inventory', 'requirement': 'Withheld_v11_marker.'},
    ];
    for (final (name, entries, unknown)
        in <(String, List<List<Map<String, Object?>>?>, List<int?>)>[
          ('unknown', [null, null, null], [null, null, null]),
          ('none', [[], [], []], [0, 0, 0]),
          (
            'partial',
            [
              [
                ...pagination,
                {
                  'id': 'unknown_mode',
                  'mode': null,
                  'api_binding': 'list_items',
                },
                {'id': 'unknown_binding', 'mode': 'page', 'api_binding': null},
              ],
              [
                ...requirements,
                {'id': 'pending_cache', 'requirement': null},
              ],
              [
                {'id': 'pending_form', 'requirement': null},
              ],
            ],
            [2, 1, 1],
          ),
          ('recorded', [pagination, requirements, requirements], [0, 0, 0]),
        ]) {
      final draft = '$name.yaml';
      write(
        draft,
        _v11Spec(
          name,
          sections.indexed
              .map((entry) => '${entry.$2}: ${jsonEncode(entries[entry.$1])}\n')
              .join(),
        ),
      );
      final before = snapshot();
      final report = await run([draft], 0);
      expect(report['data']['schema_version'], 11);
      expect(
        jsonEncode(report),
        isNot(matches('list_items|Withheld_v11_marker')),
      );
      expect(snapshot(), before);
      await cli(['feature', 'import', draft], 0);
      final inspected = (await cli([
        'feature',
        'inspect',
        'catalog',
        name,
      ], 0))['data'];
      final stored = (await run(['catalog', name], 0))['data'];
      for (final (index, section) in sections.indexed) {
        final evidence = {
          'status': name,
          'entries': entries[index]?.length,
          'unknown_entries': unknown[index],
        };
        expect(report['data'][section], evidence);
        expect(stored[section], evidence);
        expect(inspected[section], entries[index]);
      }
    }
  });

  test(
    'rejects malformed or missing v11 sections and v11-only data on v10',
    () async {
      const page = {
        'id': 'read_list',
        'mode': 'page',
        'api_binding': 'list_items',
      };
      const requirement = {
        'id': 'read_list',
        'requirement': 'Withheld_v11_marker.',
      };
      final cases = <String, List<Object>>{
        'pagination': [
          page,
          [page, page],
          [
            {'id': 'read_list', 'mode': 'page'},
          ],
          [
            {...page, 'mode': 'custom'},
          ],
          [
            {...page, 'api_binding': 'unsafe/path'},
          ],
          [
            {...page, 'extra': 'Withheld_v11_marker'},
          ],
        ],
        for (final section in ['cache', 'forms'])
          section: [
            requirement,
            [requirement, requirement],
            [
              {'id': 'read_list'},
            ],
            [
              {...requirement, 'id': 'unsafe/path'},
            ],
            [
              {...requirement, 'requirement': 1},
            ],
            [
              {...requirement, 'extra': 'Withheld_v11_marker'},
            ],
          ],
      };
      write(
        'legacy.yaml',
        _v10Spec(
          'inventory',
          'role_bindings: null\npagination: null\ncache: null\nforms: null\n',
        ),
      );
      for (final entry in cases.entries) {
        final others = cases.keys
            .where((name) => name != entry.key)
            .map((name) => '$name: null\n')
            .join();
        write('missing_${entry.key}.yaml', _v11Spec('inventory', others));
        for (final (index, invalid) in entry.value.indexed) {
          write(
            '${entry.key}_$index.yaml',
            _v11Spec(
              'inventory',
              '$others${entry.key}: ${jsonEncode(invalid)}\n',
            ),
          );
        }
      }
      final before = snapshot();
      for (final path in before.keys.where((path) => path.endsWith('.yaml'))) {
        expect(
          jsonEncode(await run([path], 2)),
          isNot(contains('Withheld_v11_marker')),
        );
      }
      expect(snapshot(), before);
    },
  );

  test(
    'migrates v10 to a create-only v11 candidate preserving prior declarations',
    () async {
      await cli(['init'], 0);
      const input = '.devkit/features/catalog/inventory.yaml';
      const output = 'candidates/inventory.yaml';
      final spec =
          _v10Spec(
                'inventory',
                'role_bindings: [{id: reader, role: Inventory reader, contract_id: "project:lib/store.dart#Reader"}]\n',
              )
              .replaceFirst(
                'presentation: null',
                'presentation: {type: list, title_field: label}',
              )
              .replaceFirst(
                'apis: null',
                'apis: [{id: list_items, contract: inventory_api, operation: listItems}]',
              );
      final source = write(input, spec);
      final sourceBytes = source.readAsBytesSync();
      const inspect = ['feature', 'inspect', 'catalog', 'inventory'];
      final legacy = (await cli(inspect, 0))['data'] as Map;
      for (final field in ['pagination', 'cache', 'forms']) {
        expect(legacy.containsKey(field), isFalse);
      }
      const migrate = [
        'feature',
        'spec',
        'migrate',
        input,
        output,
        '--to',
        '11',
      ];
      final before = snapshot();
      final planned = await cli([...migrate, '--dry-run'], 0);
      expect(snapshot(), before);
      final written = await cli(migrate, 0);
      final bytes = File(p.joinAll([root.path, ...output.split('/')]))
          .readAsBytesSync();
      expect(written['data']['sha256'], {
        output: sha256.convert(bytes).toString(),
      });
      expect(written['data']['sha256'], planned['data']['sha256']);
      expect(jsonDecode(utf8.decode(bytes)), {
        ...(Map.of(legacy)
          ..remove('path')
          ..remove('status')),
        'schema_version': 11,
        'pagination': null,
        'cache': null,
        'forms': null,
      });
      expect(source.readAsBytesSync(), sourceBytes);
      expect((await cli(inspect, 0))['data'], legacy);
      final after = snapshot();
      await cli(migrate, 2);
      expect(snapshot(), after);
    },
  );

  test('round-trips v12 design and implementation requirements', () async {
    await cli(['init'], 0);
    const design = {
      'id': 'empty_layout',
      'role': 'empty_state',
      'requirement': 'Withheld_design_marker.',
    };
    const pending = {
      'id': 'implement_view',
      'requirement': 'Withheld_implementation_marker.',
    };
    for (final (name, designs, tasks, unknownDesign, unknownImplementation)
        in <
          (
            String,
            List<Map<String, Object?>>?,
            List<Map<String, Object?>>?,
            int?,
            int?,
          )
        >[
          ('unknown', null, null, null, null),
          ('none', [], [], 0, 0),
          (
            'partial',
            [
              design,
              {
                'id': 'unknown_role',
                'role': null,
                'requirement': 'Choose component.',
              },
              {
                'id': 'unknown_requirement',
                'role': 'loading',
                'requirement': null,
              },
            ],
            [
              pending,
              {'id': 'unknown_task', 'requirement': null},
            ],
            2,
            1,
          ),
          ('recorded', [design], [pending], 0, 0),
        ]) {
      final draft = '$name.yaml';
      final sections = {
        'design_requirements': designs,
        'pending_implementation': tasks,
      };
      write(
        draft,
        _v12Spec(
          name,
          sections.entries
              .map((entry) => '${entry.key}: ${jsonEncode(entry.value)}\n')
              .join(),
        ),
      );
      final before = snapshot();
      final validation = await run([draft], 0);
      expect(validation['data']['schema_version'], 12);
      expect(
        jsonEncode(validation),
        isNot(matches('Withheld_(design|implementation)_marker|figma.com')),
      );
      expect(snapshot(), before);
      await cli(['feature', 'import', draft], 0);
      final inspected = (await cli([
        'feature',
        'inspect',
        'catalog',
        name,
      ], 0))['data'];
      final stored = (await run(['catalog', name], 0))['data'];
      for (final entry in sections.entries) {
        final evidence = {
          'status': name,
          'entries': entry.value?.length,
          'unknown_entries': entry.key == 'design_requirements'
              ? unknownDesign
              : unknownImplementation,
        };
        expect(validation['data'][entry.key], evidence);
        expect(stored[entry.key], evidence);
        expect(inspected[entry.key], entry.value);
      }
    }
  });

  test(
    'rejects malformed v12 requirements and v12-only fields on v11',
    () async {
      const design = {
        'id': 'loading',
        'role': 'loading_state',
        'requirement': null,
      };
      const task = {'id': 'loading', 'requirement': 'Withheld_marker.'};
      final invalid = <String, List<Object>>{
        'design_requirements': [
          design,
          [design, design],
          [
            {'id': 'loading', 'role': null},
          ],
          [
            {'id': 'loading', 'requirement': null},
          ],
          [
            {...design, 'role': 'loading-state'},
          ],
          [
            {...design, 'role': 1},
          ],
          [
            {...design, 'requirement': []},
          ],
          [
            {...design, 'url': 'Withheld_marker.'},
          ],
        ],
        'pending_implementation': [
          task,
          [task, task],
          [
            {'id': 'loading'},
          ],
          [
            {...task, 'id': 'unsafe/path'},
          ],
          [
            {...task, 'requirement': 1},
          ],
          [
            {...task, 'status': 'done'},
          ],
        ],
      };
      write(
        'legacy.yaml',
        _v11Spec(
          'inventory',
          'pagination: null\ncache: null\nforms: null\ndesign_requirements: null\npending_implementation: null\n',
        ),
      );
      for (final entry in invalid.entries) {
        final others = invalid.keys
            .where((field) => field != entry.key)
            .map((field) => '$field: null\n')
            .join();
        write('missing_${entry.key}.yaml', _v12Spec('inventory', others));
        for (final (index, data) in entry.value.indexed) {
          write(
            '${entry.key}_$index.yaml',
            _v12Spec('inventory', '$others${entry.key}: ${jsonEncode(data)}\n'),
          );
        }
      }
      final before = snapshot();
      for (final name in before.keys.where((name) => name.endsWith('.yaml'))) {
        expect(
          jsonEncode(await run([name], 2)),
          isNot(contains('Withheld_marker')),
        );
      }
      expect(snapshot(), before);
    },
  );

  test(
    'migrates v11 to create-only v12 including local Figma design references',
    () async {
      await cli(['init'], 0);
      const input = '.devkit/features/catalog/inventory.yaml';
      const output = 'candidates/inventory.yaml';
      final source = write(
        input,
        _v11Spec('inventory', '''
pagination: [{id: list_page, mode: page, api_binding: list_items}]
cache: [{id: local_cache, requirement: Keep an offline snapshot.}]
forms: [{id: editor_form, requirement: null}]
''').replaceFirst(
          'presentation: null',
          'presentation: {type: list, title_field: label}',
        ),
      );
      final sourceBytes = source.readAsBytesSync();
      const inspect = ['feature', 'inspect', 'catalog', 'inventory'];
      final legacy = (await cli(inspect, 0))['data'] as Map;
      expect(
        legacy['design_refs'].single['url'],
        'https://www.figma.com/design/a1b2c3/Fixture?node-id=1-2',
      );
      for (final field in ['design_requirements', 'pending_implementation']) {
        expect(legacy.containsKey(field), isFalse);
      }
      const migrate = [
        'feature',
        'spec',
        'migrate',
        input,
        output,
        '--to',
        '12',
      ];
      final before = snapshot();
      final planned = await cli([...migrate, '--dry-run'], 0);
      expect(snapshot(), before);
      final written = await cli(migrate, 0);
      final bytes = File(p.joinAll([root.path, ...output.split('/')]))
          .readAsBytesSync();
      expect(written['data']['sha256'], {
        output: sha256.convert(bytes).toString(),
      });
      expect(written['data']['sha256'], planned['data']['sha256']);
      expect(jsonDecode(utf8.decode(bytes)), {
        ...(Map.of(legacy)
          ..remove('path')
          ..remove('status')),
        'schema_version': 12,
        'design_requirements': null,
        'pending_implementation': null,
      });
      expect(source.readAsBytesSync(), sourceBytes);
      expect((await cli(inspect, 0))['data'], legacy);
      final after = snapshot();
      await cli(migrate, 2);
      expect(snapshot(), after);
    },
  );

  test('rejects malformed v3 typed entries without disclosing field values', () async {
    await cli(['init'], 0);
    const token = 'sk-abcdefghijklmnopqrstuvwxyz';
    const validNavigation =
        '{id: open_inventory, kind: entry, destination: /inventory}';
    const validPermission = '{id: read_inventory, requirement: Read list}';
    const invalid = {
      'missing_navigation': 'permissions: null',
      'missing_permissions': 'navigation: null',
      'navigation_mapping': 'navigation: {}\npermissions: []',
      'permission_mapping': 'navigation: []\npermissions: {}',
      'unknown_kind': 'navigation: [{id: open_inventory, kind: private_kind_marker, destination: /inventory}]\npermissions: null',
      'unknown_id': 'navigation: []\npermissions: [{id: Bad_Permission, requirement: null}]',
      'missing_destination':
          'navigation: [{id: open_inventory, kind: entry}]\npermissions: []',
      'missing_requirement':
          'navigation: []\npermissions: [{id: read_inventory}]',
      'empty_destination': 'navigation: [{id: open_inventory, kind: entry, destination: "  "}]\npermissions: []',
      'extra_permission_field': 'navigation: []\npermissions: [{id: read_inventory, requirement: null, grant: true}]',
      'nontext_permission': 'navigation: []\npermissions: [{id: read_inventory, requirement: true}]',
      'duplicate_navigation':
          'navigation: [$validNavigation, $validNavigation]\npermissions: []',
      'duplicate_permission':
          'navigation: []\npermissions: [$validPermission, $validPermission]',
      'credential_destination':
          'navigation: [{id: open_inventory, kind: entry, destination: $token}]\npermissions: null',
      'credential_permission':
          'navigation: null\npermissions: [{id: read_inventory, requirement: $token}]',
    };
    for (final entry in invalid.entries) {
      write('${entry.key}.yaml', _v3Spec('inventory', '${entry.value}\n'));
    }
    write(
      'v2_typed.yaml',
      '${_v2Spec('inventory', 'profile: null\nprofile_version: null')}navigation: null\npermissions: null\n',
    );
    final before = snapshot();

    for (final name in [...invalid.keys, 'v2_typed']) {
      final validation = await run(['$name.yaml'], 2);
      final imported = await cli(['feature', 'import', '$name.yaml'], 2);
      for (final report in [validation, imported]) {
        expect(jsonEncode(report), isNot(contains(token)));
        expect(jsonEncode(report), isNot(contains('private_kind_marker')));
      }
    }
    expect(snapshot(), before);
  });

  test(
    'previews and creates a normalized v2 candidate without replacing v1',
    () async {
      await cli(['init'], 0);
      const originalPath = '.devkit/features/catalog/inventory.yaml';
      const candidatePath = 'draft space/inventory_v2.yaml';
      const original = '# Author comment.\n$_spec';
      final source = write(originalPath, original);
      final before = snapshot();
      const command = [
        'feature',
        'spec',
        'migrate',
        originalPath,
        candidatePath,
      ];

      final preview = await cli([...command, '--dry-run'], 0);
      final proposed = preview['data'] as Map;
      expect(proposed['files'], [candidatePath]);
      expect(proposed['dry_run'], isTrue);
      expect(snapshot(), before);

      final applied = await cli(command, 0);
      final receipt = applied['data'] as Map;
      expect(receipt['files'], proposed['files']);
      expect(receipt['sha256'], proposed['sha256']);
      expect(receipt['dry_run'], isFalse);
      for (final result in [preview, applied]) {
        expect(jsonEncode(result), isNot(contains('_marker')));
        expect(jsonEncode(result), isNot(contains('figma.com')));
      }

      final candidate = File(
        p.joinAll([root.path, ...candidatePath.split('/')]),
      );
      final bytes = candidate.readAsBytesSync();
      expect(receipt['sha256'], {
        candidatePath: sha256.convert(bytes).toString(),
      });
      expect(jsonDecode(utf8.decode(bytes)), {
        'schema_version': 2,
        'scope': 'catalog',
        'name': 'inventory',
        'type': 'read',
        'profile': null,
        'profile_version': null,
        'requirements': [
          'First_requirement_marker.',
          'Second_requirement_marker.',
        ],
        'acceptance': ['Acceptance_marker.'],
        'unknowns': ['Unknown_marker.'],
        'pending_enhancements': [
          {
            'id': 'check_layout',
            'area': 'ui',
            'reason': 'Enhancement_marker.',
            'required_inputs': [],
          },
        ],
        'design_refs': [
          {
            'url': 'https://www.figma.com/design/a1b2c3/Fixture?node-id=1-2',
            'role': 'empty_state',
          },
        ],
      });
      final validated = await run([candidatePath], 0);
      expect(validated['data'], {
        ..._summary,
        'schema_version': 2,
        'profile': null,
        'profile_version': null,
        'source': 'draft',
      });
      expect((await run(['catalog', 'inventory'], 0))['data'], {
        ..._summary,
        'source': 'stored',
      });
      expect(source.readAsStringSync(), original);

      final after = snapshot();
      await cli(command, 2);
      expect(snapshot(), after);
    },
  );

  test(
    'explicitly migrates v1 and v2 records to create-only v3 candidates',
    () async {
      await cli(['init', '--protect', 'protected'], 0);
      const version = '1.2.3-rc.1+Build.4';
      final fixtures = [
        ('inventory', _spec, null, null),
        (
          'recorded',
          _v2Spec(
            'recorded',
            'profile: catalog_fixture\nprofile_version: $version',
          ),
          'catalog_fixture',
          version,
        ),
        (
          'unknown',
          _v2Spec('unknown', 'profile: null\nprofile_version: null'),
          null,
          null,
        ),
      ];
      for (final (name, specification, profile, profileVersion) in fixtures) {
        final sourcePath = '.devkit/features/catalog/$name.yaml';
        final output = 'draft space/$name.yaml';
        final original = write(sourcePath, '# Author comment.\n$specification');
        final before = snapshot();
        final command = [
          'feature',
          'spec',
          'migrate',
          sourcePath,
          output,
          '--to',
          '3',
        ];
        final inspected =
            (await cli(['feature', 'inspect', 'catalog', name], 0))['data']
                as Map;
        final previous = Map.of(inspected)
          ..remove('path')
          ..remove('status');

        final preview = await cli([...command, '--dry-run'], 0);
        expect(
          preview['data'],
          allOf(containsPair('files', [output]), containsPair('dry_run', true)),
        );
        expect(snapshot(), before);

        final written = await cli(command, 0);
        final receipt = written['data'] as Map;
        expect(receipt['dry_run'], isFalse);
        expect(receipt['sha256'], preview['data']['sha256']);
        final bytes = File(p.joinAll([root.path, ...output.split('/')]))
            .readAsBytesSync();
        expect(receipt['sha256'], {output: sha256.convert(bytes).toString()});
        expect(jsonDecode(utf8.decode(bytes)), {
          ...previous,
          'schema_version': 3,
          'profile': profile,
          'profile_version': profileVersion,
          'navigation': null,
          'permissions': null,
        });
        final validated = (await run([output], 0))['data'] as Map;
        const explicitUnknown = {
          'status': 'unknown',
          'entries': null,
          'unknown_entries': null,
        };
        expect(validated['navigation'], explicitUnknown);
        expect(validated['permissions'], explicitUnknown);
        expect(
          original.readAsStringSync(),
          '# Author comment.\n$specification',
        );
        for (final result in [preview, written]) {
          expect(jsonEncode(result), isNot(contains('_marker')));
          expect(jsonEncode(result), isNot(contains('figma.com')));
        }

        final after = snapshot();
        await cli(command, 2);
        await cli([
          'feature',
          'spec',
          'migrate',
          sourcePath,
          'protected/$name.yaml',
          '--to',
          '3',
          '--dry-run',
        ], 2);
        await cli([
          'feature',
          'spec',
          'migrate',
          output,
          'unexpected.yaml',
          '--to',
          '3',
        ], 2);
        expect(snapshot(), after);
      }
    },
  );

  test('rejects unsafe destinations and ineligible migration sources without writes', () async {
    write('v1.yaml', _spec);
    const prefix = ['feature', 'spec', 'migrate'];
    final uninitialized = snapshot();
    await cli([...prefix, 'v1.yaml', 'candidate.yaml'], 2);
    expect(snapshot(), uninitialized);

    await cli(['init', '--protect', 'protected'], 0);
    write(
      'v2.yaml',
      _v2Spec('inventory', 'profile: null\nprofile_version: null'),
    );
    write('invalid.yaml', 'requirements: [unclosed_migration_marker\n');
    write('existing.yaml', 'Keep this user file.');
    final before = snapshot();
    for (final (input, output) in [
      ('v1.yaml', 'existing.yaml'),
      ('v1.yaml', '../outside.yaml'),
      ('v1.yaml', 'protected/candidate.yaml'),
      ('v1.yaml', '.devkit/features/catalog/candidate.yaml'),
      ('v1.yaml', '.DevKit/Features/catalog/candidate.yaml'),
      ('v1.yaml', '.devkit/features'),
      ('../v1.yaml', 'candidate.yaml'),
      ('invalid.yaml', 'candidate.yaml'),
      ('v2.yaml', 'candidate.yaml'),
    ]) {
      final result = await cli([...prefix, input, output], 2);
      expect(jsonEncode(result), isNot(contains('unclosed_migration_marker')));
    }
    await cli([
      ...prefix,
      'v1.yaml',
      'protected/candidate.yaml',
      '--dry-run',
    ], 2);
    expect(snapshot(), before);
  });

  test('validates and imports ordinary short YAML aliases', () async {
    const requirement = 'List items using the project callback.';
    write('aliased.yaml', _aliasedSpec(requirement, 2));
    final before = snapshot();
    final validated = await run(['aliased.yaml'], 0);
    expect((validated['data'] as Map)['requirements'], 2);
    expect(snapshot(), before);

    await cli(['init'], 0);
    await cli(['feature', 'import', 'aliased.yaml'], 0);
    final recorded = await cli([
      'feature',
      'inspect',
      'catalog',
      'inventory',
    ], 0);
    expect((recorded['data'] as Map)['requirements'], [
      requirement,
      requirement,
    ]);
  });

  test(
    'rejects excessive expanded YAML alias text without publishing',
    () async {
      await cli(['init'], 0);
      const marker = 'expanded_text_marker';
      final source = write(
        'aliased.yaml',
        _aliasedSpec('$marker${'x' * (1024 * 1024)}', 17),
      );
      expect(source.lengthSync(), lessThan(16 * 1024 * 1024));
      final before = snapshot();

      final validation = await run(['aliased.yaml'], 2);
      final imported = await cli(['feature', 'import', 'aliased.yaml'], 2);
      final migrated = await cli([
        'feature',
        'spec',
        'migrate',
        'aliased.yaml',
        'candidate.yaml',
      ], 2);
      for (final result in [validation, imported, migrated]) {
        expect(result['message'], 'Expanded document text exceeds its limit.');
        expect(jsonEncode(result), isNot(contains(marker)));
      }
      expect(snapshot(), before);
    },
  );

  test(
    'rejects normalized JSON with excessive escaped output before publishing',
    () async {
      await cli(['init'], 0);
      const marker = 'escaped_text_marker';
      const copies = 11;
      final source = write(
        'escaped.yaml',
        _aliasedSpec('$marker${r'\x01' * (256 * 1024)}', copies),
      );
      expect(source.lengthSync(), lessThan(16 * 1024 * 1024));
      final before = snapshot();

      final validation = await run(['escaped.yaml'], 0);
      expect((validation['data'] as Map)['requirements'], copies);
      final imported = await cli(['feature', 'import', 'escaped.yaml'], 2);
      final migrated = await cli([
        'feature',
        'spec',
        'migrate',
        'escaped.yaml',
        'candidate.yaml',
      ], 2);
      for (final result in [imported, migrated]) {
        expect(
          result['message'],
          'Normalized feature specification exceeds the document size limit.',
        );
        expect(jsonEncode(result), isNot(contains(marker)));
      }
      expect(snapshot(), before);
    },
  );
}

const _summary = {
  'valid': true,
  'validation_scope': 'schema',
  'schema_version': 1,
  'scope': 'catalog',
  'name': 'inventory',
  'type': 'read',
  'requirements': 2,
  'acceptance': 1,
  'unknowns': 1,
  'pending_enhancements': 1,
};

const _spec = '''
schema_version: 1
scope: catalog
name: inventory
type: read
requirements: [First_requirement_marker., Second_requirement_marker.]
acceptance: [Acceptance_marker.]
unknowns: [Unknown_marker.]
pending_enhancements:
  - id: check_layout
    area: ui
    reason: Enhancement_marker.
design_refs:
  - url: https://www.figma.com/design/a1b2c3/Fixture?node-id=1-2
    role: empty_state
''';

String _v2Spec(String name, String provenance) => _spec
    .replaceFirst('schema_version: 1', 'schema_version: 2\n$provenance')
    .replaceFirst('name: inventory', 'name: $name');

String _v3Spec(
  String name,
  String sections, {
  String provenance = 'profile: null\nprofile_version: null',
}) =>
    '${_v2Spec(name, provenance).replaceFirst('schema_version: 2', 'schema_version: 3')}$sections';

String _v4Spec(String name, String apis) => _v3Spec(
  name,
  'navigation: null\npermissions: null\n$apis',
).replaceFirst('schema_version: 3', 'schema_version: 4');

String _v5Spec(String name, String businessRules) => _v4Spec(
  name,
  'apis: null\n$businessRules',
).replaceFirst('schema_version: 4', 'schema_version: 5');

String _v6Spec(String name, String relatedFeatures) => _v5Spec(
  name,
  'business_rules: null\n$relatedFeatures',
).replaceFirst('schema_version: 5', 'schema_version: 6');

String _v7Spec(String name, String tests) => _v6Spec(
  name,
  'related_features: null\n$tests',
).replaceFirst('schema_version: 6', 'schema_version: 7');

String _v8Spec(String name, String guidanceVersions) => _v7Spec(
  name,
  'tests: null\n$guidanceVersions',
).replaceFirst('schema_version: 7', 'schema_version: 8');

String _v9Spec(String name, String presentation) => _v8Spec(
  name,
  'skill_versions: null\nrule_versions: null\n$presentation',
).replaceFirst('schema_version: 8', 'schema_version: 9');

String _v10Spec(String name, String roleBindings) => _v9Spec(
  name,
  'presentation: null\n$roleBindings',
).replaceFirst('schema_version: 9', 'schema_version: 10');

String _v11Spec(String name, String sections) => _v10Spec(
  name,
  'role_bindings: null\n$sections',
).replaceFirst('schema_version: 10', 'schema_version: 11');

String _v12Spec(String name, String sections) => _v11Spec(
  name,
  'pagination: null\ncache: null\nforms: null\n$sections',
).replaceFirst('schema_version: 11', 'schema_version: 12');

String _aliasedSpec(String scalar, int copies) =>
    '''
schema_version: 1
scope: catalog
name: inventory
type: read
requirements:
  - &requirement "$scalar"
${List.filled(copies - 1, '  - *requirement').join('\n')}
acceptance: [Show an empty state.]
''';
