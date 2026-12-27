import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:flutter_devkit/src/localization.dart';
import 'package:flutter_devkit/src/project.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;
  late LocalizationService localization;

  File write(String relative, String data) {
    final file = File(p.joinAll([root.path, ...relative.split('/')]));
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(data);
    return file;
  }

  void catalog(String path, Map<String, Object?> data) {
    write(path, jsonEncode(data));
  }

  List<Map<String, Object?>> targets(Map<String, Object?> result) =>
      result['targets']! as List<Map<String, Object?>>;

  Future<Map<String, dynamic>> runCli(List<String> args, int expected) async {
    final stdout = StringBuffer();
    final stderr = StringBuffer();
    final exit = await DevKitCli(
      stdout: stdout,
      stderr: stderr,
    ).run(['--project', root.path, '--json', '--offline', '--no-ai', ...args]);
    expect(exit, expected, reason: '$stdout\n$stderr');
    return jsonDecode(stdout.toString()) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> runL10n(List<String> args, int expected) =>
      runCli(['l10n', ...args], expected);

  String digest(File file) => sha256.convert(file.readAsBytesSync()).toString();

  List<String> addApproval(Map preview) => [
    '--expect-configuration',
    preview['configuration_sha256'] as String,
    '--expect-baseline',
    preview['baseline_sha256'] as String,
    '--expect-candidate',
    preview['candidate_sha256'] as String,
  ];

  const add = ['add', 'reviewSummary', 'drafts/message.json'];

  setUp(() {
    root = Directory.systemTemp.createTempSync('devkit ARB fixture ');
    localization = LocalizationService(Project.find(path: root.path));
  });

  tearDown(() => root.deleteSync(recursive: true));

  test(
    'validates nested Flutter message choices, dates and escaped text',
    () async {
      final config = write('l10n.yaml', 'use-escaping: true\n');
      final source = write(
        'lib/l10n/app_en.arb',
        jsonEncode({
          'summary':
              "'{example}' It''s {count, plural, =0 {Nothing} one {{name} "
              "arrives {day, date, ::yMd}} other {{count} "
              "{direction, select, left {{name} leaves {day, time, ::Hm}} other {entries}}}}",
          '@summary': {
            'placeholders': {
              'count': {'type': 'int'},
              'direction': {'type': 'String'},
              'day': {'type': 'DateTime'},
            },
          },
        }),
      );
      final target = write(
        'lib/l10n/app_fr.arb',
        jsonEncode({
          'summary':
              "'{exemple}' {count, plural, =0 {Rien} one {{day, date, ::yMd} "
              "{name} arrive} other {{direction, select, left {{name} part} other "
              "{{day, time, ::Hm}}} {count}}}",
        }),
      );
      final before = {
        for (final file in [config, source, target])
          file: file.readAsBytesSync(),
      };

      final result = await runL10n(['validate'], 0);
      final data = result['data'] as Map;
      expect(data['message_validation'], {
        'status': 'static_subset',
        'use_escaping': true,
      });
      expect(
        (data['source'] as Map)['message_validation'],
        containsPair('messages_parsed', 1),
      );
      expect(
        ((data['targets'] as List).single as Map)['message_validation'],
        containsPair('placeholder_comparisons', 1),
      );
      expect(jsonEncode(result), isNot(contains('exemple')));
      for (final entry in before.entries) {
        expect(entry.key.readAsBytesSync(), entry.value);
      }
    },
  );

  test(
    'reports malformed choices and nesting without echoing translations',
    () async {
      write('l10n.yaml', 'use-escaping: true\n');
      const messages = {
        'duplicates': '{n, plural, other {One private wording} other {Another private wording}}',
        'duplicatesExact': '{n, plural, one {First} =1 {Second} other {Many}}',
        'missingOther': '{g, select, male {He}}',
        'badNesting': '{n, plural, other {{name}}',
        'outerClose': 'Missing opening brace }',
        'unmatchedQuote': "A private quote 'unmatched",
        'invalidPlural': '{n, plural, =99 {Unknown} other {Rest}}',
      };
      catalog('lib/l10n/app_en.arb', {
        for (final key in messages.keys) key: 'Template',
      });
      catalog('lib/l10n/app_fr.arb', messages);
      final result = await runL10n(['validate'], 3);
      final target =
          (((result['data'] as Map)['targets'] as List).single
                  as Map)['message_validation']
              as Map;
      expect(target['errors'], messages.length);
      expect(
        {
          for (final finding in (target['findings'] as List).cast<Map>())
            finding['key']: finding['reason'],
        },
        {
          'badNesting': 'missing_closing_brace',
          'duplicates': 'duplicate_choice',
          'duplicatesExact': 'duplicate_choice',
          'invalidPlural': 'unsupported_exact_plural_choice',
          'missingOther': 'missing_other_choice',
          'outerClose': 'unexpected_closing_brace',
          'unmatchedQuote': 'unmatched_quote',
        },
      );
      expect(jsonEncode(result), isNot(contains('private')));
    },
  );

  test(
    'checks typed placeholder compatibility and flags usage for review',
    () async {
      write('l10n.yaml', '');
      catalog('lib/l10n/app_en.arb', {
        'greeting': 'Hello {name}',
        'counter': '{count, plural, other {{count} flags}}',
        'inferred': '{quantity, plural, other {Items}}',
        'date': '{stamp, date, ::yMd}',
        '@date': {
          'placeholders': {
            'stamp': {'type': 'DateTime'},
          },
        },
      });
      catalog('lib/l10n/app_fr.arb', {
        'greeting': 'Bonjour {person}',
        'counter': '{count, select, other {Des drapeaux}}',
        'inferred': '{quantity}',
        '@inferred': {
          'placeholders': {
            'quantity': {'type': 'String'},
          },
        },
        'date': '{stamp}',
        '@date': {
          'placeholders': {
            'stamp': {'type': 'String'},
          },
        },
      });
      final result = await runL10n(['validate'], 3);
      final syntax =
          (((result['data'] as Map)['targets'] as List).single
                  as Map)['message_validation']
              as Map;
      expect(syntax['placeholder_comparisons'], 4);
      expect(syntax['errors'], 3);
      expect(syntax['review_items'], 1);
      final findings = (syntax['findings'] as List).cast<Map>();
      expect(findings.map((finding) => finding['kind']), [
        'placeholder_type_conflict',
        'placeholder_type_conflict',
        'placeholder_usage_changed',
        'placeholder_type_conflict',
      ]);
      expect(findings.first, {
        'kind': 'placeholder_type_conflict',
        'key': 'counter',
        'placeholder': 'count',
        'severity': 'error',
        'status': 'failed',
      });
      expect(findings[2], containsPair('missing_placeholders', ['name']));
      expect(findings[2], containsPair('added_placeholders', ['person']));
    },
  );

  test('reports structural role changes without flagging compatible choice variants', () async {
    final config = write('l10n.yaml', '');
    const compound =
        '{delivery, select, pickup {{count, plural, '
        'one {Private parcel} other {{count} Private parcels}}} '
        'other {Private delivery fallback}}';
    const metadata = {
      'placeholders': {
        'delivery': {'type': 'String'},
        'count': {'type': 'int'},
      },
    };
    final source = write(
      'lib/l10n/app_en.arb',
      jsonEncode({
        'inlineDate': 'Private date {stamp, date, ::yMd}',
        '@inlineDate': {
          'placeholders': {
            'stamp': {'type': 'DateTime'},
          },
        },
        'introducedSelect': 'Private {status}',
        '@introducedSelect': {
          'placeholders': {
            'status': {'type': 'String'},
          },
        },
        'nestedDowngrade': compound,
        '@nestedDowngrade': metadata,
        'preservedRoles': compound,
        '@preservedRoles': metadata,
      }),
    );
    final target = write(
      'lib/l10n/app_ar.arb',
      jsonEncode({
        'inlineDate': 'Private date {stamp}',
        'introducedSelect':
            '{status, select, ready {Private ready} other {Private unknown}}',
        'nestedDowngrade': 'Private {delivery}: {count}',
        'preservedRoles':
            'Private {delivery}: {delivery, select, pickup {{count, plural, '
            'zero {لا طرود} one {طرد واحد} two {طردان} few {{count} طرود} '
            'many {{count} طردًا} other {{count} طرد}}} '
            'dropoff {Private nearby delivery} '
            'other {Private alternate fallback}}',
      }),
    );
    final before = {
      for (final file in [config, source, target]) file: file.readAsBytesSync(),
    };

    final result = await runL10n(['validate'], 4);
    final data = result['data'] as Map<String, dynamic>;
    expect(data['status'], 'review_required');
    final syntax =
        ((data['targets'] as List).single as Map)['message_validation'] as Map;
    expect(syntax['placeholder_comparisons'], 4);
    expect(syntax['errors'], 0);
    expect(syntax['review_items'], 4);
    expect(syntax['findings'], [
      for (final (key, placeholder, previous, current) in [
        ('inlineDate', 'stamp', ['dateTime'], ['value']),
        ('introducedSelect', 'status', ['value'], ['select']),
        ('nestedDowngrade', 'count', ['plural'], ['value']),
        ('nestedDowngrade', 'delivery', ['select'], ['value']),
      ])
        {
          'kind': 'placeholder_role_changed',
          'key': key,
          'severity': 'warning',
          'status': 'review_required',
          'placeholder': placeholder,
          'source_roles': previous,
          'target_roles': current,
        },
    ]);
    expect(jsonEncode(result), isNot(contains('Private')));
    expect(jsonEncode(result), isNot(contains('طرود')));
    expect((await runL10n(['validate'], 4))['data'], data);
    for (final entry in before.entries) {
      expect(entry.key.readAsBytesSync(), entry.value);
    }
  });

  test('keeps unsupported message grammar and relaxed syntax pending', () async {
    final config = write('l10n.yaml', '');
    final deep =
        '${List.filled(35, '{n, plural, other {').join()}text${List.filled(35, '}}').join()}';
    catalog('lib/l10n/app_en.arb', {'rank': 'Position', 'deep': 'Depth'});
    catalog('lib/l10n/app_fr.arb', {
      'rank': '{n, selectordinal, one {First} other {Else}}',
      'deep': deep,
    });
    final pending = await runL10n(['validate'], 4);
    final syntax =
        (((pending['data'] as Map)['targets'] as List).single
                as Map)['message_validation']
            as Map;
    expect(syntax['review_items'], 2);
    expect(
      (syntax['findings'] as List).cast<Map>().map(
        (finding) => finding['reason'],
      ),
      ['nesting_limit', 'selectordinal_unavailable'],
    );
    config.writeAsStringSync('relax-syntax: true\n');
    final relaxed = await runL10n(['validate'], 4);
    expect((relaxed['data'] as Map)['gaps'], [
      {'kind': 'relaxed_icu_syntax_unverified'},
    ]);
    config.writeAsStringSync('use-escaping: "true"\n');
    await runL10n(['validate'], 2);
  });

  test(
    'checks missing keys from exact Flutter options and preserves bytes',
    () async {
      final configured = write(
        'l10n.yaml',
        'arb-dir: ./messages/\r\ntemplate-arb-file: base_en.arb\r\n',
      );
      final protected = write(
        configurationFile,
        'schema_version: 1\nprofile: minimal\nprotected_paths: [messages]\n',
      );
      final source = write(
        'messages/base_en.arb',
        '{\r\n "@@locale": "en", "welcome": "A private welcome", "accept": "Accept", "exit": "Exit"\r\n}\r\n',
      );
      final french = write(
        'messages/app_fr.arb',
        '{"welcome":"Une traduction privée"}\r\n',
      );
      final dutch = write(
        'messages/app_nl.arb',
        '{"welcome":"Welkom", "exit":"Afsluiten", "accept":"Accepteren"}',
      );
      final other = write(
        'lib/l10n/app_en.arb',
        '{"unrelated":"Unrelated scope"}',
      );
      final nested = write(
        'messages/subdir/other_ar.arb',
        '{"mistake": false}',
      );
      final before = {
        for (final file in [
          configured,
          protected,
          source,
          french,
          dutch,
          other,
          nested,
        ])
          file: file.readAsBytesSync(),
      };

      final result = await runL10n(['missing'], 3);
      final data = result['data'] as Map;
      expect(data['configuration'], {
        'source': 'l10n.yaml',
        'arb_directory': 'messages',
      });
      expect(data['source'], containsPair('path', 'messages/base_en.arb'));
      final reports = (data['targets'] as List).cast<Map>();
      expect(reports.map((report) => report['path']), [
        'messages/app_fr.arb',
        'messages/app_nl.arb',
      ]);
      expect(reports.first, containsPair('missing_keys', ['accept', 'exit']));
      expect(reports.first, containsPair('missing_count', 2));
      expect(reports.last, containsPair('missing_count', 0));
      expect(jsonEncode(data), isNot(contains('Une traduction privée')));
      expect(jsonEncode(data), isNot(contains('A private welcome')));
      expect(data['gaps'], isEmpty);
      for (final entry in before.entries) {
        expect(entry.key.readAsBytesSync(), entry.value);
      }
    },
  );

  test(
    'finds escaped duplicate message and metadata keys without exposing values',
    () async {
      write('l10n.yaml', '');
      catalog('lib/l10n/app_en.arb', {'welcome': 'Welcome'});
      const repeat = r'''{
"welcome":"private translated string with a quoted \"key\" and brackets [ {} ]",
"\u0077elcome" : "Bonjour",
"@welcome":{"placeholders":{"name":{},"name":{}}},
"@\u0077elcome": {"description":"unique"},
"masked duplicate field":"secret value",
"masked duplicate field":"other secret value"
}''';
      final duplicate = write('lib/l10n/app_fr.arb', repeat);
      write('lib/l10n/app_ar.arb', '{"welcome":"private malformed text",}');
      catalog('lib/l10n/app_nl.arb', {
        'welcome': 'Welkom',
        '@welcome': {
          'examples': [
            {'example': 'one'},
            {'example': 'two'},
          ],
        },
      });

      final result = await runL10n(['duplicates'], 3);
      final data = result['data'] as Map;
      expect(data['source'], containsPair('duplicate_entries', 0));
      final reports = (data['targets'] as List).cast<Map>();
      expect(reports[0], containsPair('reason', 'invalid_catalog'));
      expect(reports[1], containsPair('duplicate_entries', 4));
      expect(
        reports[1],
        containsPair('duplicate_keys', [
          {'key': '@welcome', 'occurrences': 2},
          {'key': 'welcome', 'occurrences': 2},
        ]),
      );
      expect(reports[1], containsPair('nested_duplicate_entries', 1));
      expect(reports[1], containsPair('keys_omitted', 1));
      expect(reports[2], containsPair('duplicate_entries', 0));
      expect(jsonEncode(data), isNot(contains('private translated string')));
      expect(jsonEncode(data), isNot(contains('private malformed text')));
      expect(jsonEncode(data), isNot(contains('masked duplicate field')));
      expect(duplicate.readAsStringSync(), repeat);
    },
  );

  test(
    'previews then applies one ARB source key with an exact private original',
    () async {
      await runCli(['init'], 0);
      final configuration = write(
        'l10n.yaml',
        'arb-dir: strings\ntemplate-arb-file: messages_en.arb\n',
      );
      const prefix =
          '{\r\n  "@@locale" : "en",\r\n'
          '  "greeting" : "Private\\u0020template"';
      const suffix = '\r\n}\t \r\n';
      final source = write('strings/messages_en.arb', '$prefix$suffix');
      final posix = Platform.isLinux || Platform.isMacOS;
      if (posix) {
        expect(Process.runSync('chmod', ['0640', source.path]).exitCode, 0);
      }
      final originalMode = source.statSync().mode & 0xfff;
      final target = write(
        'strings/messages_ar.arb',
        '{"greeting":"مرحبًا"}\n',
      );
      final candidate = write(
        'drafts/message.json',
        '{"reviewSummary":"Private review for {name}",'
            '"@reviewSummary":{"placeholders":{"name":{"type":"String"}}}}\n',
      );
      final original = source.readAsBytesSync();
      final unchanged = {
        for (final file in [configuration, target, candidate])
          file: file.readAsBytesSync(),
      };
      final storage = Directory(p.join(root.path, '.devkit', 'l10n-edits'));

      final review = await runL10n([...add, '--dry-run'], 0);
      final preview = review['data'] as Map;
      expect(preview, containsPair('key', 'reviewSummary'));
      expect(preview, containsPair('path', 'strings/messages_en.arb'));
      expect(preview, containsPair('configuration_path', 'l10n.yaml'));
      expect(
        preview,
        containsPair('configuration_sha256', digest(configuration)),
      );
      expect(preview, containsPair('baseline_sha256', digest(source)));
      expect(preview, containsPair('candidate_sha256', digest(candidate)));
      expect(preview['replacement_sha256'], matches(r'^[0-9a-f]{64}$'));
      expect(preview, containsPair('dry_run', true));
      expect(preview, containsPair('status', 'proposed'));
      expect(jsonEncode(review), isNot(contains('Private')));
      await runL10n(add, 7);
      expect(source.readAsBytesSync(), original);
      expect(storage.existsSync(), isFalse);
      for (final entry in unchanged.entries) {
        expect(entry.key.readAsBytesSync(), entry.value);
      }

      final result = await runL10n([...add, ...addApproval(preview)], 0);
      final applied = result['data'] as Map;
      expect(applied['status'], 'applied');
      expect(applied['dry_run'], isFalse);
      expect(applied['replacement_sha256'], preview['replacement_sha256']);
      expect(digest(source), preview['replacement_sha256']);
      expect(jsonEncode(result), isNot(contains('Private')));
      final backupPath = applied['backup'] as String;
      expect(backupPath, startsWith('.devkit/l10n-edits/edit-'));
      final backup = File(p.joinAll([root.path, ...backupPath.split('/')]));
      expect(backup.readAsBytesSync(), original);
      if (posix) {
        const ownerOnlyDirectory = 0x1c0; // 0700.
        expect(backup.statSync().mode & 0xfff, originalMode);
        expect(source.statSync().mode & 0xfff, originalMode);
        expect(backup.parent.statSync().mode & 0xfff, ownerOnlyDirectory);
        expect(storage.statSync().mode & 0xfff, ownerOnlyDirectory);
      }
      final replacement = source.readAsStringSync();
      expect(replacement, startsWith('$prefix,\r\n'));
      expect(replacement, endsWith(suffix));
      expect(replacement.replaceAll('\r\n', ''), isNot(contains('\n')));
      expect(jsonDecode(replacement), {
        ...(jsonDecode(utf8.decode(original)) as Map),
        ...(jsonDecode(candidate.readAsStringSync()) as Map),
      });
      for (final entry in unchanged.entries) {
        expect(entry.key.readAsBytesSync(), entry.value);
      }
      final missing = await runL10n(['missing', '--include-untranslated'], 3);
      final missingTarget =
          ((missing['data'] as Map)['targets'] as List).single as Map;
      expect(missingTarget['missing_keys'], ['reviewSummary']);
    },
    skip: !(Platform.isLinux || Platform.isMacOS || Platform.isWindows),
  );

  test('rejects stale ARB add review after each exact input changes', () async {
    await runCli(['init'], 0);
    final configuration = write('l10n.yaml', 'use-escaping: false # a\n');
    final source = write('lib/l10n/app_en.arb', '{"greeting":"Hi"} \n');
    final candidate = write(
      'drafts/message.json',
      '{"reviewSummary":"Review"} \n',
    );
    final preview = (await runL10n([...add, '--dry-run'], 0))['data'] as Map;
    final approval = addApproval(preview);
    for (final (file, before, after) in [
      (configuration, 'a\n', 'b\n'),
      (source, ' \n', '\t\n'),
      (candidate, ' \n', '\t\n'),
    ]) {
      final original = file.readAsStringSync();
      file.writeAsStringSync(
        original.replaceFirst(before, after, original.length - 2),
      );
      final baseline = source.readAsBytesSync();
      expect(file.readAsStringSync(), isNot(original));
      await runL10n([...add, ...approval], 2);
      expect(source.readAsBytesSync(), baseline);
      expect(
        Directory(p.join(root.path, '.devkit', 'l10n-edits')).existsSync(),
        isFalse,
      );
      file.writeAsStringSync(original);
    }
  });

  test('rejects protected, duplicate and invalid ARB add requests', () async {
    await runCli(['init', '--protect', 'lib/l10n'], 0);
    write('l10n.yaml', '');
    final source = write('lib/l10n/app_en.arb', '{"greeting":"Hi"}\n');
    final original = source.readAsBytesSync();
    final candidate = write(
      'drafts/message.json',
      '{"reviewSummary":"Review"}',
    );
    final protected = await runL10n([...add, '--dry-run'], 2);
    expect(jsonEncode(protected).toLowerCase(), contains('protected'));
    final config = File(p.join(root.path, 'devkit.yaml'));
    config.deleteSync();
    await runCli(['init'], 0);

    candidate.writeAsStringSync('{"greeting":"Other private greeting"}');
    await runL10n(['add', 'greeting', 'drafts/message.json', '--dry-run'], 2);
    for (final invalid in [
      r'{"reviewSummary":"Private A","\u0072eviewSummary":"Private B"}',
      '{"reviewSummary":"Private A","another":"Private B"}',
      '{"reviewSummary":"Private {name}"}',
      '{"reviewSummary":"Private {count, plural, other {items}}",'
          '"@reviewSummary":{"placeholders":{"count":{"type":"String"}}}}',
    ]) {
      candidate.writeAsStringSync(invalid);
      final result = await runL10n([...add, '--dry-run'], 2);
      expect(jsonEncode(result), isNot(contains('Private')));
    }
    expect(source.readAsBytesSync(), original);
    expect(
      Directory(p.join(root.path, '.devkit', 'l10n-edits')).existsSync(),
      isFalse,
    );
  });

  group('l10n scaffold', () {
    const template = 'strings/messages_en.arb';
    const translation = 'strings/messages_ar.arb';
    const draft = 'drafts/ar.json';
    const scaffold = ['scaffold', translation, draft];
    late File configuration;
    late File source;
    late File target;
    late File output;

    setUp(() async {
      await runCli(['init'], 0);
      configuration = write(
        'l10n.yaml',
        'arb-dir: strings\ntemplate-arb-file: messages_en.arb\n',
      );
      source = write(
        template,
        jsonEncode({
          'welcome': 'Private greeting for {name}',
          '@welcome': {
            'description': 'Private description',
            'placeholders': {
              'name': {'type': 'String', 'example': 'Private example'},
            },
          },
          'items': '{count, plural, one {Private item} other {{count} Private items}}',
          'title': 'Private title',
          'brand': 'Private brand',
        }),
      );
      target = write(
        translation,
        jsonEncode({
          '@@locale': 'ar',
          'welcome': ' \t\n',
          'title': 'عنوان خاص',
          'brand': 'Private brand',
          'legacy': '',
        }),
      );
      output = File(p.join(root.path, 'drafts', 'ar.json'));
    });

    Future<Map> preview() async {
      final result = await runL10n([...scaffold, '--dry-run'], 0);
      expect(jsonEncode(result), isNot(contains('Private')));
      expect(jsonEncode(result), isNot(contains('عنوان')));
      expect(output.existsSync(), isFalse);
      return result['data'] as Map;
    }

    test(
      'creates only reviewed missing and blank entries with ICU roles',
      () async {
        final before = {
          for (final file in [configuration, source, target])
            file: file.readAsBytesSync(),
        };
        final review = await preview();
        expect(review['status'], 'proposed');
        expect(review['target_path'], translation);
        expect(review['entry_count'], 2);
        expect(review['configuration_sha256'], digest(configuration));
        expect(review['source_sha256'], digest(source));
        expect(review['target_sha256'], digest(target));
        final plan = review['plan_sha256'] as String;
        expect(plan, matches(r'^[0-9a-f]{64}$'));
        expect((await preview())['plan_sha256'], plan);
        await runL10n(scaffold, 7);
        expect(output.existsSync(), isFalse);
        for (final entry in before.entries) {
          expect(entry.key.readAsBytesSync(), entry.value);
        }

        final result = await runL10n([...scaffold, '--expect-plan', plan], 0);
        expect(jsonEncode(result), isNot(contains('Private')));
        expect(jsonEncode(result), isNot(contains('عنوان')));
        final created = result['data'] as Map;
        expect(created['status'], 'created');
        expect(digest(output), review['candidate_sha256']);
        expect(jsonDecode(output.readAsStringSync()), {
          'schema_version': 1,
          'scope': 'untranslated_arb_draft',
          'source_path': template,
          'target_path': translation,
          'target_locale': 'ar',
          'entries': [
            {
              'key': 'items',
              'status': 'untranslated',
              'reason': 'missing',
              'value': null,
              'placeholders': [
                {
                  'name': 'count',
                  'type': null,
                  'roles': ['plural', 'value'],
                },
              ],
            },
            {
              'key': 'welcome',
              'status': 'untranslated',
              'reason': 'blank',
              'value': null,
              'placeholders': [
                {
                  'name': 'name',
                  'type': 'String',
                  'roles': ['value'],
                },
              ],
            },
          ],
        });
        final receipt = await runCli([
          'transaction',
          'inspect',
          created['transaction_id'] as String,
        ], 0);
        final transaction = receipt['data'] as Map;
        expect(transaction['status'], 'complete');
        expect(
          (transaction['paths'] as List).single,
          allOf(
            containsPair('path', draft),
            containsPair('expected_sha256', digest(output)),
            containsPair('status', 'matches'),
          ),
        );
        for (final entry in before.entries) {
          expect(entry.key.readAsBytesSync(), entry.value);
        }
      },
    );

    test('binds approval to exact inputs and a vacant destination', () async {
      final plan = (await preview())['plan_sha256'] as String;
      final apply = [...scaffold, '--expect-plan', plan];
      for (final file in [configuration, source, target]) {
        final original = file.readAsBytesSync();
        file.writeAsStringSync('\n', mode: FileMode.append);
        final changed = file.readAsBytesSync();
        await runL10n(apply, 2);
        expect(file.readAsBytesSync(), changed);
        expect(output.existsSync(), isFalse);
        file.writeAsBytesSync(original);
      }
      await runL10n([
        'scaffold',
        translation,
        'other.json',
        '--expect-plan',
        plan,
      ], 2);
      expect(File(p.join(root.path, 'other.json')).existsSync(), isFalse);
      final config = File(p.join(root.path, 'devkit.yaml'));
      final original = config.readAsStringSync();
      config.writeAsStringSync(
        original.replaceFirst(
          'protected_paths: []',
          'protected_paths: [drafts]',
        ),
      );
      final protected = await runL10n(apply, 2);
      expect(jsonEncode(protected).toLowerCase(), contains('protected path'));
      expect(output.existsSync(), isFalse);
      config.writeAsStringSync(original);
      write(draft, 'Keep this draft');
      await runL10n(apply, 2);
      expect(output.readAsStringSync(), 'Keep this draft');
    });

    test('requires the exact path of a configured target', () async {
      write('other/messages_ar.arb', target.readAsStringSync());
      for (final path in [
        template,
        'other/messages_ar.arb',
        'strings/messages_AR.arb',
      ]) {
        await runL10n(['scaffold', path, draft, '--dry-run'], 2);
      }
      expect(output.existsSync(), isFalse);
    });

    test(
      'refuses invalid ICU, placeholder types, locales and duplicate keys',
      () async {
        for (final (file, input) in [
          (source, '{"items":"Private {count, plural, one {item}}"}'),
          (
            source,
            '{"items":"Private {count, plural, other {items}}",'
                '"@items":{"placeholders":{"count":{"type":"String"}}}}',
          ),
          (target, '{"@@locale":"Private text"}'),
          (source, r'{"items":"Private","\u0069tems":"Duplicate"}'),
          (target, r'{"title":"Private","\u0074itle":"Duplicate"}'),
        ]) {
          final original = file.readAsBytesSync();
          file.writeAsStringSync(input);
          final result = await runL10n([...scaffold, '--dry-run'], 2);
          expect(jsonEncode(result), isNot(contains('Private')));
          expect(file.readAsStringSync(), input);
          expect(output.existsSync(), isFalse);
          file.writeAsBytesSync(original);
        }
      },
    );
  });

  test(
    'requires one generation mode and validates paths before SDK use',
    () async {
      final sdk = p.join(root.path, 'missing SDK');
      final launch = ['generate', '--preview', '--flutter-sdk', sdk];
      await runL10n(['generate', '--flutter-sdk', sdk], 2);
      await runL10n(['generate', '--preview'], 2);
      await runL10n([...launch, '--expect-plan', '0' * 64], 2);
      await runL10n([
        'generate',
        '--flutter-sdk',
        sdk,
        '--expect-plan',
        'invalid_digest',
      ], 2);

      final configuration = write('l10n.yaml', 'output-dir: ../outside\n');
      write(
        'pubspec.yaml',
        'name: localization_generation_fixture\nflutter:\n  generate: true\n',
      );
      final source = write(
        'lib/l10n/app_en.arb',
        '{"greeting":"Private template"}',
      );
      final target = write('lib/l10n/app_ar.arb', '{"greeting":"مرحبًا"}');
      final sourceBytes = source.readAsBytesSync();
      final targetBytes = target.readAsBytesSync();
      for (final unsafe in [
        'output-dir: ../outside\n',
        'output-localization-file: ../outside.dart\n',
        'untranslated-messages-file: ../outside.json\n',
      ]) {
        configuration.writeAsStringSync(unsafe);
        final result = await runL10n(launch, 2);
        expect(jsonEncode(result), isNot(contains('Private template')));
        expect(configuration.readAsStringSync(), unsafe);
      }
      configuration.writeAsStringSync('output-dir: lib/generated\n');
      await runL10n([
        ...launch,
        '--only-locale-file',
        'lib/generated/app_localizations_ar.dart',
      ], 2);
      for (final selection in [
        '',
        '../outside.dart',
        'lib/generated/app_localizations.dart',
        'lib/generated/app_localizations_AR.dart',
      ]) {
        await runL10n([
          ...launch,
          '--from-transaction',
          'unavailable',
          '--only-locale-file',
          selection,
        ], 2);
      }
      final unavailable = await runL10n(launch, 5);
      expect(jsonEncode(unavailable), isNot(contains('Private template')));
      expect(source.readAsBytesSync(), sourceBytes);
      expect(target.readAsBytesSync(), targetBytes);
      expect(
        Directory(p.join(root.path, 'lib', 'generated')).existsSync(),
        isFalse,
      );
      expect(Directory(sdk).existsSync(), isFalse);
    },
  );

  test(
    'stops generation preview when the configured catalog scope is incomplete',
    () async {
      write('l10n.yaml', 'arb-dir: strings\n');
      write(
        'pubspec.yaml',
        'name: localization_generation_fixture\nflutter:\n  generate: true\n',
      );
      final sdk = p.join(root.path, 'missing SDK');
      final command = ['generate', '--preview', '--flutter-sdk', sdk];
      await runL10n(command, 4);

      final source = write('strings/app_en.arb', '{"greeting":"Hi"}');
      final original = source.readAsBytesSync();
      if (!Platform.isWindows) {
        final outside = write(
          'outside.arb',
          '{"greeting":"Private linked value"}',
        );
        final linked = Link(p.join(root.path, 'strings', 'app_ar.arb'))
          ..createSync(outside.path);
        final result = await runL10n(command, 4);
        expect(linked.targetSync(), outside.path);
        expect(jsonEncode(result), isNot(contains('Private linked value')));
      }
      expect(source.readAsBytesSync(), original);
      expect(
        File(p.join(root.path, 'strings', 'app_localizations.dart'))
            .existsSync(),
        isFalse,
      );
      expect(Directory(sdk).existsSync(), isFalse);
    },
  );

  group('Flutter generation untranslated report', () {
    const reportPath = 'reports/arabic.json';
    const options = 'arb-dir: strings\noutput-dir: lib/generated\n';
    late File configuration;

    void configure(String path) {
      configuration.writeAsStringSync(
        '${options}untranslated-messages-file: ${jsonEncode(path)}\n',
      );
    }

    setUp(() {
      configuration = write('l10n.yaml', options);
      write(
        'pubspec.yaml',
        'name: report_fixture\nflutter:\n  generate: true\n',
      );
      catalog('strings/app_en.arb', {'title': 'Private source'});
      catalog('strings/app_ar.arb', {'@@locale': 'ar'});
    });

    test(
      'captures a project-relative output path without reading report bytes',
      () async {
        final without = await localization.captureGeneration();
        expect(without.evidence['untranslated_report_file'], isNull);
        localization.verifyGenerationInputs(without.evidence);
        for (final disabled in ['""', 'null']) {
          configuration.writeAsStringSync(
            '${options}untranslated-messages-file: $disabled\n',
          );
          final capture = await localization.captureGeneration();
          expect(capture.evidence['untranslated_report_file'], isNull);
          expect(capture.outputNames, without.outputNames);
          expect(capture.projectedOptions, without.projectedOptions);
        }
        configure(reportPath);
        final capture = await localization.captureGeneration();
        expect(capture.evidence['untranslated_report_file'], reportPath);
        expect(capture.outputNames, without.outputNames);
        expect(capture.projectedOptions, without.projectedOptions);
        final report = File(p.join(root.path, 'reports', 'arabic.json'));
        expect(report.existsSync(), isFalse);
        expect(report.parent.existsSync(), isFalse);

        const invalidJson = [0xff, 0xfe, 0x00];
        report.parent.createSync();
        report.writeAsBytesSync(invalidJson);
        final existing = await localization.captureGeneration();
        expect(existing.evidence, capture.evidence);
        expect(existing.projectedOptions, capture.projectedOptions);
        localization.verifyGenerationInputs(capture.evidence);
        expect(report.readAsBytesSync(), invalidJson);
      },
    );

    test('rejects unsafe untranslated report destinations', () async {
      final input = write('external.json', 'Private existing bytes');
      for (final path in [
        input.absolute.path,
        '../external.json',
        'reports/../external.json',
        '.git/arabic.json',
        'reports/.Git/arabic.json',
        'external.json/arabic.json',
        'strings/app_fr.arb',
        'strings/app_fr.ARB',
      ]) {
        configure(path);
        await expectLater(
          localization.captureGeneration(),
          throwsFormatException,
        );
      }
      if (!Platform.isWindows) {
        Link(p.join(root.path, 'linked.json')).createSync(input.path);
        Link(p.join(root.path, 'linked')).createSync(input.parent.path);
        for (final path in ['linked.json', 'linked/external.json']) {
          configure(path);
          await expectLater(
            localization.captureGeneration(),
            throwsFormatException,
          );
        }
      }
      expect(input.readAsStringSync(), 'Private existing bytes');
    });

    test('rejects generated Dart paths and their case aliases', () async {
      final capture = await localization.captureGeneration();
      expect(
        capture.outputNames,
        containsAll(['app_localizations.dart', 'app_localizations_ar.dart']),
      );
      for (final path in [
        'lib/generated/app_localizations.dart',
        'Lib/Generated/APP_LOCALIZATIONS_AR.DART',
        'strings/app_en.arb',
        'l10n.yaml',
        'pubspec.yaml',
      ]) {
        configure(path);
        await expectLater(
          localization.captureGeneration(),
          throwsFormatException,
        );
      }
      expect(
        Directory(p.join(root.path, 'lib', 'generated')).existsSync(),
        isFalse,
      );
    });
  });

  group('Flutter generation headers', () {
    const headerPath = 'strings/headers/banner.txt';
    const options = 'arb-dir: strings\nheader-file: headers/banner.txt\n';
    late File configuration;

    Map<String, String> snapshot() => {
      for (final entry in root.listSync(recursive: true, followLinks: false))
        entry.path: switch (entry) {
          File() => digest(entry),
          Link() => entry.targetSync(),
          _ => 'directory',
        },
    };

    Future<void> expectRefusal() async {
      final before = snapshot();
      await expectLater(
        localization.captureGeneration(),
        throwsFormatException,
      );
      expect(snapshot(), before);
    }

    setUp(() {
      configuration = write('l10n.yaml', options);
      write(
        'pubspec.yaml',
        'name: header_fixture\nflutter:\n  generate: true\n',
      );
      catalog('strings/app_en.arb', {'title': 'Private source'});
      catalog('strings/app_ar.arb', {'title': 'عنوان'});
    });

    test(
      'captures an ARB-relative header and binds its exact original bytes',
      () async {
        write('headers/banner.txt', '// Different project-relative banner\n');
        const text = '// Private banner هـ\r\n// second line\r\n';
        final header = write(headerPath, '\uFEFF$text');
        final before = snapshot();
        final capture = await localization.captureGeneration();
        expect(capture.evidence['header_file'], headerPath);
        expect(capture.evidence['header_file_sha256'], digest(header));
        expect(capture.projectedOptions['header'], text);
        expect(capture.projectedOptions, isNot(contains('header-file')));
        expect(jsonEncode(capture.evidence), isNot(contains('Private banner')));
        localization.verifyGenerationInputs(capture.evidence);
        expect(snapshot(), before);

        header.writeAsStringSync(text);
        expect(
          () => localization.verifyGenerationInputs(capture.evidence),
          throwsFormatException,
        );
        final changed = await localization.captureGeneration();
        expect(changed.projectedOptions['header'], text);
        expect(
          changed.evidence['header_file_sha256'],
          isNot(capture.evidence['header_file_sha256']),
        );
        localization.verifyGenerationInputs(changed.evidence);
      },
    );

    test('keeps previous capture behavior without a file header', () async {
      for (final header in <String?>[null, '// Private legacy inline']) {
        configuration.writeAsStringSync(
          'arb-dir: strings\n'
          '${header == null ? '' : 'header: ${jsonEncode(header)}\n'}',
        );
        final before = snapshot();
        final capture = await localization.captureGeneration();
        expect(capture.projectedOptions['header'], header);
        expect(capture.projectedOptions, isNot(contains('header-file')));
        expect(capture.evidence, isNot(contains('header_file')));
        expect(capture.evidence, isNot(contains('header_file_sha256')));
        localization.verifyGenerationInputs(capture.evidence);
        expect(snapshot(), before);
      }
    });

    test(
      'rejects conflicting headers and unsafe or nonregular paths',
      () async {
        final header = write(headerPath, '// Private banner\n');
        write('outside.txt', '// Private parent path\n');
        Directory(p.join(root.path, 'strings', 'folder.txt')).createSync();
        for (final invalid in [
          '${options}header: "// Private inline conflict"\n',
          for (final path in [
            '../outside.txt',
            header.path,
            'folder.txt',
            'missing.txt',
          ])
            'arb-dir: strings\nheader-file: ${jsonEncode(path)}\n',
        ]) {
          configuration.writeAsStringSync(invalid);
          await expectRefusal();
        }
        if (!Platform.isWindows) {
          Link(p.join(root.path, 'strings', 'link.txt'))
              .createSync(header.path);
          Link(p.join(root.path, 'strings', 'linked'))
              .createSync(header.parent.path);
          for (final path in ['link.txt', 'linked/banner.txt']) {
            configuration.writeAsStringSync(
              'arb-dir: strings\nheader-file: $path\n',
            );
            await expectRefusal();
          }
        }
      },
    );

    test('bounds headers by bytes and validates UTF-8', () async {
      const maxHeaderBytes = 64 * 1024;
      final text = '// ${'é' * ((maxHeaderBytes - 4) ~/ 2)}\n';
      final header = write(headerPath, text);
      expect(header.lengthSync(), maxHeaderBytes);
      final capture = await localization.captureGeneration();
      expect(capture.projectedOptions['header'], text);
      header.writeAsStringSync('x', mode: FileMode.append);
      await expectRefusal();
      header.writeAsBytesSync([0xc3, 0x28]);
      await expectRefusal();
    });
  });

  group('regional Flutter generation', () {
    const configuration =
        'arb-dir: strings\n'
        'template-arb-file: messages_en.arb\n'
        'output-dir: lib/generated\n'
        'output-localization-file: messages.dart\n';

    Map<String, String> snapshot() => {
      for (final entity in root.listSync(recursive: true, followLinks: false))
        entity.path: entity is File ? digest(entity) : 'directory',
    };

    setUp(() {
      write(
        'pubspec.yaml',
        'name: regional_fixture\nflutter:\n  generate: true\n',
      );
      write('l10n.yaml', configuration);
      catalog('strings/messages_en.arb', {
        '@@locale': 'en',
        'title': 'Private title',
      });
      catalog('strings/messages_en_GB.arb', {
        '@@locale': 'en_GB',
        'title': 'Private regional title',
      });
      catalog('strings/messages_ar.arb', {'title': 'عنوان'});
      catalog('strings/messages_ar_EG.arb', {'title': 'عنوان مصري'});
    });

    Future<void> expectRefusal() async {
      final before = snapshot();
      await expectLater(
        localization.captureGeneration(),
        throwsFormatException,
      );
      expect(snapshot(), before);
    }

    test(
      'captures all locales and groups implementations by language',
      () async {
        write(
          'l10n.yaml',
          '${configuration}preferred-supported-locales: [en_GB, ar_EG, en]\n',
        );
        final before = snapshot();
        final capture = await localization.captureGeneration();
        localization.verifyGenerationInputs(capture.evidence);
        expect(capture.evidence['source_path'], 'strings/messages_en.arb');
        expect(capture.evidence['locales'], ['ar', 'ar_EG', 'en', 'en_GB']);
        expect(capture.projectedOptions['preferred-supported-locales'], [
          'en_GB',
          'ar_EG',
          'en',
        ]);
        expect(capture.outputDirectory, 'lib/generated');
        expect(capture.outputNames, [
          'messages.dart',
          'messages_ar.dart',
          'messages_en.dart',
        ]);
        final files =
            Directory(p.join(root.path, 'strings'))
                .listSync()
                .whereType<File>()
                .toList()
              ..sort((left, right) => left.path.compareTo(right.path));
        expect(capture.catalogs, {
          for (final file in files)
            p.basename(file.path): file.readAsBytesSync(),
        });
        expect(capture.evidence['catalogs'], [
          for (final file in files)
            {
              'path': 'strings/${p.basename(file.path)}',
              'sha256': digest(file),
            },
        ]);
        expect(jsonEncode(capture.evidence), isNot(contains('Private')));
        expect(jsonEncode(capture.evidence), isNot(contains('عنوان')));
        expect(snapshot(), before);
      },
    );

    test('groups script parents and regions with the base language', () async {
      for (final locale in ['zh', 'zh_Hant', 'zh_Hant_TW', 'zh_Hans_CN']) {
        catalog('strings/messages_$locale.arb', {
          '@@locale': locale,
          'title': '示例',
        });
      }
      final before = snapshot();
      final capture = await localization.captureGeneration();
      expect(capture.evidence['locales'], [
        'ar',
        'ar_EG',
        'en',
        'en_GB',
        'zh',
        'zh_Hans_CN',
        'zh_Hant',
        'zh_Hant_TW',
      ]);
      expect(capture.outputNames, [
        'messages.dart',
        'messages_ar.dart',
        'messages_en.dart',
        'messages_zh.dart',
      ]);
      expect(snapshot(), before);
      final parent = write(
        'strings/messages_zh_Hant.arb',
        '{"title":"edited"}',
      );
      expect(
        () => localization.verifyGenerationInputs(capture.evidence),
        throwsFormatException,
      );
      parent.writeAsStringSync('{"@@locale":"zh_Hans"}');
      await expectRefusal();
    });

    test('captures three-letter base, regional and template ARBs', () async {
      catalog('strings/fil.arb', {'@@locale': 'fil', 'title': 'Private title'});
      catalog('strings/messages_gsw.arb', {'title': 'Private title'});
      final base = await localization.captureGeneration();
      expect(base.evidence['locales'], [
        'ar',
        'ar_EG',
        'en',
        'en_GB',
        'fil',
        'gsw',
      ]);
      expect(base.outputNames, [
        'messages.dart',
        'messages_ar.dart',
        'messages_en.dart',
        'messages_fil.dart',
        'messages_gsw.dart',
      ]);
      catalog('strings/messages_fil_PH.arb', {'@@locale': 'fil_PH'});
      catalog('strings/gsw_CH.arb', {'@@locale': 'gsw_CH'});
      const preferred = ['fil_PH', 'gsw_CH', 'fil'];
      write(
        'l10n.yaml',
        '${configuration.replaceFirst('messages_en.arb', 'fil.arb')}'
            'preferred-supported-locales: [${preferred.join(', ')}]\n',
      );
      final before = snapshot();
      final regional = await localization.captureGeneration();
      expect(regional.evidence['source_path'], 'strings/fil.arb');
      expect(regional.evidence['locales'], [
        'ar',
        'ar_EG',
        'en',
        'en_GB',
        'fil',
        'fil_PH',
        'gsw',
        'gsw_CH',
      ]);
      expect(
        regional.projectedOptions['preferred-supported-locales'],
        preferred,
      );
      expect(regional.outputNames, base.outputNames);
      expect(
        regional.catalogs.keys,
        containsAll([
          'fil.arb',
          'messages_gsw.arb',
          'messages_fil_PH.arb',
          'gsw_CH.arb',
        ]),
      );
      localization.verifyGenerationInputs(regional.evidence);
      expect(snapshot(), before);
    });

    test('rejects unsupported or mismatched three-letter identities', () async {
      catalog('strings/messages_fil.arb', {
        '@@locale': 'fil',
        'title': 'Private title',
      });
      catalog('strings/messages_gsw.arb', {
        '@@locale': 'gsw',
        'title': 'Private title',
      });
      await localization.captureGeneration();
      for (final (name, data) in [
        ('messages_fil_PH.arb', '{"@@locale":"fil"}'),
        ('messages_gsw_CH.arb', '{"@@locale":"gsw_DE"}'),
        ('messages_fil_ph.arb', '{}'),
        ('messages_gsw_ch.arb', '{}'),
        ('messages_xyz.arb', '{"@@locale":"xyz","title":"Private title"}'),
      ]) {
        final invalid = write('strings/$name', data);
        await expectRefusal();
        invalid.deleteSync();
      }
      catalog('strings/messages_fil.arb', {
        '@@locale': 'gsw',
        'title': 'Private title',
      });
      write(
        'l10n.yaml',
        configuration.replaceFirst('messages_en.arb', 'messages_fil.arb'),
      );
      await expectRefusal();
      catalog('strings/messages_fil.arb', {
        '@@locale': 'fil',
        'title': 'Private title',
      });
      catalog('strings/messages_xyz.arb', {
        '@@locale': 'xyz',
        'title': 'Private title',
      });
      write(
        'l10n.yaml',
        configuration.replaceFirst('messages_en.arb', 'messages_xyz.arb'),
      );
      await expectRefusal();
    });

    test(
      'rejects invalid locale names, collisions and missing base languages',
      () async {
        for (final (name, data) in [
          ('messages_en_US.arb', '{"@@locale":"en_AU"}'),
          ('another_en_GB.arb', '{"@@locale":"en_GB"}'),
          ('messages_en_us.arb', '{}'),
          ('messages_en_latn.arb', '{}'),
          ('messages_en_Latn_us.arb', '{}'),
          ('messages_en_US_Latn.arb', '{}'),
          ('messages_zh_Hant.arb', '{}'),
          ('messages_fr_CA.arb', '{"@@locale":"fr_CA"}'),
        ]) {
          final invalid = write('strings/$name', data);
          await expectRefusal();
          invalid.deleteSync();
        }
      },
    );

    test('requires a base template and captured preferred locales', () async {
      write(
        'l10n.yaml',
        configuration.replaceFirst('messages_en.arb', 'messages_en_GB.arb'),
      );
      await expectRefusal();
      write(
        'l10n.yaml',
        '${configuration}preferred-supported-locales: [en_US]\n',
      );
      await expectRefusal();
    });
  });

  group('l10n missing --include-inherited', () {
    const inherited = '--include-inherited';
    const untranslated = '--include-untranslated';
    const source = 'lib/l10n/app_en.arb';

    setUp(() => write('l10n.yaml', ''));

    Map target(Map data, String locale) => (data['targets'] as List)
        .cast<Map>()
        .singleWhere((row) => row['path'] == 'lib/l10n/app_$locale.arb');

    Future<Map> report(List<String> flags, int expected) async {
      final result = await runL10n(['missing', ...flags], expected);
      expect(jsonEncode(result), isNot(contains('Private')));
      return result['data'] as Map;
    }

    test(
      'reports script then language inheritance and preserves direct gaps',
      () async {
        catalog(source, {
          'title': 'Private title',
          'blocked': 'Private blocked',
          'body': 'Private body',
          'local': 'Private local',
        });
        catalog('lib/l10n/app_zh.arb', {
          'title': 'Private generic title',
          'body': 'Private generic body',
          'blocked': 'Private generic blocked',
          'local': 'Private generic local',
        });
        catalog('lib/l10n/app_zh_Hant.arb', {
          '@@locale': 'zh_Hant',
          'title': 'Private script title',
          'blocked': ' \t\n',
          'local': 'Private script local',
        });
        catalog('lib/l10n/app_zh_Hant_TW.arb', {
          '@@locale': 'zh_Hant_TW',
          'local': 'Private regional local',
        });
        Map<String, String> snapshot() => {
          for (final file in root.listSync(recursive: true).whereType<File>())
            file.path: digest(file),
        };
        final before = snapshot();
        final legacy = await report([], 3);
        expect(legacy, isNot(contains('inheritance')));
        final raw = target(legacy, 'zh_Hant_TW');
        expect(raw, isNot(contains('inheritance')));
        expect(raw['missing_count'], 3);
        expect(raw['missing_keys'], ['blocked', 'body', 'title']);

        final data = await report([inherited], 3);
        expect(data['inheritance'], containsPair('status', 'complete'));
        expect(data, isNot(contains('untranslated')));
        final regional = target(data, 'zh_Hant_TW');
        expect(Map.of(regional)..remove('inheritance'), raw);
        expect(regional['inheritance'], {
          'status': 'complete',
          'inherited_count': 2,
          'unresolved_count': 1,
          'entries': [
            {'key': 'body', 'from_locale': 'zh'},
            {'key': 'title', 'from_locale': 'zh_Hant'},
          ],
        });
        final combined = await report([inherited, untranslated], 3);
        expect(await report([untranslated, inherited], 3), combined);
        expect(
          target(combined, 'zh_Hant_TW')['inheritance'],
          regional['inheritance'],
        );
        expect(
          (target(combined, 'zh_Hant')['untranslated'] as Map)['candidates'],
          [
            {'key': 'blocked', 'reason': 'blank'},
          ],
        );
        expect(snapshot(), before);
      },
    );

    test('keeps direct regional overrides separate from inheritance', () async {
      catalog(source, {'title': 'Private source'});
      const path = 'lib/l10n/app_en_GB.arb';
      catalog(path, {'title': 'Private regional title'});
      final complete = await report([inherited, untranslated], 0);
      expect(complete['status'], 'passed');
      final direct = target(complete, 'en_GB');
      expect(direct['inheritance'], {
        'status': 'complete',
        'inherited_count': 0,
        'unresolved_count': 0,
        'entries': [],
      });
      catalog(path, {'title': '  '});
      final blank = await report([inherited, untranslated], 4);
      expect(blank['status'], 'review_required');
      expect(target(blank, 'en_GB')['inheritance'], direct['inheritance']);
      await runL10n(['missing', inherited, inherited], 2);
    });

    test('reports inheritance from a three-letter language parent', () async {
      catalog(source, {'title': 'Private source'});
      catalog('lib/l10n/app_fil.arb', {'title': 'Private base'});
      catalog('lib/l10n/app_fil_PH.arb', {'@@locale': 'fil_PH'});
      final data = await report([inherited], 3);
      expect(data['inheritance'], containsPair('status', 'complete'));
      final regional = target(data, 'fil_PH');
      expect(regional['missing_keys'], ['title']);
      expect(regional['inheritance'], {
        'status': 'complete',
        'inherited_count': 1,
        'unresolved_count': 0,
        'entries': [
          {'key': 'title', 'from_locale': 'fil'},
        ],
      });
    });

    test('bounds inherited entries without reducing missing counts', () async {
      final keys = [
        for (var index = 0; index < 130; index++)
          'key${index.toString().padLeft(3, '0')}',
      ];
      catalog(source, {
        'a' * 257: 'Private long key',
        for (final key in keys.reversed) key: 'Private phrase',
      });
      catalog('lib/l10n/app_en_GB.arb', {'@@locale': 'en_GB'});
      final data = await report([inherited], 3);
      expect(data['status'], 'failed');
      expect(data['inheritance'], containsPair('status', 'complete'));
      final regional = target(data, 'en_GB');
      expect(regional['missing_count'], 131);
      expect(regional['inheritance'], {
        'status': 'complete',
        'inherited_count': 131,
        'unresolved_count': 0,
        'entries': [
          for (final key in keys.take(128)) {'key': key, 'from_locale': 'en'},
        ],
        'entries_omitted': 3,
      });
      expect(jsonEncode(data), isNot(contains('a' * 257)));
    });

    test(
      'keeps uncertain locale relationships partial without inferring entries',
      () async {
        catalog(source, {'title': 'Private title'});
        for (final (locale, metadata, extra) in [
          ('fr_CA', 'fr_CA', null),
          ('en_GB', 'en_US', null),
          ('en_GB', 'en_GB', 'lib/l10n/other_en_GB.arb'),
        ]) {
          final path = 'lib/l10n/app_$locale.arb';
          final duplicate = extra == null
              ? null
              : write(extra, '{"title":"Private extra"}');
          for (final missing in [false, true]) {
            catalog(path, {
              '@@locale': metadata,
              if (!missing) 'title': 'Private translation',
            });
            final legacy = await report([], missing ? 3 : 0);
            expect(legacy, isNot(contains('inheritance')));
            final data = await report([inherited], missing ? 3 : 4);
            expect(data['inheritance'], containsPair('status', 'partial'));
            final regional = target(data, locale);
            expect(regional['missing_count'], missing ? 1 : 0);
            final evidence = regional['inheritance'] as Map;
            expect(evidence['status'], 'partial');
            expect(evidence['entries'] ?? [], isEmpty);
            final combined = await report([
              inherited,
              untranslated,
            ], missing ? 3 : 4);
            expect(combined['inheritance'], data['inheritance']);
            expect(
              combined['untranslated'],
              containsPair('status', 'complete'),
            );
            expect(target(combined, locale)['untranslated'], {
              'status': 'complete',
              'candidate_count': 0,
              'candidates': [],
            });
          }
          duplicate?.deleteSync();
          File(p.join(root.path, 'lib', 'l10n', 'app_$locale.arb'))
              .deleteSync();
        }
      },
    );
  });

  test('reports configured untranslated candidates only when requested', () async {
    final configuration = write(
      'l10n.yaml',
      'arb-dir: strings\ntemplate-arb-file: messages_en.arb\n',
    );
    final source = write('strings/messages_en.arb', r'''{
  "@@locale": "en",
  "name": " Private\u0020product ",
  "details": "Private source details",
  "caption": "Private source caption",
  "@caption": {"description": "Private metadata"}
}''');
    final arabic = write(
      'strings/messages_ar.arb',
      jsonEncode({
        '@@locale': 'ar',
        'name': 'Private product',
        'details': ' \t\n',
        'caption': 'وصف عربي',
        'legacy': '',
      }),
    );
    final regional = write(
      'strings/messages_ar_SA.arb',
      jsonEncode({
        '@@locale': 'ar_SA',
        'name': 'اسم',
        'details': 'تفاصيل',
        'caption': 'وصف',
      }),
    );
    final before = {
      for (final file in [configuration, source, arabic, regional])
        file: file.readAsBytesSync(),
    };

    final legacy = (await runL10n(['missing'], 0))['data'] as Map;
    expect(legacy, isNot(contains('untranslated')));
    for (final target in (legacy['targets'] as List).cast<Map>()) {
      expect(target, isNot(contains('untranslated')));
    }

    final result = await runL10n(['missing', '--include-untranslated'], 4);
    final data = result['data'] as Map;
    expect(data['status'], 'review_required');
    expect(data['untranslated'], containsPair('status', 'complete'));
    final [first, second] = (data['targets'] as List).cast<Map>();
    expect(first['locale'], 'ar');
    expect(first['status'], 'review_required');
    expect(first['missing_keys'], isEmpty);
    expect(first['untranslated'], {
      'status': 'complete',
      'candidate_count': 2,
      'candidates': [
        {'key': 'details', 'reason': 'blank'},
        {'key': 'name', 'reason': 'identical_to_source'},
      ],
    });
    expect(second['locale'], 'ar_SA');
    expect(second['status'], 'passed');
    expect(second['untranslated'], {
      'status': 'complete',
      'candidate_count': 0,
      'candidates': [],
    });
    expect(jsonEncode(result), isNot(contains('Private')));
    expect(jsonEncode(result), isNot(contains('وصف')));
    for (final entry in before.entries) {
      expect(entry.key.readAsBytesSync(), entry.value);
    }

    // An absent key remains a coverage error alongside the observed candidates.
    catalog('strings/messages_ar.arb', {
      'name': 'Private product',
      'details': '',
    });
    final failed = await runL10n(['missing', '--include-untranslated'], 3);
    final failedData = failed['data'] as Map;
    final failedTarget = (failedData['targets'] as List).first as Map;
    expect(failedTarget['missing_keys'], ['caption']);
    expect(failedTarget['untranslated'], first['untranslated']);
  });

  test(
    'bounds untranslated evidence and reports incomplete catalogs',
    () async {
      final unconfigured = await runL10n([
        'missing',
        '--include-untranslated',
      ], 4);
      expect((unconfigured['data'] as Map)['untranslated'], {
        'status': 'partial',
      });

      write('l10n.yaml', '');
      final keys = [
        'a' * 257,
        for (var index = 129; index >= 0; index--)
          'key${index.toString().padLeft(3, '0')}',
      ];
      catalog('lib/l10n/app_en.arb', {
        for (final key in keys) key: 'Private phrase',
      });
      catalog('lib/l10n/app_ar.arb', {for (final key in keys) key: ''});
      write('lib/l10n/app_fr.arb', r'{"key000": "", "\u006bey000": ""}');

      final result = await runL10n(['missing', '--include-untranslated'], 3);
      final data = result['data'] as Map;
      expect(data['untranslated'], containsPair('status', 'partial'));
      final [valid, invalid] = (data['targets'] as List).cast<Map>();
      expect(valid['untranslated'], {
        'status': 'complete',
        'candidate_count': 131,
        'candidates': [
          for (var index = 0; index < 128; index++)
            {
              'key': 'key${index.toString().padLeft(3, '0')}',
              'reason': 'blank',
            },
        ],
        'candidates_omitted': 3,
      });
      expect(invalid['untranslated'], {
        'status': 'partial',
        'reason': 'duplicate_json_keys',
      });

      write('lib/l10n/app_en.arb', '{"key000": "Private phrase",}');
      final unavailable = await runL10n([
        'missing',
        '--include-untranslated',
      ], 3);
      final unavailableData = unavailable['data'] as Map;
      expect(
        unavailableData['untranslated'],
        containsPair('status', 'partial'),
      );
      final noTemplate = (unavailableData['targets'] as List).first as Map;
      expect(noTemplate['untranslated'], {
        'status': 'partial',
        'reason': 'source_catalog_unavailable',
      });
      expect(jsonEncode(unavailable), isNot(contains('Private')));
    },
  );

  test('reports exact decoded duplicate values only when requested', () async {
    final configuration = write('l10n.yaml', 'arb-dir: strings\n');
    final source = write('strings/app_en.arb', r'''{
  "@@locale": "en",
  "omega": "Private\u0020first",
  "copyC": "Private\/second",
  "copyA": "Private/second",
  "alpha": "Private first",
  "copyB": "Private/second",
  "sameAcrossLocales": "Private shared between locales",
  "caseDiffers": "private first",
  "paddedDiffers": "Private first ",
  "emptyA": "",
  "emptyB": "",
  "blankA": " \n\t",
  "blankB": " \n\t",
  "enMessage": "en",
  "@alpha": {"description": "Private shared between locales"},
  "@omega": {"description": "Private shared between locales"}
}''');
    final target = write(
      'strings/app_fr.arb',
      jsonEncode({
        '@@locale': 'fr',
        'copyA': 'Private target phrase',
        'copyB': 'Private target phrase',
        'sameAcrossLocales': 'Private shared between locales',
        'alpha': 'Private first',
      }),
    );
    final before = {
      for (final file in [configuration, source, target])
        file: file.readAsBytesSync(),
    };

    final defaults = await runL10n(['duplicates'], 0);
    final defaultData = defaults['data'] as Map;
    expect(defaultData, isNot(contains('duplicate_values')));
    expect(defaultData['source'], isNot(contains('duplicate_values')));

    final result = await runL10n(['duplicates', '--include-values'], 0);
    final data = result['data'] as Map;
    expect(data['status'], 'passed');
    expect(data['duplicate_values'], {'status': 'complete'});
    expect((data['source'] as Map)['duplicate_values'], {
      'status': 'complete',
      'group_count': 2,
      'groups': [
        {
          'keys': ['alpha', 'omega'],
        },
        {
          'keys': ['copyA', 'copyB', 'copyC'],
        },
      ],
    });
    expect(((data['targets'] as List).single as Map)['duplicate_values'], {
      'status': 'complete',
      'group_count': 1,
      'groups': [
        {
          'keys': ['copyA', 'copyB'],
        },
      ],
    });
    expect(jsonEncode(data).toLowerCase(), isNot(contains('private')));
    for (final entry in before.entries) {
      expect(entry.key.readAsBytesSync(), entry.value);
    }
  });

  test('keeps value coverage partial for ambiguous and invalid ARBs', () async {
    write('l10n.yaml', '');
    write('lib/l10n/app_en.arb', r'''{
  "repeat": "Private first", "\u0072epeat": "Private second",
  "goodOne": "Private repeat", "goodTwo": "Private repeat"
}''');
    write('lib/l10n/app_ar.arb', '{"broken":"Private malformed",}');
    catalog('lib/l10n/app_es.arb', {
      'broken': ['Private nonstring'],
    });
    write('lib/l10n/app_fr.arb', '''{
  "one": "Private target", "two": "Private target",
  "@one": {"example": "Private metadata", "example": "Private metadata"}
}''');

    final data = await localization.duplicates(includeValues: true);
    expect(data['status'], 'failed');
    expect(data['duplicate_values'], {'status': 'partial'});
    expect(
      data['source'],
      containsPair('duplicate_keys', [
        {'key': 'repeat', 'occurrences': 2},
      ]),
    );
    expect(
      data['source'],
      containsPair('duplicate_values', {
        'status': 'partial',
        'reason': 'duplicate_message_keys',
      }),
    );
    final [invalidJson, invalidType, metadataOnly] = targets(data);
    for (final invalid in [invalidJson, invalidType]) {
      expect(invalid['duplicate_values'], {
        'status': 'partial',
        'reason': 'invalid_catalog',
      });
    }
    expect(metadataOnly, containsPair('nested_duplicate_entries', 1));
    expect(metadataOnly['duplicate_values'], {
      'status': 'complete',
      'group_count': 1,
      'groups': [
        {
          'keys': ['one', 'two'],
        },
      ],
    });
    expect(jsonEncode(data), isNot(contains('Private')));
  });

  test('reports incomplete catalog discovery for duplicate values', () async {
    final unconfigured = await localization.duplicates(includeValues: true);
    expect(unconfigured['status'], 'review_required');
    expect(unconfigured['duplicate_values'], {'status': 'partial'});

    write('l10n.yaml', '');
    final missing = await localization.duplicates(includeValues: true);
    expect(missing['status'], 'failed');
    expect(missing['duplicate_values'], {'status': 'partial'});
    expect(missing['gaps'], [
      {'kind': 'catalog_directory_unavailable', 'path': 'lib/l10n'},
    ]);
    expect(
      missing['source'],
      containsPair('duplicate_values', {
        'status': 'partial',
        'reason': 'invalid_catalog',
      }),
    );
  });

  test(
    'bounds duplicate value group evidence while retaining counts',
    () async {
      write('l10n.yaml', '');
      catalog('lib/l10n/app_en.arb', {
        for (var index = 0; index < 130; index++)
          'key${index.toString().padLeft(3, '0')}': 'Private first',
        'x' * 257: 'Private first',
        'zFirst': 'Private second',
        'zSecond': 'Private second',
      });

      final data = await localization.duplicates(includeValues: true);
      final source = data['source'] as Map;
      expect(source['duplicate_values'], {
        'status': 'complete',
        'group_count': 2,
        'groups': [
          {
            'keys': [
              for (var index = 0; index < 128; index++)
                'key${index.toString().padLeft(3, '0')}',
            ],
            'keys_omitted': 3,
          },
        ],
        'groups_omitted': 1,
      });
      expect(jsonEncode(data), isNot(contains('Private')));
    },
  );

  test('uses Flutter defaults only with configuration evidence', () async {
    catalog('lib/l10n/app_en.arb', {'title': 'Title'});
    final unconfigured = await runL10n(['missing'], 4);
    expect((unconfigured['data'] as Map)['configuration'], isNull);
    write('pubspec.yaml', 'name: existing_app\nflutter:\n  generate: true\n');
    final noTargets = await runL10n(['missing'], 4);
    expect((noTargets['data'] as Map)['gaps'], [
      {'kind': 'target_catalogs_missing'},
    ]);
    catalog('lib/l10n/app_fr.arb', {'title': 'Titre'});
    final configured = await runL10n(['missing'], 0);
    final data = configured['data'] as Map;
    expect(data['configuration'], {
      'source': 'pubspec.yaml#flutter.generate',
      'arb_directory': 'lib/l10n',
    });
    expect(data['source'], containsPair('path', 'lib/l10n/app_en.arb'));
    await runL10n(['audit', 'lib/l10n/app_en.arb', 'lib/l10n/app_fr.arb'], 0);
    await runL10n(['missing', 'extra.arb'], 2);

    write('l10n.yaml', 'arb-dir: [broken');
    await runL10n(['missing'], 2);
    for (final unsafe in [
      'arb-dir: ../messages',
      'template-arb-file: ../outside.arb',
      'arb-dir: /tmp',
    ]) {
      write('l10n.yaml', '$unsafe\n');
      await runL10n(['duplicates'], 2);
    }
  });

  test(
    'leaves a linked target unread and reports its inventory gap',
    () async {
      write('l10n.yaml', 'arb-dir: messages\n');
      catalog('messages/app_en.arb', {'title': 'Title'});
      final outside = write(
        'outside.arb',
        '{"title":"untrusted target value","title":"untrusted target value"}',
      );
      Link(p.join(root.path, 'messages', 'app_fr.arb'))
          .createSync(outside.path);
      final report = await runL10n(['duplicates'], 4);
      final data = report['data'] as Map;
      expect(data['targets'], isEmpty);
      expect(data['gaps'], [
        {'kind': 'linked_catalog_skipped', 'path': 'messages/app_fr.arb'},
      ]);
      expect(jsonEncode(data), isNot(contains('untrusted target value')));

      final values = await localization.duplicates(includeValues: true);
      expect(values['status'], 'review_required');
      expect(values['duplicate_values'], {'status': 'partial'});
      expect(values['targets'], isEmpty);
    },
    skip: Platform.isWindows
        ? 'Windows link creation needs a developer-mode or privileged runner.'
        : false,
  );

  test(
    'bounds configured reads and leaves comparisons pending for invalid source',
    () async {
      write('l10n.yaml', 'arb-dir: .\n');
      final source = write('app_en.arb', '{"title":"${'a' * (1024 * 1024)}"}');
      catalog('app_fr.arb', {'title': 'Titre'});
      final result = await runL10n(['missing'], 3);
      final data = result['data'] as Map;
      expect(data['source'], containsPair('message', contains('read limit')));
      final target = (data['targets'] as List).single;
      expect(target, containsPair('reason', 'source_catalog_unavailable'));
      expect(target, isNot(contains('missing_count')));
      expect(source.lengthSync(), greaterThan(1024 * 1024));
    },
  );

  test('reports template filename case mismatch as an inventory gap', () async {
    write('l10n.yaml', 'template-arb-file: App_en.arb\n');
    catalog('lib/l10n/app_en.arb', {'title': 'Title'});
    final selected = File(p.join(root.path, 'lib', 'l10n', 'App_en.arb'));
    final result = await runL10n(['duplicates'], selected.existsSync() ? 4 : 3);
    final data = result['data'] as Map;
    expect(data['targets'], isEmpty);
    expect(data['gaps'], [
      {'kind': 'template_catalog_case_mismatch', 'path': 'lib/l10n/app_en.arb'},
    ]);
  });

  test('reports coverage for each catalog without exposing message values', () {
    const source = {
      '@@locale': 'en',
      'welcome': 'Welcome',
      'save': 'Save',
      'month': 'January',
      'brand': 'Example Brand',
    };
    const french = {
      '@@locale': 'fr',
      'welcome': 'Bienvenue',
      'month': '   ',
      'brand': 'Example Brand',
      'legacy': 'Legacy value',
    };
    catalog('l10n/app_en.arb', source);
    catalog('l10n/app_fr.arb', french);
    catalog('l10n/app_es.arb', {
      '@@locale': 'es',
      'welcome': 'Bienvenido',
      'save': 'Guardar',
      'month': 'Enero',
      'brand': 'Nombre',
    });

    final result = localization.audit('l10n/app_en.arb', [
      'l10n/app_fr.arb',
      'l10n/app_es.arb',
    ]);
    expect(result['status'], 'failed');
    expect(result['counts'], {'targets': 2, 'errors': 1, 'warnings': 3});
    expect(result['source'], {
      'path': 'l10n/app_en.arb',
      'locale': 'en',
      'message_count': 4,
    });
    final broken = targets(result).first;
    expect(broken['status'], 'failed');
    expect(broken['counts'], {
      'messages': 4,
      'present': 3,
      'missing': 1,
      'untranslated_candidates': 2,
      'obsolete_candidates': 1,
      'placeholder_metadata_checked': 0,
      'placeholder_metadata_unchecked': 0,
      'placeholder_metadata_mismatches': 0,
    });
    final findings = broken['findings']! as List<Map<String, Object?>>;
    expect(findings, [
      {
        'kind': 'untranslated_candidate',
        'key': 'brand',
        'severity': 'warning',
        'status': 'review_required',
        'reason': 'identical_to_source',
      },
      {
        'kind': 'untranslated_candidate',
        'key': 'month',
        'severity': 'warning',
        'status': 'review_required',
        'reason': 'blank',
      },
      {
        'kind': 'missing_translation',
        'key': 'save',
        'severity': 'error',
        'status': 'failed',
      },
      {
        'kind': 'obsolete_key_candidate',
        'key': 'legacy',
        'severity': 'warning',
        'status': 'review_required',
      },
    ]);
    expect(targets(result).last['status'], 'passed');
    final encoded = jsonEncode(result);
    expect(encoded, isNot(contains('Example Brand')));
    expect(encoded, isNot(contains('Legacy value')));
    expect(
      File(p.join(root.path, 'l10n', 'app_fr.arb')).readAsStringSync(),
      jsonEncode(french),
    );
  });

  test('compares declared placeholder names, types and formats', () {
    catalog('source.arb', {
      'summary': 'From {start} to {end}, {total}',
      '@summary': {
        'description': 'Source metadata',
        'placeholders': {
          'start': {},
          'end': {},
          'total': {'type': 'double', 'format': 'currency'},
        },
      },
    });
    catalog('target.arb', {
      'summary': 'De {start} à {alternate}, {total}',
      '@summary': {
        'description': 'Translated metadata',
        'placeholders': {
          'start': {},
          'alternate': {},
          'total': {'type': 'int', 'format': 'decimalPattern'},
        },
      },
    });

    final result = localization.audit('source.arb', ['target.arb']);
    final target = targets(result).single;
    expect(target['locale'], isNull);
    expect(
      target['counts'],
      containsPair('placeholder_metadata_mismatches', 1),
    );
    expect(target['counts'], containsPair('placeholder_metadata_checked', 1));
    expect(target['findings'], [
      {
        'kind': 'placeholder_metadata_mismatch',
        'key': 'summary',
        'severity': 'error',
        'status': 'failed',
        'missing_placeholders': ['end'],
        'extra_placeholders': ['alternate'],
        'attribute_mismatches': [
          {'placeholder': 'total', 'attribute': 'type'},
          {'placeholder': 'total', 'attribute': 'format'},
        ],
      },
    ]);
  });

  test(
    'allows absent translated metadata and records unchecked declarations',
    () {
      catalog('source.arb', {
        'summary': 'Total {total}',
        '@summary': {
          'placeholders': {
            'total': {'type': 'double', 'example': '1.25'},
          },
        },
      });
      catalog('target.arb', {'summary': 'Suma {total}'});

      final result = localization.audit('source.arb', ['target.arb']);
      final target = targets(result).single;
      expect(result['status'], 'passed');
      expect(target['findings'], isEmpty);
      expect(target['counts'], containsPair('placeholder_metadata_checked', 0));
      expect(
        target['counts'],
        containsPair('placeholder_metadata_unchecked', 1),
      );
      expect(result['limitations'], contains(contains('ICU')));
    },
  );

  test('returns review_required when only untranslated candidates remain', () {
    catalog('source.arb', {'product': 'DevKit'});
    catalog('target.arb', {'product': 'DevKit'});

    final result = localization.audit('source.arb', ['target.arb']);
    expect(result['status'], 'review_required');
    expect(result['counts'], {'targets': 1, 'errors': 0, 'warnings': 1});
  });

  test(
    'rejects duplicate JSON object keys including decoded and nested keys',
    () {
      catalog('source.arb', {'title': 'Title'});
      for (final input in [
        '{"title":"Título","title":"Título"}',
        r'{"title":"Título","titl\u0065":"Otro"}',
        '{"title":"Título","@title":{"placeholders":{"name":{},"name":{}}}}',
        '{"title":"Título","@title":{"examples":[{"a":1,"a":2}]}}',
      ]) {
        write('target.arb', input);
        expect(
          () => localization.audit('source.arb', ['target.arb']),
          throwsA(
            isA<FormatException>().having(
              (error) => error.message,
              'message',
              contains('Duplicate JSON'),
            ),
          ),
          reason: input,
        );
      }
    },
  );

  test('rejects malformed or incompatible catalog structures', () {
    catalog('source.arb', {'title': 'Title'});
    for (final input in [
      '',
      'title: Título',
      '{"title":"Título",}',
      '{"title":"Título",//comment\n"subtitle":"A"}',
      '[{"title":"Título"}]',
      '{"@@locale":12,"title":"Título"}',
      '{"title":false}',
      '{"not a key":"Título"}',
      '{"@title":{},"subtitle":"A"}',
      '{"title":"Título","@title":null}',
      '{"title":"Título","@title":{"placeholders":[]}}',
      '{"title":"Título","@title":{"placeholders":{"name":"String"}}}',
      '{"title":"Título","@title":{"placeholders":{"name":{"type":true}}}}',
    ]) {
      write('target.arb', input);
      expect(
        () => localization.audit('source.arb', ['target.arb']),
        throwsA(isA<FormatException>()),
        reason: input,
      );
    }

    write('target.arb', '').writeAsBytesSync([0xff, 0xff]);
    expect(
      () => localization.audit('source.arb', ['target.arb']),
      throwsA(isA<FormatException>()),
    );

    catalog('source.arb', {'@@locale': 'en'});
    catalog('target.arb', {'title': 'Título'});
    expect(
      () => localization.audit('source.arb', ['target.arb']),
      throwsA(isA<FormatException>()),
    );
  });

  test(
    'rejects paths outside the project, duplicate inputs and directories',
    () {
      catalog('source.arb', {'title': 'Title'});
      catalog('target.arb', {'title': 'Título'});
      Directory(p.join(root.path, 'directory.arb')).createSync();

      for (final inputs in [
        <String>[],
        ['../target.arb'],
        ['source.arb'],
        ['target.arb', 'TARGET.arb'],
        ['target.json'],
        ['directory.arb'],
        ['missing.arb'],
      ]) {
        expect(
          () => localization.audit('source.arb', inputs),
          throwsA(isA<FormatException>()),
          reason: inputs.toString(),
        );
      }
    },
  );

  test(
    'rejects symlinked catalogs and parent directories',
    () {
      catalog('source.arb', {'title': 'Title'});
      final target = write('real/target.arb', '{"title":"Título"}');
      Link(p.join(root.path, 'link.arb')).createSync(target.path);
      Link(p.join(root.path, 'linked')).createSync(target.parent.path);
      for (final input in ['link.arb', 'linked/target.arb']) {
        expect(
          () => localization.audit('source.arb', [input]),
          throwsA(isA<FormatException>()),
        );
      }
    },
    skip: Platform.isWindows
        ? 'Windows link creation needs a developer-mode or privileged runner.'
        : false,
  );
}
