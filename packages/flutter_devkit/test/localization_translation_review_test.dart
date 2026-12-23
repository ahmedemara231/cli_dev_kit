import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  const configuration = 'l10n.yaml';
  const source = 'strings/messages_en.arb';
  const target = 'strings/messages_ar.arb';
  const candidate = 'drafts/translation.json';
  const welcome = 'Confidential Arabic wording for {name}';
  const sourceMessages = {
    '@@locale': 'en',
    'welcome': 'Confidential source wording for {name}',
    '@welcome': {
      'description': 'Confidential metadata',
      'placeholders': {
        'name': {'type': 'String'},
      },
    },
    'items': '{count, plural, one {Confidential} other {{count} Confidential}}',
    '@items': {
      'placeholders': {
        'count': {'type': 'int'},
      },
    },
  };
  const targetMessages = {'@@locale': 'ar', 'welcome': ' \t\n'};
  late Directory root;

  File file(String relative) => File(p.join(root.path, relative));

  File write(String relative, String contents) {
    final output = file(relative);
    output.parent.createSync(recursive: true);
    output.writeAsStringSync(contents);
    return output;
  }

  void writeJson(String relative, Object? contents) {
    write(relative, jsonEncode(contents));
  }

  String digest(File input) =>
      sha256.convert(input.readAsBytesSync()).toString();

  Map<String, String> tree() => {
    for (final entry in root.listSync(recursive: true, followLinks: false))
      p.relative(entry.path, from: root.path): switch (entry) {
        File() => digest(entry),
        Link() => entry.targetSync(),
        _ => 'directory',
      },
  };

  Future<Map<String, dynamic>> run(List<String> arguments, int expected) async {
    final stdout = StringBuffer();
    final stderr = StringBuffer();
    final exit = await DevKitCli(stdout: stdout, stderr: stderr).run([
      '--project',
      root.path,
      '--json',
      '--offline',
      '--no-ai',
      ...arguments,
    ]);
    expect(exit, expected, reason: '$stdout\n$stderr');
    return jsonDecode(stdout.toString()) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> review({
    String key = 'welcome',
    String targetPath = target,
    String candidatePath = candidate,
    List<String> flags = const [],
    int exit = 0,
  }) async {
    final before = tree();
    final result = await run([
      'l10n',
      'review-translation',
      targetPath,
      key,
      candidatePath,
      ...flags,
    ], exit);
    expect(tree(), before);
    expect(jsonEncode(result), isNot(contains('Confidential')));
    return result;
  }

  setUp(() async {
    root = Directory.systemTemp.createTempSync('devkit translation review ');
    await run(['init'], 0);
    write(
      configuration,
      'arb-dir: strings\ntemplate-arb-file: messages_en.arb\n',
    );
    writeJson(source, sourceMessages);
    writeJson(target, targetMessages);
    writeJson(candidate, {'welcome': welcome});
  });

  tearDown(() => root.deleteSync(recursive: true));

  test('reviews a blank translation without writes or echoed values', () async {
    final data = (await review())['data'] as Map;
    expect(data['status'], 'reviewed');
    expect(data['scope'], 'reviewed_arb_translation');
    expect(data['key'], 'welcome');
    expect(data['target_state'], 'blank');
    expect(data['target_locale'], 'ar');
    expect(data['placeholders'], ['name']);
    expect(data['identical_to_source'], isFalse);
    for (final (field, path) in [
      ('source', source),
      ('target', target),
      ('configuration', configuration),
      ('candidate', candidate),
    ]) {
      expect(data['${field}_path'], path);
      expect(data['${field}_sha256'], digest(file(path)));
    }
    final plan = data['plan_sha256'] as String;
    expect(plan, matches(r'^[0-9a-f]{64}$'));
    expect((await review())['data'], data);
    expect((await review(flags: ['--expect-plan', plan]))['data'], data);
  });

  test(
    'reviews a missing translation with locale-specific plural branches',
    () async {
      writeJson(candidate, {
        'items':
            '{count, plural, zero {Confidential} one {Confidential} '
            'two {Confidential} few {{count} Confidential} '
            'many {{count} Confidential} other {{count} Confidential}}',
      });
      final data = (await review(key: 'items'))['data'] as Map;
      expect(data['status'], 'reviewed');
      expect(data['target_state'], 'missing');
      expect(data['placeholders'], ['count']);
    },
  );

  test('treats a source-identical candidate as an advisory', () async {
    writeJson(candidate, {'welcome': sourceMessages['welcome']});
    final data = (await review())['data'] as Map;
    expect(data['status'], 'reviewed');
    expect(data['identical_to_source'], isTrue);
  });

  test(
    'rejects mismatched placeholders and unsupported message syntax',
    () async {
      for (final (key, text) in [
        ('welcome', 'Confidential'),
        ('welcome', 'Confidential {other}'),
        ('welcome', 'Confidential {name} and {extra}'),
        ('welcome', 'Confidential {name'),
        ('welcome', '{name, select, other {Confidential}}'),
        ('welcome', 'Confidential {name, date, ::yMd}'),
        ('items', 'Confidential {count}'),
        ('items', '{count, selectordinal, other {{count} Confidential}}'),
      ]) {
        writeJson(candidate, {key: text});
        await review(key: key, exit: 2);
      }

      writeJson(source, {
        ...sourceMessages,
        '@welcome': {
          'placeholders': {
            'name': {'type': 'ConfidentialType'},
          },
        },
      });
      writeJson(candidate, {'welcome': welcome});
      await review(exit: 2);
      writeJson(source, sourceMessages);
      writeJson(target, {
        ...targetMessages,
        '@welcome': {
          'placeholders': {
            'name': {'type': 'DateTime'},
          },
        },
      });
      await review(exit: 2);
    },
  );

  test('requires a bounded JSON object with only the requested nonblank string', () async {
    for (final contents in [
      '{"welcome":',
      r'{"welcome":"Confidential {name}","\u0077elcome":"Confidential {name}"}',
      jsonEncode({'welcome': null}),
      jsonEncode({'welcome': ' \t\n'}),
      jsonEncode({'welcome': welcome, '@welcome': {}}),
      jsonEncode({'welcome': welcome, 'items': 'Confidential'}),
      jsonEncode({'other': welcome}),
      jsonEncode([welcome]),
      jsonEncode({'welcome': '$welcome${'x' * (1024 * 1024)}'}),
    ]) {
      write(candidate, contents);
      await review(exit: 2);
    }
    final directory = Directory(p.join(root.path, 'drafts', 'folder.json'));
    directory.createSync();
    await review(candidatePath: 'drafts/folder.json', exit: 2);
    await review(candidatePath: file(candidate).absolute.path, exit: 2);
    await review(candidatePath: '../translation.json', exit: 2);
  });

  test('refuses symlinked candidates', () async {
    final link = Link(p.join(root.path, 'drafts', 'alias.json'));
    link.createSync(file(candidate).path);
    await review(candidatePath: 'drafts/alias.json', exit: 2);
  }, skip: Platform.isWindows ? 'Requires permission to create links.' : false);

  test('refuses nonblank and protected target slots', () async {
    writeJson(target, {...targetMessages, 'welcome': 'Confidential existing'});
    await review(exit: 2);
    writeJson(target, targetMessages);

    final config = file('devkit.yaml');
    final text = config.readAsStringSync();
    expect(text, contains('protected_paths: []'));
    config.writeAsStringSync(
      text.replaceFirst('protected_paths: []', 'protected_paths: [strings]'),
    );
    final result = await review(exit: 2);
    expect(jsonEncode(result).toLowerCase(), contains('protected'));
  });

  test('requires an exact configured target and source key', () async {
    writeJson('other/messages_ar.arb', targetMessages);
    for (final path in [
      source,
      'other/messages_ar.arb',
      'strings/messages_AR.arb',
    ]) {
      await review(targetPath: path, exit: 2);
    }
    writeJson(candidate, {'other': welcome});
    await review(key: 'other', exit: 2);
    writeJson(candidate, {'welcome': welcome});
    writeJson(target, {...targetMessages, '@@locale': 'en'});
    await review(exit: 2);
  });

  test('rejects a stale plan after valid changes to any bound input', () async {
    final data = (await review())['data'] as Map;
    final plan = data['plan_sha256'] as String;
    final flags = ['--expect-plan', plan];
    for (final path in [configuration, source, target, candidate]) {
      final input = file(path);
      final original = input.readAsBytesSync();
      input.writeAsStringSync('\n', mode: FileMode.append);
      final updated = (await review())['data'] as Map;
      expect(updated['plan_sha256'], isNot(plan), reason: path);
      await review(flags: flags, exit: 2);
      input.writeAsBytesSync(original);
    }
    await review(flags: ['--expect-plan', 'invalid'], exit: 2);
    await review(flags: ['--expect-plan', '0' * 64], exit: 2);
    expect((await review(flags: flags))['data'], data);
  });
}
