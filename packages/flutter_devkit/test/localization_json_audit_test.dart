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

  Future<Map<String, dynamic>> run(List<String> arguments, int expected) async {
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
      'audit',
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
    },
  );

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
