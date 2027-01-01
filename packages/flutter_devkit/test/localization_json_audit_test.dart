import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  const adapter = 'easy-localization-json';
  const source = 'assets/translations/en.json';
  const arabic = 'assets/translations/ar.json';
  const french = 'assets/translations/fr.json';
  late Directory root;

  File file(String relative) =>
      File(p.joinAll([root.path, ...relative.split('/')]));

  File write(String relative, String text) {
    final output = file(relative);
    output.parent.createSync(recursive: true);
    return output..writeAsStringSync(text);
  }

  void catalog(String relative, Object? data) =>
      write(relative, jsonEncode(data));

  String digest(File input) =>
      sha256.convert(input.readAsBytesSync()).toString();

  Map<String, String> snapshot() => {
    for (final entry in root.listSync(recursive: true, followLinks: false))
      entry.path: switch (entry) {
        File() => digest(entry),
        Link() => entry.targetSync(),
        _ => 'directory',
      },
  };

  Future<Map<String, dynamic>> run(
    List<String> arguments,
    int expected, {
    String operation = 'audit',
  }) async {
    final before = snapshot();
    final stdout = StringBuffer();
    final stderr = StringBuffer();
    final exit = await DevKitCli(stdout: stdout, stderr: stderr).run([
      '--project',
      root.path,
      '--json',
      '--offline',
      '--no-ai',
      'l10n',
      operation,
      ...arguments,
    ]);
    expect(exit, expected, reason: '$stdout\n$stderr');
    expect(stdout.toString(), isNot(contains('Private')));
    expect(stderr.toString(), isNot(contains('Private')));
    expect(snapshot(), before);
    return (jsonDecode(stdout.toString()) as Map)['data']
        as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> audit(List<String> destinations, int expected) =>
      run(['--adapter', adapter, source, ...destinations], expected);

  Future<Map<String, dynamic>> duplicates(
    List<String> arguments,
    int expected,
  ) => run(
    ['--adapter', adapter, ...arguments],
    expected,
    operation: 'duplicates',
  );

  Map target(Map<String, dynamic> data, String path) =>
      (data['targets'] as List).cast<Map>().singleWhere(
        (row) => row['path'] == path,
      );

  setUp(
    () => root = Directory.systemTemp.createTempSync('devkit JSON catalogs '),
  );
  tearDown(() => root.deleteSync(recursive: true));

  test(
    'audits explicit nested catalogs with SDK top-level dotted precedence',
    () async {
      catalog(source, {
        'cart': {
          'title': 'Private shadowed source',
          'count': 'Private source count',
          'checkout': 'Private source checkout',
        },
        'cart.title': 'Private shared canonical title',
        'brand': 'Private source brand',
      });
      final arabicMessages = {
        'cart': {'title': 'Private shadowed target', 'count': ' \t\n'},
        'cart.title': 'Private shared canonical title',
        'brand': 'علامة',
        'old': {'label': 'Private obsolete'},
      };
      catalog(arabic, arabicMessages);
      catalog(french, {
        'cart': {
          'title': 'Private shared canonical title',
          'checkout': 'Commande',
        },
        'cart.title': 'Panier',
        'cart.count': 'Quantité',
        'brand': 'Marque',
      });

      final data = await audit([arabic, french], 3);
      expect(data['adapter'], adapter);
      expect(data['status'], 'failed');
      expect(data['counts'], {'targets': 2, 'errors': 1, 'warnings': 3});
      expect(
        data['source'],
        allOf(
          containsPair('path', source),
          containsPair('sha256', digest(file(source))),
        ),
      );
      final missing = target(data, arabic);
      expect(missing['sha256'], digest(file(arabic)));
      expect(missing['status'], 'failed');
      expect(missing['counts'], {
        'messages': 4,
        'present': 3,
        'missing': 1,
        'untranslated_candidates': 2,
        'obsolete_candidates': 1,
      });
      expect(
        missing['findings'],
        unorderedEquals([
          {
            'key': 'cart.checkout',
            'kind': 'missing_translation',
            'status': 'failed',
            'severity': 'error',
          },
          for (final (key, reason) in [
            ('cart.count', 'blank'),
            ('cart.title', 'identical_to_source'),
          ])
            {
              'key': key,
              'kind': 'untranslated_candidate',
              'reason': reason,
              'status': 'review_required',
              'severity': 'warning',
            },
          {
            'key': 'old.label',
            'kind': 'obsolete_key_candidate',
            'status': 'review_required',
            'severity': 'warning',
          },
        ]),
      );
      final clean = target(data, french);
      expect(clean['sha256'], digest(file(french)));
      expect(clean['status'], 'passed');
      expect(clean['findings'], isEmpty);
      expect(jsonEncode(data), isNot(contains('علامة')));
      expect(await audit([arabic, french], 3), data);
      expect((await audit([french], 0))['status'], 'passed');

      catalog(arabic, {...arabicMessages, 'cart.checkout': 'الدفع'});
      final review = await audit([arabic], 4);
      expect(review['status'], 'review_required');
      expect(review['counts'], {'targets': 1, 'errors': 0, 'warnings': 3});
    },
  );

  test(
    'requires an explicit JSON adapter and preserves the legacy ARB alias',
    () async {
      catalog(source, {
        'cart': {'title': 'Private source'},
      });
      catalog(arabic, {
        'cart': {'title': 'Private target'},
      });
      await run([source, arabic], 2);
      await run(['--adapter', 'json', source, arabic], 2);
      await run(['--adapter', adapter, source], 2);

      catalog('app_en.arb', {'@@locale': 'en', 'greeting': 'Private source'});
      catalog('app_fr.arb', {'@@locale': 'fr', 'greeting': 'Private target'});
      final legacy = await run(['app_en.arb', 'app_fr.arb'], 0);
      expect(legacy['source'], {
        'path': 'app_en.arb',
        'locale': 'en',
        'message_count': 1,
      });
      expect(
        await run(['--adapter', 'flutter-arb', 'app_en.arb', 'app_fr.arb'], 0),
        legacy,
      );
      await run([
        '--adapter',
        'flutter-arb',
        '--check-placeholders',
        'app_en.arb',
        'app_fr.arb',
      ], 2);
    },
  );

  test(
    'checks simple positional and named tokens only when requested',
    () async {
      catalog(source, {
        'checkout': {
          'confirm': 'Private {} {Customer} {name} {name}',
          'display': 'Private {first} {last} {last} {} {not a token}',
        },
      });
      catalog(french, {
        'checkout.confirm': 'Confirmer {} {} {customer} {name} {extra}',
        'checkout.display': 'Afficher {} {last} {first} {first} {not-a-token}',
      });
      final ordinary = await audit([french], 0);
      expect(target(ordinary, french)['counts'], {
        'messages': 2,
        'present': 2,
        'missing': 0,
        'untranslated_candidates': 0,
        'obsolete_candidates': 0,
      });
      expect(target(ordinary, french)['findings'], isEmpty);

      final data = await run([
        '--adapter',
        adapter,
        '--check-placeholders',
        source,
        french,
      ], 4);
      final checked = target(data, french);
      expect(data['status'], 'review_required');
      expect(data['counts'], {
        'targets': 1,
        'errors': 0,
        'warnings': 1,
        'placeholder_mismatches': 1,
      });
      final counts = checked['counts'] as Map;
      expect(counts['placeholder_comparisons'], 2);
      expect(counts['placeholder_mismatches'], 1);
      final finding = (checked['findings'] as List).single as Map;
      expect(finding, containsPair('key', 'checkout.confirm'));
      expect(finding, containsPair('kind', 'placeholder_mismatch'));
      expect(finding, containsPair('severity', 'warning'));
      expect(finding, containsPair('status', 'review_required'));
      expect(finding['source_positional'], 1);
      expect(finding['target_positional'], 2);
      expect(finding['missing_named_count'], 1);
      expect(finding['missing_named'], ['Customer']);
      expect(finding['added_named_count'], 2);
      expect(finding['added_named'], ['customer', 'extra']);
      expect(jsonEncode(data), isNot(contains('Confirmer')));
      expect(
        await run([
          source,
          french,
          '--adapter',
          adapter,
          '--check-placeholders',
        ], 4),
        data,
      );
      expect(await audit([french], 0), ordinary);
    },
  );

  test(
    'bounds named evidence and skips comparisons for missing or blank leaves',
    () async {
      final missingNames = [
        for (var i = 0; i < 11; i++) 'old${i.toString().padLeft(2, '0')}',
      ];
      final addedNames = [
        for (var i = 0; i < 12; i++) 'new${i.toString().padLeft(2, '0')}',
      ];
      String tokens(List<String> names) =>
          names.reversed.map((name) => '{$name}').join(' ');
      catalog(source, {
        'summary': 'Private ${tokens(missingNames)} {} {} {kept}',
        'missing': 'Private {} {absent}',
        'targetBlank': 'Private {} {blank}',
        'sourceBlank': '  ',
      });
      catalog(arabic, {
        'summary': 'ملخص ${tokens(addedNames)} {} {kept} {kept}',
        'targetBlank': ' \t\n',
        'sourceBlank': 'عنوان {} {uncompared}',
      });

      final data = await run([
        '--adapter',
        adapter,
        '--check-placeholders',
        source,
        arabic,
      ], 3);
      expect(data['counts'], {
        'targets': 1,
        'errors': 1,
        'warnings': 2,
        'placeholder_mismatches': 1,
      });
      final checked = target(data, arabic);
      final counts = checked['counts'] as Map;
      expect(counts['placeholder_comparisons'], 1);
      expect(counts['placeholder_mismatches'], 1);
      final findings = (checked['findings'] as List).cast<Map>();
      expect(
        {for (final row in findings) row['key']: row['kind']},
        {
          'missing': 'missing_translation',
          'summary': 'placeholder_mismatch',
          'targetBlank': 'untranslated_candidate',
        },
      );
      expect(findings, hasLength(3));
      final mismatch = findings.singleWhere(
        (row) => row['kind'] == 'placeholder_mismatch',
      );
      expect(mismatch['source_positional'], 2);
      expect(mismatch['target_positional'], 1);
      expect(mismatch['missing_named_count'], missingNames.length);
      expect(mismatch['added_named_count'], addedNames.length);
      expect(mismatch['missing_named'], missingNames.take(8).toList());
      expect(mismatch['added_named'], addedNames.take(8).toList());
      expect(jsonEncode(data), isNot(contains('ملخص')));
    },
  );

  test(
    'groups exact nonblank values within each asset only on request',
    () async {
      catalog(source, {
        'title': 'Private canonical',
        'cart.title': 'Private canonical',
        'cart': {'title': 'Private shadowed', 'label': 'Private shadowed'},
        'spaced': 'Private canonical ',
        'case': 'Private Canonical',
        'blank': ' \t',
        'empty': ' \t',
      });
      catalog(french, {'title': 'Private canonical'});

      final ordinary = await duplicates([source], 0);
      expect(ordinary['adapter'], adapter);
      expect(ordinary['status'], 'passed');
      expect(ordinary['counts'], {'catalogs': 1, 'errors': 0, 'warnings': 0});
      final row = (ordinary['catalogs'] as List).single as Map;
      expect(row['path'], source);
      expect(row['sha256'], digest(file(source)));
      expect(row['duplicate_entries'], 0);
      expect(row['duplicate_keys'], isEmpty);
      expect(row, isNot(contains('duplicate_values')));

      final args = ['--include-values', source, french];
      final data = await duplicates(args, 4);
      expect(data['status'], 'review_required');
      expect(data['counts'], {'catalogs': 2, 'errors': 0, 'warnings': 1});
      final rows = (data['catalogs'] as List).cast<Map>();
      expect(rows, hasLength(2));
      expect(rows.first['duplicate_values'], {
        'status': 'complete',
        'group_count': 1,
        'groups': [
          {
            'keys': ['cart.title', 'title'],
          },
        ],
      });
      expect(rows.last['path'], french);
      expect(rows.last['sha256'], digest(file(french)));
      expect(rows.last['duplicate_values'], {
        'status': 'complete',
        'group_count': 0,
        'groups': [],
      });
      expect(await duplicates(args, 4), data);
    },
  );

  test(
    'counts decoded root and nested duplicates and withholds ambiguous groups',
    () async {
      const text =
          r'{"label":"Private 🛒 {\"label\":1}","lab\u0065l":"Private second","label":"Private last",'
          r'"cart":{"title":"Private first","\u0074itle" : "Private last"},'
          r'"other":{"title":"Private other"}}';
      write(source, text);
      catalog(arabic, {'first': 'Private shared', 'last': 'Private shared'});

      final ordinary = await duplicates([source], 3);
      final row = (ordinary['catalogs'] as List).single as Map;
      expect(row['sha256'], digest(file(source)));
      expect(row['duplicate_entries'], 3);
      expect(row['duplicate_keys'], [
        {'key': 'label', 'offset_utf16': text.indexOf(r'"lab\u0065l"')},
        {'key': 'label', 'offset_utf16': text.lastIndexOf('"label"')},
        {'key': 'title', 'offset_utf16': text.indexOf(r'"\u0074itle"')},
      ]);
      expect(row, isNot(contains('duplicate_values')));

      final data = await duplicates(['--include-values', source, arabic], 3);
      expect(data['status'], 'failed');
      expect(data['counts'], {'catalogs': 2, 'errors': 3, 'warnings': 1});
      final rows = (data['catalogs'] as List).cast<Map>();
      expect(rows.first['duplicate_entries'], 3);
      expect(rows.first['duplicate_values'], {
        'status': 'partial',
        'reason': 'duplicate_keys',
      });
      expect(rows.last['duplicate_values'], containsPair('group_count', 1));
      await audit([arabic], 2);
    },
  );

  test(
    'bounds duplicate key locations and retains full error totals',
    () async {
      final key = 'Private'.padRight(257, 'x');
      final titles = List.filled(131, '"title":"Private"').join(',');
      write(source, '{"$key":"a","$key":"b",$titles}');
      final data = await duplicates([source], 3);
      expect(data['counts'], {'catalogs': 1, 'errors': 131, 'warnings': 0});
      final row = (data['catalogs'] as List).single as Map;
      expect(row['duplicate_entries'], 131);
      expect(row['duplicate_keys'], hasLength(128));
      expect(row['entries_omitted'], 3);
    },
  );

  test('bounds duplicate value keys while counting omitted groups', () async {
    catalog(source, {
      for (var i = 129; i >= 0; i--) 'key$i': 'Private first group',
      'z1': 'Private second group',
      'z2': 'Private second group',
    });
    final data = await duplicates(['--include-values', source], 4);
    expect(data['counts'], {'catalogs': 1, 'errors': 0, 'warnings': 2});
    final row = (data['catalogs'] as List).single as Map;
    final values = row['duplicate_values'] as Map;
    expect(values['group_count'], 2);
    expect(values['groups_omitted'], 1);
    final group = (values['groups'] as List).single as Map;
    expect(group['keys'], hasLength(128));
    expect(group['keys_omitted'], 2);
  });

  test('requires explicit safe distinct JSON assets for duplicates', () async {
    catalog(source, {'title': 'Private source'});
    catalog('app.arb', {'title': 'Private other'});
    await run([source], 2, operation: 'duplicates');
    await run(['--adapter', 'json', source], 2, operation: 'duplicates');
    for (final args in [
      <String>[],
      ['--include-values'],
      ['--check-placeholders', source],
      [source, source],
      [source, source.toUpperCase()],
      [file(source).absolute.path],
      ['../outside.json'],
      ['app.arb'],
      ['missing.json'],
    ]) {
      await duplicates(args, 2);
    }
    if (!Platform.isWindows) {
      Link(file('linked.json').path).createSync(file(source).path);
      await duplicates(['linked.json'], 2);
    }
    for (final invalid in [
      '{"title":"Private unfinished"',
      '{"cart":{"bad.key":"Private nested"}}',
      '{"cart":{"title":42}}',
    ]) {
      write(arabic, invalid);
      await duplicates(['--include-values', source, arabic], 2);
    }
  });

  test('accepts at most 64 explicit JSON assets for duplicates', () async {
    final paths = [for (var i = 0; i < 65; i++) 'asset$i.json'];
    for (final path in paths) {
      catalog(path, {'title': 'Private same across assets'});
    }
    final data = await duplicates(['--include-values', ...paths.take(64)], 0);
    expect(data['catalogs'], hasLength(64));
    await duplicates(paths, 2);
  });

  test('bounds expanded nested paths in audit and duplicates', () async {
    catalog(source, {'title': 'Private source'});
    catalog(arabic, {
      'a' * 65536: {for (var i = 0; i < 140; i++) 'key$i': 'Private leaf'},
    });
    await audit([arabic], 2);
    await duplicates([arabic], 2);
  });

  test('rejects forbidden literal segments, duplicate keys and nonstring leaves', () async {
    catalog(source, {
      'cart': {'title': 'Private source'},
    });
    for (final invalid in [
      '{"cart":',
      '["Private list"]',
      '{"cart":{"deep.title":"Private dotted nested key"}}',
      r'{"cart.title":"Private original","cart.\u0074itle":"Private duplicate"}',
      r'{"cart":{"title":"Private original","\u0074itle":"Private duplicate"}}',
      '{"cart":{"title":["Private array"]}}',
      '{"cart":{"title":null}}',
      '{"cart":{"title":42}}',
      '{"cart":{"title":false}}',
      '${'{"nested":' * 33}{"title":"Private deep leaf"}${'}' * 33}',
      '{"title":"Private ${'x' * (1024 * 1024)}"}',
    ]) {
      write(arabic, invalid);
      await audit([arabic], 2);
    }
    file(arabic).writeAsBytesSync([0xff, 0xfe]);
    await audit([arabic], 2);
    catalog(arabic, {
      'cart': {'title': 'Private target'},
    });
    write(source, '{"cart":{"deep.title":"Private invalid source"}}');
    await audit([arabic], 2);
  });

  test('refuses duplicate, missing, unsafe and linked asset paths', () async {
    catalog(source, {'title': 'Private source'});
    catalog(arabic, {'title': 'Private target'});
    Directory(file('assets/folder.json').path).createSync();
    for (final paths in [
      [source],
      [arabic, arabic],
      [arabic, arabic.toUpperCase()],
      [file(arabic).absolute.path],
      ['../outside.json'],
      ['assets/../outside.json'],
      ['.git/locales.json'],
      ['assets/missing.json'],
      ['assets/folder.json'],
    ]) {
      await audit(paths, 2);
    }
    if (!Platform.isWindows) {
      Link(file('linked.json').path).createSync(file(arabic).path);
      Link(file('linked').path).createSync(file(arabic).parent.path);
      await audit(['linked.json'], 2);
      await audit(['linked/ar.json'], 2);
    }
  });

  test(
    'bounds reported findings while retaining exact error and warning totals',
    () async {
      catalog(source, {
        'page': {for (var i = 0; i < 140; i++) 'key$i': 'Private source'},
      });
      catalog(arabic, {
        'old': {for (var i = 0; i < 9; i++) 'key$i': 'Private obsolete'},
      });
      final data = await audit([arabic], 3);
      expect(data['counts'], {'targets': 1, 'errors': 140, 'warnings': 9});
      final limited = target(data, arabic);
      expect(limited['counts'], {
        'messages': 9,
        'present': 0,
        'missing': 140,
        'untranslated_candidates': 0,
        'obsolete_candidates': 9,
      });
      expect(limited['findings'], hasLength(128));
      expect(limited['findings_omitted'], 21);
      expect(await audit([arabic], 3), data);
    },
  );
}
