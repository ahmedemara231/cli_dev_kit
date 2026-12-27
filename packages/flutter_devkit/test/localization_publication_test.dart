import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/create_journal.dart';
import 'package:flutter_devkit/src/localization_generation.dart';
import 'package:flutter_devkit/src/project.dart';
import 'package:test/test.dart';

void main() {
  const entrypoint = 'lib/strings/app_localizations.dart';
  const arabic = 'lib/strings/app_localizations_ar.dart';
  const paths = [entrypoint, arabic];
  final outputs = {
    entrypoint: utf8.encode('// Private entrypoint\r\n'),
    arabic: utf8.encode('// Private مرحبًا\n'),
  };
  late Directory root;
  late Project project;

  setUp(() {
    root = Directory.systemTemp.createTempSync('devkit localization receipt ');
    project = Project.find(path: root.path);
  });

  tearDown(() => root.deleteSync(recursive: true));

  Map<String, String> hashes(Map<String, List<int>> files) => {
    for (final file in files.entries)
      file.key: sha256.convert(file.value).toString(),
  };

  String publish(Map<String, List<int>> files, {bool complete = true}) {
    final operation = CreateJournal(project).begin(hashes(files));
    for (final entry in files.entries) {
      final file = File(project.resolve(entry.key));
      file.parent.createSync(recursive: true);
      file.writeAsBytesSync(entry.value);
      operation.markCreated(entry.key);
    }
    if (complete) operation.complete();
    return operation.id;
  }

  Map<String, String> snapshot() => {
    for (final entity in root.listSync(recursive: true, followLinks: false))
      entity.path: switch (entity) {
        File() => sha256.convert(entity.readAsBytesSync()).toString(),
        Link() => entity.targetSync(),
        _ => 'directory',
      },
  };

  final redactedFormatError = throwsA(
    isA<FormatException>().having(
      (error) => error.toString(),
      'diagnostic',
      isNot(contains('Private')),
    ),
  );

  void reject(
    String id, {
    Iterable<String> destinations = paths,
    List<String> protectedPaths = const [],
  }) {
    final before = snapshot();
    expect(
      () => captureLocalizationPublication(
        project,
        id,
        destinations,
        protectedPaths,
      ),
      redactedFormatError,
    );
    expect(snapshot(), before);
  }

  test('captures exact completed bytes without changing files or receipts', () {
    final id = publish(outputs);
    final before = snapshot();
    final captured = captureLocalizationPublication(
      project,
      id,
      paths.reversed,
      ['lib/other'],
    );
    expect(captured, outputs);
    expect(snapshot(), before);
  });

  test('requires completion even when every creation was recorded', () {
    final id = publish(outputs, complete: false);
    reject(id);
    reject('create-00000000000000000000000000000000');
  });

  test('requires the exact set of recorded destinations', () {
    final id = publish(outputs);
    File(project.resolve('lib/extra.dart'))
        .writeAsStringSync('// Private extra');
    for (final destinations in [
      [entrypoint],
      [entrypoint, entrypoint],
      [...paths, 'lib/extra.dart'],
      [entrypoint, 'lib/extra.dart'],
      [entrypoint, arabic.toUpperCase()],
    ]) {
      reject(id, destinations: destinations);
    }
  });

  test('preserves edited and missing outputs after completion', () {
    final id = publish(outputs);
    final file = File(project.resolve(arabic));
    final changed = file.readAsBytesSync()..last = 32;
    file.writeAsBytesSync(changed);
    reject(id);
    file.deleteSync();
    reject(id);
  });

  test('respects current output and backup protections', () {
    final id = publish(outputs);
    for (final path in [arabic, 'lib/strings', '.devkit/l10n-edits']) {
      reject(id, protectedPaths: [path]);
    }
  });

  test('rejects an empty output even with a matching receipt', () {
    final id = publish({...outputs, arabic: <int>[]});
    reject(id);
  });

  test('enforces the byte limit across the full publication', () {
    const half = maxProjectDocumentBytes ~/ 2;
    final id = publish({
      entrypoint: utf8.encode('a' * half),
      arabic: utf8.encode('b' * (half + 1)),
    });
    reject(id);
  });

  test(
    'rejects linked outputs and parent directories with matching bytes',
    () {
      final id = publish(outputs);
      final file = File(project.resolve(arabic));
      final moved = file.renameSync(project.resolve('lib/moved.dart'));
      final link = Link(file.path)..createSync(moved.path);
      reject(id);
      link.deleteSync();
      moved.renameSync(file.path);
      final directory = file.parent;
      final movedDirectory = directory.renameSync(project.resolve('lib/moved'));
      Link(directory.path).createSync(movedDirectory.path);
      reject(id);
    },
    skip: Platform.isWindows
        ? 'Windows link creation needs a developer-mode or privileged runner.'
        : false,
  );

  const english = 'lib/strings/app_localizations_en.dart';
  final original = {...outputs, english: utf8.encode('// Private English\n')};
  final staged = {...original, arabic: utf8.encode('// Private أهلاً\r\n')};
  final regenerated = {
    ...staged,
    english: utf8.encode('// Private new English\r\n'),
  };
  late String prior;

  Future<({String transactionId, String backup})> refresh({
    String? transactionId,
    Map<String, List<int>>? files,
    Map<String, String>? baseline,
    List<String> Function()? recheck,
    Future<void> Function()? verifyInputs,
    String? untranslatedReport,
  }) {
    final candidate = files ?? staged;
    return refreshLocalizationPublication(
      project: project,
      transactionId: transactionId ?? prior,
      planDigest: sha256
          .convert(utf8.encode(jsonEncode(hashes(candidate))))
          .toString(),
      entrypoint: entrypoint,
      files: candidate,
      baselineHashes: baseline ?? hashes(original),
      recheck: recheck ?? () => const [],
      verifyInputs: verifyInputs,
      untranslatedReport: untranslatedReport,
    );
  }

  Future<void> refuse(Future<Object> Function() attempt) async {
    final before = snapshot();
    await expectLater(attempt(), throwsFormatException);
    expect(snapshot(), before);
  }

  void rejectInspection(
    String id, {
    Iterable<String>? destinations,
    String? untranslatedReport,
  }) {
    final before = snapshot();
    expect(
      () => inspectLocalizationRefresh(
        project,
        id,
        entrypoint,
        destinations ?? original.keys,
        [],
        untranslatedReport: untranslatedReport,
      ),
      redactedFormatError,
    );
    expect(snapshot(), before);
  }

  test('selects one changed locale and preserves the published report', () {
    const report = 'reports/untranslated.json';
    final baseline = {...original, report: utf8.encode('{}\n')};
    final generated = {
      ...regenerated,
      entrypoint: [...original[entrypoint]!],
      report: utf8.encode('{}\n'),
    };
    final previous = hashes(baseline);
    final preview = hashes(generated);
    final result = selectLocalizationRefresh(
      baseline: baseline,
      generated: generated,
      entrypoint: entrypoint,
      selected: english,
      untranslatedReport: report,
    );
    expect(result, {...baseline, english: regenerated[english]!});
    expect(hashes(baseline), previous);
    expect(hashes(generated), preview);
  });

  test(
    'refuses mismatched outputs, changed metadata and invalid selections',
    () {
      const report = 'reports/untranslated.json';
      const extra = 'lib/strings/app_localizations_fr.dart';
      final bytes = utf8.encode('Private changed');
      void invalid({
        Map<String, List<int>>? baseline,
        Map<String, List<int>>? generated,
        String selected = arabic,
        String? untranslatedReport,
      }) {
        expect(
          () => selectLocalizationRefresh(
            baseline: baseline ?? original,
            generated: generated ?? regenerated,
            entrypoint: entrypoint,
            selected: selected,
            untranslatedReport: untranslatedReport,
          ),
          redactedFormatError,
        );
      }

      invalid(selected: extra);
      invalid(selected: entrypoint);
      invalid(selected: english, generated: staged);
      invalid(selected: arabic.toUpperCase());
      invalid(generated: {...regenerated, arabic: <int>[]});
      invalid(generated: {...regenerated, extra: bytes});
      invalid(generated: {...regenerated}..remove(english));
      invalid(generated: {...regenerated, extra: bytes}..remove(english));
      invalid(generated: {...regenerated, entrypoint: bytes});
      invalid(
        baseline: {...original}..remove(entrypoint),
        generated: {...regenerated}..remove(entrypoint),
      );
      invalid(untranslatedReport: report);
      invalid(untranslatedReport: entrypoint);
      final withReport = {...original, report: utf8.encode('{}')};
      final changedReport = {...regenerated, report: bytes};
      invalid(
        baseline: withReport,
        generated: changedReport,
        untranslatedReport: report,
      );
      invalid(baseline: withReport, generated: changedReport, selected: report);
    },
  );

  test('bounds the mixed successor even when each input fits separately', () {
    final large = utf8.encode('x' * (maxProjectDocumentBytes ~/ 2));
    expect(
      () => selectLocalizationRefresh(
        baseline: {...original, english: large},
        generated: {...regenerated, arabic: large},
        entrypoint: entrypoint,
        selected: arabic,
      ),
      redactedFormatError,
    );
  });

  group('refresh a published locale', () {
    setUp(() => prior = publish(original));

    void expectInspection(
      String id,
      String status, {
      String receipt = 'complete',
      String output = 'refreshed',
      String backup = 'original',
      String changed = arabic,
      String sibling = 'original',
      List<String> protectedPaths = const [],
    }) {
      final before = snapshot();
      final report = inspectLocalizationRefresh(
        project,
        id,
        entrypoint,
        original.keys,
        protectedPaths,
      );
      expect(snapshot(), before);
      expect(jsonEncode(report), isNot(contains('Private')));
      expect(report['automatic_recovery'], isFalse);
      expect(report['transaction_id'], id);
      expect(report['changed_path'], changed);
      expect(report['status'], status);
      expect(report['receipt_status'], receipt);
      expect(report['output_status'], output);
      expect(report['backup_status'], backup);
      expect(report['siblings_match'], sibling == 'original');
      expect(report['siblings'], {
        entrypoint: 'original',
        (changed == arabic ? english : arabic): sibling,
      });
    }

    test(
      'retains exact backups and reusable receipts over two refreshes',
      () async {
        final first = await refresh();
        expect(first.transactionId, isNot(prior));
        expect(first.backup, startsWith('.devkit/l10n-edits/edit-'));
        final backup = File(project.resolve(first.backup));
        expect(backup.readAsBytesSync(), original[arabic]);
        expect(
          CreateJournal(project).inspect(first.transactionId)['status'],
          'complete',
        );
        final captured = captureLocalizationPublication(
          project,
          first.transactionId,
          original.keys,
          [],
        );
        expect(captured, staged);
        expectInspection(first.transactionId, 'passed');
        reject(prior, destinations: original.keys);

        final next = {
          ...staged,
          english: utf8.encode('// Private updated English\n'),
        };
        final second = await refresh(
          transactionId: first.transactionId,
          files: next,
          baseline: hashes(captured),
        );
        expect(second.transactionId, isNot(first.transactionId));
        expect(second.backup, isNot(first.backup));
        expect(
          File(project.resolve(second.backup)).readAsBytesSync(),
          staged[english],
        );
        expect(backup.readAsBytesSync(), original[arabic]);
        expect(
          captureLocalizationPublication(
            project,
            second.transactionId,
            original.keys,
            [],
          ),
          next,
        );
        reject(first.transactionId, destinations: original.keys);
        expectInspection(second.transactionId, 'passed', changed: english);
        expectInspection(
          first.transactionId,
          'review_required',
          sibling: 'changed',
        );
      },
    );

    test(
      'refreshes a multi-locale preview using two successive receipts',
      () async {
        Map<String, List<int>> capture(String id) =>
            captureLocalizationPublication(project, id, original.keys, []);
        Map<String, List<int>> select(
          Map<String, List<int>> baseline,
          String path,
        ) => selectLocalizationRefresh(
          baseline: baseline,
          generated: regenerated,
          entrypoint: entrypoint,
          selected: path,
        );

        final baseline = capture(prior);
        final first = await refresh(
          files: select(baseline, english),
          baseline: hashes(baseline),
        );
        expectInspection(first.transactionId, 'passed', changed: english);
        final backup = File(project.resolve(first.backup));
        expect(backup.readAsBytesSync(), original[english]);
        final successor = capture(first.transactionId);
        expect(successor, {...original, english: regenerated[english]!});
        final preview = hashes(regenerated);
        expect(
          [
            for (final entry in hashes(successor).entries)
              if (entry.value != preview[entry.key]) entry.key,
          ],
          [arabic],
        );
        await refuse(() => refresh(files: select(baseline, arabic)));

        final second = await refresh(
          transactionId: first.transactionId,
          files: select(successor, arabic),
          baseline: hashes(successor),
        );
        expectInspection(second.transactionId, 'passed');
        expect(
          File(project.resolve(second.backup)).readAsBytesSync(),
          original[arabic],
        );
        expect(backup.readAsBytesSync(), original[english]);
        expect(capture(second.transactionId), regenerated);
        reject(first.transactionId, destinations: original.keys);
      },
    );

    test(
      'rejects drift in a deferred locale before writing the selection',
      () async {
        final files = selectLocalizationRefresh(
          baseline: original,
          generated: regenerated,
          entrypoint: entrypoint,
          selected: arabic,
        );
        File(project.resolve(english)).writeAsBytesSync(regenerated[english]!);
        await refuse(() => refresh(files: files));
      },
    );

    test(
      'inspection requires a refresh receipt and the configured output set',
      () async {
        final result = await refresh();
        rejectInspection(prior);
        rejectInspection(result.transactionId, destinations: paths);
        rejectInspection(
          result.transactionId,
          destinations: [...original.keys, 'lib/extra.dart'],
        );
      },
    );

    test('reports protected outputs and backups independently', () async {
      final result = await refresh();
      expectInspection(
        result.transactionId,
        'review_required',
        protectedPaths: [arabic],
        output: 'protected',
      );
      expectInspection(
        result.transactionId,
        'review_required',
        protectedPaths: ['.devkit/l10n-edits'],
        backup: 'protected',
      );
      expectInspection(
        result.transactionId,
        'review_required',
        protectedPaths: [english],
        sibling: 'protected',
      );
    });

    test(
      'distinguishes a restored locale, a local edit and an absent output',
      () async {
        final result = await refresh();
        final locale = File(project.resolve(arabic));
        locale.writeAsBytesSync(original[arabic]!);
        expectInspection(
          result.transactionId,
          'review_required',
          output: 'original',
        );
        locale.writeAsStringSync('// Private local edits');
        expectInspection(
          result.transactionId,
          'review_required',
          output: 'changed',
        );
        locale.deleteSync();
        expectInspection(
          result.transactionId,
          'review_required',
          output: 'missing',
        );
        Directory(locale.path).createSync();
        expectInspection(
          result.transactionId,
          'review_required',
          output: 'unsafe',
        );
      },
    );

    test(
      'reports changed or unavailable backup bytes without restoring them',
      () async {
        final result = await refresh();
        final backup = File(project.resolve(result.backup));
        backup.writeAsStringSync('// Private edited backup');
        expectInspection(
          result.transactionId,
          'review_required',
          backup: 'changed',
        );
        backup.deleteSync();
        expectInspection(
          result.transactionId,
          'review_required',
          backup: 'missing',
        );
        Directory(backup.path).createSync();
        expectInspection(
          result.transactionId,
          'review_required',
          backup: 'unsafe',
        );
      },
    );

    test(
      'requires exactly one changed locale and an unchanged entrypoint',
      () async {
        final changed = utf8.encode('// Private changed\n');
        for (final files in [
          original,
          {...original, entrypoint: changed},
          {...staged, english: changed},
        ]) {
          await refuse(() => refresh(files: files));
        }
      },
    );

    test(
      'refuses stale approved hashes and edits to a sibling output',
      () async {
        final stale = hashes(original)..[arabic] = '0' * 64;
        await refuse(() => refresh(baseline: stale));
        File(project.resolve(english))
            .writeAsStringSync('// Private local edit');
        await refuse(() => refresh());
      },
    );

    test(
      'rechecks inputs and current output and storage protections',
      () async {
        await refuse(
          () => refresh(
            recheck: () => throw const FormatException('Catalog changed.'),
          ),
        );
        for (final path in [
          arabic,
          '.devkit/l10n-publications',
          '.devkit/l10n-edits',
          CreateJournal.storagePath,
        ]) {
          await refuse(() => refresh(recheck: () => [path]));
        }
      },
    );

    test(
      'rejects a changed successor manifest even with matching outputs',
      () async {
        final first = await refresh();
        final record = CreateJournal(project).inspect(first.transactionId);
        final row = (record['paths'] as List).single as Map;
        final manifest = File(project.resolve(row['path'] as String));
        final text = manifest.readAsStringSync();
        expect(text, isNot(contains('Private')));
        final metadata = jsonDecode(text) as Map;
        expect(metadata['files'], hashes(staged));
        expect(metadata['baseline_files'], hashes(original));
        expect(metadata['from_transaction'], prior);
        expect(metadata['changed_path'], arabic);
        expect(metadata['backup'], first.backup);
        metadata['backup'] = 'different';
        manifest.writeAsStringSync(jsonEncode(metadata));
        reject(first.transactionId, destinations: original.keys);
        rejectInspection(first.transactionId);
      },
    );

    test(
      'keeps an interrupted staged receipt incomplete before replacement',
      () async {
        final storage = Directory(project.resolve('.devkit/l10n-publications'));
        final journal = CreateJournal(project);
        await expectLater(
          refresh(
            recheck: () {
              if (storage.existsSync() && storage.listSync().isNotEmpty) {
                throw const FormatException('Inputs changed after staging.');
              }
              return [];
            },
          ),
          throwsA(
            isA<LocalizationRefreshFailure>().having(
              (error) => error.backup,
              'retained backup',
              isNull,
            ),
          ),
        );
        final interrupted = journal.list().singleWhere(
          (row) => row['id'] != prior,
        );
        expect(interrupted['status'], 'incomplete');
        expect(interrupted['recorded_paths'], 1);
        reject(interrupted['id'] as String, destinations: original.keys);
        expectInspection(
          interrupted['id'] as String,
          'review_required',
          receipt: 'incomplete',
          output: 'original',
          backup: 'missing',
        );
        expect(
          captureLocalizationPublication(project, prior, original.keys, []),
          original,
        );
      },
    );

    test(
      'withholds completion if the manifest changes during final checks',
      () async {
        final storage = Directory(project.resolve('.devkit/l10n-publications'));
        final locale = File(project.resolve(arabic));
        await expectLater(
          refresh(
            recheck: () {
              if (locale.readAsStringSync() == utf8.decode(staged[arabic]!)) {
                storage.listSync().whereType<File>().single.writeAsStringSync(
                  '{}',
                );
              }
              return [];
            },
          ),
          throwsA(isA<LocalizationRefreshFailure>()),
        );
        final interrupted = CreateJournal(project)
            .list()
            .singleWhere((row) => row['id'] != prior);
        expect(interrupted['status'], 'incomplete');
        reject(interrupted['id'] as String, destinations: original.keys);
        rejectInspection(interrupted['id'] as String);
      },
    );

    test('retains the backup when final input verification fails', () async {
      late LocalizationRefreshFailure failure;
      try {
        await refresh(
          verifyInputs: () async =>
              throw const FormatException('Inputs changed after replacement.'),
        );
        fail('Expected the post-replacement check to reject the refresh.');
      } on LocalizationRefreshFailure catch (error) {
        failure = error;
      }
      expect(
        CreateJournal(project).inspect(failure.transactionId)['status'],
        'incomplete',
      );
      expect(
        File(project.resolve(failure.backup!)).readAsBytesSync(),
        original[arabic],
      );
      for (final entry in staged.entries) {
        expect(File(project.resolve(entry.key)).readAsBytesSync(), entry.value);
      }
      reject(failure.transactionId, destinations: original.keys);
      expectInspection(
        failure.transactionId,
        'review_required',
        receipt: 'incomplete',
      );
    });
  }, skip: !(Platform.isLinux || Platform.isMacOS || Platform.isWindows));

  group('untranslated report sibling', () {
    const report = 'reports/untranslated.json';
    final reportBytes = utf8.encode('{\n  "ar": ["title"]\n}');
    final originalWithReport = {...original, report: reportBytes};
    final stagedWithReport = {...staged, report: reportBytes};

    setUp(() => prior = publish(originalWithReport));

    test(
      'retains the report and detects external edits without restoring it',
      () async {
        final result = await refresh(
          files: stagedWithReport,
          baseline: hashes(originalWithReport),
          untranslatedReport: report,
        );
        final file = File(project.resolve(report));
        expect(file.readAsBytesSync(), reportBytes);
        expect(
          File(project.resolve(result.backup)).readAsBytesSync(),
          original[arabic],
        );
        expect(
          captureLocalizationPublication(
            project,
            result.transactionId,
            stagedWithReport.keys,
            [],
          ),
          stagedWithReport,
        );

        void expectReport(String status, String sibling) {
          final before = snapshot();
          final inspection = inspectLocalizationRefresh(
            project,
            result.transactionId,
            entrypoint,
            stagedWithReport.keys,
            [],
            untranslatedReport: report,
          );
          expect(inspection['status'], status);
          expect(inspection['changed_path'], arabic);
          expect(inspection['siblings_match'], sibling == 'original');
          expect(inspection['siblings'], {
            entrypoint: 'original',
            english: 'original',
            report: sibling,
          });
          expect(jsonEncode(inspection), isNot(contains('Private')));
          expect(snapshot(), before);
        }

        expectReport('passed', 'original');
        rejectInspection(
          result.transactionId,
          destinations: original.keys,
          untranslatedReport: report,
        );
        rejectInspection(
          result.transactionId,
          destinations: stagedWithReport.keys,
          untranslatedReport: arabic,
        );
        rejectInspection(
          result.transactionId,
          destinations: stagedWithReport.keys,
          untranslatedReport: 'reports/other.json',
        );
        const external = '{"ar":["Private edited report"]}';
        file.writeAsStringSync(external);
        expectReport('review_required', 'changed');
        reject(result.transactionId, destinations: stagedWithReport.keys);
        expect(file.readAsStringSync(), external);
      },
    );

    test(
      'refuses a changed or misidentified report without a new receipt',
      () async {
        final changedReport = utf8.encode('{"ar":["title","other"]}');
        for (final (files, declaredReport) in [
          ({...originalWithReport, report: changedReport}, report),
          ({...stagedWithReport, report: changedReport}, report),
          (stagedWithReport, 'reports/other.json'),
        ]) {
          await refuse(
            () => refresh(
              files: files,
              baseline: hashes(originalWithReport),
              untranslatedReport: declaredReport,
            ),
          );
        }
      },
    );
  }, skip: !(Platform.isLinux || Platform.isMacOS || Platform.isWindows));
}
