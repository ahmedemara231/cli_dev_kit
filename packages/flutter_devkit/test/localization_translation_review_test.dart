import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:flutter_devkit/src/config_edit_writer.dart';
import 'package:flutter_devkit/src/localization.dart';
import 'package:flutter_devkit/src/project.dart';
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

  Future<Map<String, dynamic>> apply({
    String key = 'welcome',
    String candidatePath = candidate,
    String? plan,
    bool dryRun = false,
    required int exit,
  }) async {
    final before = tree();
    final result = await run([
      'l10n',
      'apply-translation',
      target,
      key,
      candidatePath,
      if (dryRun) '--dry-run',
      if (plan != null) ...['--expect-plan', plan],
    ], exit);
    if (dryRun || exit != 0) expect(tree(), before);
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

  group('nested select and plural translation review', () {
    const key = 'parcelSummary';
    const sourcePlural =
        '{count, plural, one {Confidential parcel} '
        'other {{count} Confidential parcels}}';
    const targetPlural =
        '{count, plural, zero {Confidential لا طرود} '
        'one {طرد واحد} two {طردان} few {{count} طرود} '
        'many {{count} طردًا} other {{count} طرد}}';
    const translation =
        '{delivery, select, pickup {$targetPlural} '
        'other {Confidential Arabic fallback}}';

    void prepareSource({String delivery = 'String', String count = 'int'}) {
      writeJson(source, {
        ...sourceMessages,
        key:
            '{delivery, select, pickup {$sourcePlural} '
            'other {Confidential English fallback}}',
        '@$key': {
          'placeholders': {
            'delivery': {'type': delivery},
            'count': {'type': count},
          },
        },
      });
    }

    setUp(prepareSource);

    test(
      'preserves both typed roles and accepts target plural branches',
      () async {
        writeJson(candidate, {key: translation});
        final data = (await review(key: key))['data'] as Map;
        expect(data['status'], 'reviewed');
        expect(data['target_state'], 'missing');
        expect(data['target_locale'], 'ar');
        expect(data['placeholders'], ['count', 'delivery']);
        expect(data['candidate_sha256'], digest(file(candidate)));
        expect(
          (await review(
            key: key,
            flags: ['--expect-plan', data['plan_sha256'] as String],
          ))['data'],
          data,
        );
      },
    );

    test('refuses incompatible roles and missing choice fallbacks', () async {
      for (final (value, reason) in [
        (
          '{delivery, plural, one {$targetPlural} other {Confidential fallback}}',
          'preserve source placeholder names and roles',
        ),
        (
          '{delivery, select, pickup {{count, select, one {Confidential} other {{count}}}} other {Confidential fallback}}',
          'preserve source placeholder names and roles',
        ),
        (
          '{delivery, select, pickup {{count} Confidential} other {Confidential fallback}}',
          'preserve source placeholder names and roles',
        ),
        ('{delivery, select, pickup {$targetPlural}}', 'missing_other_choice'),
        (
          '{delivery, select, pickup {{count, plural, one {Confidential}}} other {Confidential fallback}}',
          'missing_other_choice',
        ),
      ]) {
        writeJson(candidate, {key: value});
        final response = await review(key: key, exit: 2);
        expect(response['message'], contains(reason));
      }
    });

    test('checks each source declaration against its typed role', () async {
      writeJson(candidate, {key: translation});
      for (final (delivery, count) in [('int', 'int'), ('String', 'String')]) {
        prepareSource(delivery: delivery, count: count);
        final response = await review(key: key, exit: 2);
        expect(
          response['message'],
          contains('Unsupported ARB placeholder type or role'),
        );
      }
    });
  });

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

  group('apply reviewed translations', () {
    const backupDirectory = '.devkit/l10n-edits';

    void expectOnlyTargetAndBackupChanged(Map<String, String> before) {
      final nativeTarget = p.join('strings', 'messages_ar.arb');
      final nativeStorage = p.join('.devkit', 'l10n-edits');
      final unchanged = tree()
        ..remove(nativeTarget)
        ..removeWhere(
          (path, _) => path == nativeStorage || p.isWithin(nativeStorage, path),
        );
      if (!before.containsKey('.devkit')) {
        expect(unchanged.remove('.devkit'), 'directory');
      }
      expect(unchanged, {...before}..remove(nativeTarget));
    }

    test('appends one message and preserves exact CRLF and backup bytes', () async {
      const prefix =
          '{\r\n  "@@locale" : "ar",\r\n'
          '  "existing" : "Confidential\\u0020existing"';
      const suffix = '\r\n}\t \r\n';
      final input = write(target, '$prefix$suffix');
      writeJson('strings/messages_fr.arb', {
        '@@locale': 'fr',
        'welcome': 'Bonjour',
      });
      write(
        'strings/app_localizations.dart',
        '// Confidential generated output',
      );
      final posix = Platform.isLinux || Platform.isMacOS;
      if (posix) {
        expect(Process.runSync('chmod', ['0640', input.path]).exitCode, 0);
      }
      final original = input.readAsBytesSync();
      final originalMode = input.statSync().mode & 0xfff;
      final before = tree();
      final preview = (await review())['data'] as Map;
      expect(preview['target_state'], 'missing');
      expect(preview['replacement_sha256'], matches(r'^[0-9a-f]{64}$'));
      expect((await apply(dryRun: true, exit: 0))['data'], preview);
      await apply(exit: 7);
      await apply(plan: 'not-a-digest', exit: 2);
      await apply(plan: '0' * 64, exit: 2);

      final plan = preview['plan_sha256'] as String;
      final applied = (await apply(plan: plan, exit: 0))['data'] as Map;
      expect(applied['status'], 'applied');
      expect(applied['replacement_sha256'], preview['replacement_sha256']);
      expect(digest(input), preview['replacement_sha256']);
      final refreshed = input.readAsStringSync();
      expect(refreshed, startsWith('$prefix,\r\n'));
      expect(refreshed, endsWith(suffix));
      expect(refreshed.replaceAll('\r\n', ''), isNot(contains('\n')));
      expect(jsonDecode(refreshed), {
        ...(jsonDecode(utf8.decode(original)) as Map),
        'welcome': welcome,
      });

      final backupPath = applied['backup'] as String;
      expect(backupPath, startsWith('$backupDirectory/edit-'));
      final backup = file(backupPath);
      expect(backup.readAsBytesSync(), original);
      if (posix) {
        const ownerOnlyDirectory = 0x1c0; // 0700.
        expect(input.statSync().mode & 0xfff, originalMode);
        expect(backup.statSync().mode & 0xfff, originalMode);
        expect(backup.parent.statSync().mode & 0xfff, ownerOnlyDirectory);
        expect(
          backup.parent.parent.statSync().mode & 0xfff,
          ownerOnlyDirectory,
        );
      }
      expectOnlyTargetAndBackupChanged(before);

      await apply(plan: plan, exit: 2);
      expect(backup.readAsBytesSync(), original);

      writeJson(candidate, {
        'items':
            '{count, plural, one {Confidential} other {{count} Confidential}}',
      });
      final secondPlan =
          (await review(key: 'items'))['data']['plan_sha256'] as String;
      final second =
          (await apply(key: 'items', plan: secondPlan, exit: 0))['data'] as Map;
      final secondBackup = second['backup'] as String;
      expect(secondBackup, startsWith('$backupDirectory/edit-'));
      expect(secondBackup, isNot(backupPath));
      expect(file(secondBackup).readAsStringSync(), refreshed);
      expect(backup.readAsBytesSync(), original);
    }, skip: !(Platform.isLinux || Platform.isMacOS || Platform.isWindows));

    for (final (label, oldToken) in [
      ('empty', '""'),
      ('escaped whitespace', r'"\u0020\t\r\n"'),
      ('literal Unicode whitespace', '"\u2003\u00a0"'),
    ]) {
      test('replaces only the top-level $label string token', () async {
        const escapedKey = r'"w\u0065lcome"';
        final prefix =
            '\uFEFF{\r\n'
            '  "@@locale": "ar",\r\n'
            '  "first" : "عربي 📦",\r\n'
            '  "nearby" : $oldToken,\r\n'
            '  "@nearby": {"nested":[{"welcome":$oldToken}]},\r\n'
            '  $escapedKey \t:\t ';
        final suffix =
            ',\r\n'
            '  "@welcome" : {"placeholders":{"name":{"type":"String"}}},\r\n'
            '  "last" : $oldToken\r\n'
            '}\t \r\n';
        const translation = r'Confidential مرحبًا، "{name}" \ نهاية';
        final input = write(target, '$prefix$oldToken$suffix');
        writeJson(candidate, {'welcome': translation});
        final original = input.readAsBytesSync();
        final expected = utf8.encode(
          '$prefix${jsonEncode(translation)}$suffix',
        );
        final before = tree();
        final preview = (await review())['data'] as Map;
        expect(preview['target_state'], 'blank');
        expect(
          preview['replacement_sha256'],
          sha256.convert(expected).toString(),
        );
        expect((await apply(dryRun: true, exit: 0))['data'], preview);
        await apply(exit: 7);

        final plan = preview['plan_sha256'] as String;
        final applied = (await apply(plan: plan, exit: 0))['data'] as Map;
        expect(applied['status'], 'applied');
        expect(applied['replacement_sha256'], preview['replacement_sha256']);
        expect(input.readAsBytesSync(), expected);
        final backupPath = applied['backup'] as String;
        expect(backupPath, startsWith('$backupDirectory/edit-'));
        expect(file(backupPath).readAsBytesSync(), original);
        expectOnlyTargetAndBackupChanged(before);
        await apply(plan: plan, exit: 2);
      }, skip: !ConfigEditWriter.isSupported);
    }

    test(
      'refuses blank-slot approval after same-length drift or a nonblank edit',
      () async {
        final input = write(target, r'{"@@locale":"ar","welcome":"\u0020"}');
        final original = input.readAsBytesSync();
        final preview = (await review())['data'] as Map;
        final plan = preview['plan_sha256'] as String;

        input.writeAsStringSync(r'{"@@locale":"ar","welcome":"\u0009"}');
        expect(input.lengthSync(), original.length);
        final changed = (await review())['data'] as Map;
        expect(changed['target_state'], 'blank');
        expect(changed['replacement_sha256'], preview['replacement_sha256']);
        expect(changed['plan_sha256'], isNot(plan));
        await apply(plan: plan, exit: 2);

        writeJson(target, {
          ...targetMessages,
          'welcome': 'Confidential existing {name}',
        });
        final refusal = await apply(plan: plan, exit: 2);
        expect(jsonEncode(refusal), contains('nonblank'));
      },
    );

    test(
      'refuses stale approval for changed inputs and candidate path',
      () async {
        writeJson(target, {'@@locale': 'ar'});
        const alternate = 'other/translation.json';
        write(alternate, file(candidate).readAsStringSync());
        final plan = (await review())['data']['plan_sha256'] as String;
        final other = (await review(candidatePath: alternate))['data'] as Map;
        expect(other['plan_sha256'], isNot(plan));
        await apply(candidatePath: alternate, plan: plan, exit: 2);
        for (final path in [configuration, source, target, candidate]) {
          final input = file(path);
          final original = input.readAsBytesSync();
          input.writeAsStringSync('\n', mode: FileMode.append);
          final updated = (await review())['data'] as Map;
          expect(updated['plan_sha256'], isNot(plan), reason: path);
          await apply(plan: plan, exit: 2);
          input.writeAsBytesSync(original);
        }
      },
    );

    test(
      'refuses an effectively protected target or recovery directory',
      () async {
        writeJson(target, {'@@locale': 'ar'});
        final plan = (await review())['data']['plan_sha256'] as String;
        final config = file('devkit.yaml');
        final contents = config.readAsStringSync();
        expect(contents, contains('protected_paths: []'));
        for (final path in [target, backupDirectory]) {
          config.writeAsStringSync(
            contents.replaceFirst(
              'protected_paths: []',
              'protected_paths: [$path]',
            ),
          );
          final result = await apply(plan: plan, exit: 2);
          expect(jsonEncode(result).toLowerCase(), contains('protected'));
        }
      },
    );

    test('rechecks candidate bytes after native staging', () async {
      final input = write(target, '{"@@locale":"ar"}\n');
      final original = input.readAsBytesSync();
      final project = Project.find(path: root.path);
      final service = LocalizationService(project);
      final writer = ConfigEditWriter.forLocalization(project, target);
      final capture = await service.reviewTranslation(
        target,
        'welcome',
        candidate,
      );
      const alternate = {'welcome': 'Confidential changed wording for {name}'};
      String? stagedBackup;
      await expectLater(
        writer.replace(
          originalBytes: capture.originalBytes,
          candidateBytes: capture.replacementBytes,
          recheck: () {
            service.verifyTranslationInputs(capture.evidence);
            return const [];
          },
          onStaged: (backup) {
            stagedBackup = backup;
            expect(file(backup).readAsBytesSync(), original);
            writeJson(candidate, alternate);
          },
        ),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            contains('inputs changed'),
          ),
        ),
      );
      expect(stagedBackup, isNotNull);
      expect(file(stagedBackup!).parent.existsSync(), isFalse);
      expect(input.readAsBytesSync(), original);
      expect(jsonDecode(file(candidate).readAsStringSync()), alternate);
    }, skip: !ConfigEditWriter.isSupported);
  });
}
