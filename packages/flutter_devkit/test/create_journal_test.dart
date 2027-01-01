import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/changes.dart';
import 'package:flutter_devkit/src/create_journal.dart';
import 'package:flutter_devkit/src/project.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;
  late Project project;
  late CreateJournal journal;

  String location(String relative) =>
      p.joinAll([root.path, ...relative.split('/')]);

  File write(String path, String contents) {
    final file = File(location(path));
    file.parent.createSync(recursive: true);
    return file..writeAsStringSync(contents);
  }

  String operationPath(CreateOperation operation) =>
      '${CreateJournal.storagePath}/${operation.id}';

  setUp(() {
    root = Directory.systemTemp.createTempSync(
      'devkit create journal fixture ',
    );
    project = Project.find(path: root.path);
    journal = CreateJournal(project);
  });

  tearDown(() => root.deleteSync(recursive: true));

  test('empty inspection and invalid plans leave the project untouched', () {
    final hash = _sha('contents');
    expect(journal.list(), isEmpty);
    expect(() => journal.inspect('../outside'), throwsFormatException);
    for (final paths in <Map<String, String>>[
      {},
      {'file.dart': 'invalid'},
      {'../outside': hash},
      {'/absolute': hash},
      {r'C:\absolute': hash},
      {'.git/config': hash},
      {'.devkit': hash},
      {'.devkit/transactions/anything': hash},
      {'.DEVKIT/TRANSACTIONS': hash},
      {'folder': hash, 'folder/child': hash},
      {'folder/file': hash, 'Folder/other': hash},
      {'file': hash, 'File': hash},
    ]) {
      expect(
        () => journal.begin(paths),
        throwsFormatException,
        reason: '$paths',
      );
    }
    expect(root.listSync(), isEmpty);
    final existing = write('existing', 'user content');
    expect(() => journal.begin({'existing': hash}), throwsFormatException);
    expect(existing.readAsStringSync(), 'user content');
    expect(journal.list(), isEmpty);
  });

  test('reopens interrupted plans with observed and unobserved evidence', () {
    const content = 'body that should never appear in the journal';
    final hash = _sha(content);
    final operation = journal.begin({
      'lib/written': hash,
      'lib/not-written': hash,
      'lib/before-receipt': hash,
    });
    final plan = File(location('${operationPath(operation)}/plan.json'));
    expect(plan.readAsStringSync(), contains(hash));
    expect(plan.readAsStringSync(), isNot(contains(content)));
    expect(Directory(location('lib')).existsSync(), isFalse);
    expect(() => operation.markCreated('unknown'), throwsStateError);
    expect(operation.complete, throwsStateError);

    write('lib/written', content);
    operation.markCreated('lib/written');
    expect(() => operation.markCreated('lib/written'), throwsStateError);
    write('lib/before-receipt', content);
    // Simulate a process stopping before it could publish a receipt.
    write('${operationPath(operation)}/.stage-interrupted/event.json', '{');
    write('${CreateJournal.storagePath}/.stage-interrupted/plan.json', '{');

    final reopened = CreateJournal(Project.find(path: root.path));
    expect(reopened.list(), [
      {
        'id': operation.id,
        'status': 'incomplete',
        'planned_paths': 3,
        'recorded_paths': 1,
      },
    ]);
    final details = reopened.inspect(operation.id);
    expect(details['paths'], [
      {
        'path': 'lib/before-receipt',
        'expected_sha256': hash,
        'recorded_created': false,
        'status': 'matches',
        'actual_sha256': hash,
      },
      {
        'path': 'lib/not-written',
        'expected_sha256': hash,
        'recorded_created': false,
        'status': 'missing',
      },
      {
        'path': 'lib/written',
        'expected_sha256': hash,
        'recorded_created': true,
        'status': 'matches',
        'actual_sha256': hash,
      },
    ]);
    final recovery = reopened.planRecovery(operation.id);
    final dispositions = (recovery['paths'] as List)
        .map((item) => item['disposition'])
        .toList();
    expect(dispositions, [
      'preserve_unconfirmed',
      'no_output',
      'review_candidate',
    ]);
    expect(recovery['review_candidates'], 1);
    expect(recovery['ownership_confirmation_required'], isTrue);
    expect(File(location('lib/written')).readAsStringSync(), content);
  });

  test('preserves byte creation receipts when publication stops before the entrypoint', () {
    const entrypoint = 'lib/strings/app_localizations.dart';
    const arabic = 'lib/strings/app_localizations_ar.dart';
    const english = 'lib/strings/app_localizations_en.dart';
    const sources = {
      entrypoint: 'entry point',
      arabic: 'Arabic localization',
      english: 'English localization',
    };
    final operation = journal.begin(
      sources.map((path, text) => MapEntry(path, _sha(text))),
    );
    expect(
      () => CreateFiles(project).applyBytes(
        sources.map((path, text) => MapEntry(path, utf8.encode(text))),
        publishLast: entrypoint,
        onCreated: (path) {
          operation.markCreated(path);
          throw FileSystemException('Fixture stopped after its first receipt.');
        },
      ),
      throwsA(
        isA<WriteFailure>().having((error) => error.created, 'created paths', [
          arabic,
        ]),
      ),
    );
    final reopened = CreateJournal(project);
    final report = reopened.inspect(operation.id);
    expect(report['status'], 'incomplete');
    expect(report['recorded_paths'], 1);
    expect(File(location(arabic)).readAsStringSync(), sources[arabic]);
    expect(File(location(english)).existsSync(), isFalse);
    expect(File(location(entrypoint)).existsSync(), isFalse);
    final recovery = reopened.planRecovery(operation.id);
    expect(recovery['review_candidates'], 1);
    expect(recovery['ownership_confirmation_required'], isTrue);
    expect(File(location(arabic)).readAsStringSync(), sources[arabic]);
  });

  test('preserves protected, changed and competing recovery evidence', () {
    const content = 'original';
    final hash = _sha(content);
    final operation = journal.begin({
      'lib/a': hash,
      'lib/b': hash,
      'lib/c': hash,
    });
    final competitor = journal.begin({'LIB/A': hash});
    for (final path in ['lib/a', 'lib/b', 'lib/c']) {
      write(path, content);
      operation.markCreated(path);
    }
    competitor.markCreated('LIB/A');
    write('lib/c', 'developer edits');
    final result = journal.planRecovery(
      operation.id,
      protectedPaths: ['lib/b'],
    );
    final paths = (result['paths'] as List).cast<Map>();
    expect(paths.map((entry) => entry['disposition']), [
      'preserve_competing_receipts',
      'preserve_protected',
      'preserve_changed',
    ]);
    expect(paths.first['competing_receipts'], [competitor.id]);
    expect(paths[1], isNot(contains('actual_sha256')));
    expect(result['review_candidates'], 0);
    expect(result['ownership_confirmation_required'], isFalse);
    expect(File(location('lib/c')).readAsStringSync(), 'developer edits');
    write('${operationPath(competitor)}/plan.json', '{');
    expect(() => journal.planRecovery(operation.id), throwsFormatException);
  });

  test(
    'report preserves oversized outputs and continues with smaller files',
    () {
      final operation = journal.begin({
        'a.bin': _sha('original'),
        'b.txt': _sha('second'),
      });
      final large = File(location('a.bin'));
      final handle = large.openSync(mode: FileMode.write);
      try {
        handle.truncateSync(64 * 1024 * 1024 + 1);
      } finally {
        handle.closeSync();
      }
      write('b.txt', 'second');
      operation.markCreated('a.bin');
      operation.markCreated('b.txt');

      final report = journal.recoveryReport();
      final transaction = (report['operations'] as List).single as Map;
      final paths = (transaction['paths'] as List).cast<Map>();
      expect(paths.first['disposition'], 'preserve_unsafe');
      expect(paths.first['reason'], 'output_byte_limit');
      expect(paths.first, isNot(contains('actual_sha256')));
      expect(paths.last['disposition'], 'review_candidate');
      expect(transaction['review_candidates'], 1);
      expect(large.lengthSync(), 64 * 1024 * 1024 + 1);
    },
  );

  test(
    'report refuses an oversized journal without hiding individual plans',
    () {
      final hash = _sha('template');
      final operation = journal.begin({
        for (var i = 0; i < 4097; i++) 'a$i.dart': hash,
      });
      expect(journal.recoveryReport, throwsFormatException);
      expect(journal.list().single['id'], operation.id);
      expect(journal.list().single['planned_paths'], 4097);
    },
  );

  test('reports later edits and removals after an operation completed', () {
    final longText = 'original🛠' * 17000;
    final originalHash = _sha(longText);
    final operation = journal.begin({
      'a.dart': originalHash,
      'b.dart': originalHash,
    });
    final edited = write('a.dart', longText);
    operation.markCreated('a.dart');
    final removed = write('b.dart', longText);
    operation.markCreated('b.dart');
    expect(journal.inspect(operation.id)['status'], 'incomplete');
    operation.complete();
    expect(operation.complete, throwsStateError);
    expect(() => operation.markCreated('a.dart'), throwsStateError);

    final reopened = CreateJournal(project);
    expect(reopened.list().single['status'], 'complete');
    expect(
      reopened.inspect(operation.id)['paths'],
      everyElement(containsPair('actual_sha256', originalHash)),
    );
    const userEdit = 'replaced by the user';
    edited.writeAsStringSync(userEdit);
    removed.deleteSync();
    final details = reopened.inspect(operation.id);
    expect(details['status'], 'complete');
    expect(details['paths'], [
      {
        'path': 'a.dart',
        'expected_sha256': originalHash,
        'recorded_created': true,
        'status': 'changed',
        'actual_sha256': _sha(userEdit),
      },
      {
        'path': 'b.dart',
        'expected_sha256': originalHash,
        'recorded_created': true,
        'status': 'missing',
      },
    ]);
    expect(edited.readAsStringSync(), userEdit);
    expect(removed.existsSync(), isFalse);
  });

  test(
    'keeps receipts independent for competing plans with identical outputs',
    () {
      const content = 'the same output';
      final expected = {'output': _sha(content)};
      final winner = journal.begin(expected);
      final other = CreateJournal(project).begin(expected);
      expect(winner.id, isNot(other.id));
      write('output', content);
      winner.markCreated('output');
      winner.complete();
      expect(
        journal.list().map((entry) => entry['status']),
        unorderedEquals(['complete', 'incomplete']),
      );
      expect(journal.inspect(other.id)['paths'], [
        {
          'path': 'output',
          'expected_sha256': _sha(content),
          'recorded_created': false,
          'status': 'matches',
          'actual_sha256': _sha(content),
        },
      ]);
    },
  );

  test('recovery reads empty and multi-chunk outputs through EOF', () {
    final files = {'lib/empty': '', 'lib/large': 'x' * (128 * 1024 + 1)};
    final operation = journal.begin(
      files.map((path, text) => MapEntry(path, _sha(text))),
    );
    for (final entry in files.entries) {
      write(entry.key, entry.value);
      operation.markCreated(entry.key);
    }

    final report = journal.planRecovery(operation.id);
    expect(report['review_candidates'], 2);
    expect(report['ownership_confirmation_required'], isTrue);
    for (final result in (report['paths'] as List).cast<Map>()) {
      final path = result['path'] as String;
      expect(result['actual_sha256'], _sha(files[path]!));
      expect(result['disposition'], 'review_candidate');
      expect(File(location(path)).readAsStringSync(), files[path]);
    }
  });

  test('rejects mismatched, forged and oversized records', () {
    final hash = _sha('expected');
    final operation = journal.begin({'output': hash});
    final dir = operationPath(operation);
    final plan = File(location('$dir/plan.json'));
    final originalPlan = plan.readAsStringSync();
    final fields = jsonDecode(originalPlan) as Map<String, dynamic>;

    for (final replacement in [
      '${jsonEncode({...fields, 'schema_version': 2})}\n',
      '${jsonEncode({...fields, 'id': 'create-${'0' * 32}'})}\n',
      '${jsonEncode({
        ...fields,
        'paths': {'../outside': hash},
      })}\n',
      '${jsonEncode({
        ...fields,
        'paths': {CreateJournal.storagePath: hash},
      })}\n',
      '${jsonEncode({
        ...fields,
        'paths': {'output': false},
      })}\n',
      '{"schema_version":2,${originalPlan.substring(1)}',
    ]) {
      plan.writeAsStringSync(replacement);
      expect(journal.list, throwsFormatException);
      expect(() => journal.inspect(operation.id), throwsFormatException);
    }
    plan.writeAsStringSync(' ' * (1024 * 1024 + 1));
    expect(
      journal.list,
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains('size limit'),
        ),
      ),
    );
    plan.writeAsStringSync(originalPlan);

    final forged = write(
      '$dir/created-000000/event.json',
      '${jsonEncode({'schema_version': 1, 'id': operation.id, 'path': '../outside', 'sha256': hash})}\n',
    );
    expect(() => journal.inspect(operation.id), throwsFormatException);
    final previous = forged.readAsStringSync();
    expect(() => operation.markCreated('output'), throwsFormatException);
    expect(forged.readAsStringSync(), previous);
    forged.parent.deleteSync(recursive: true);

    write(
      '$dir/complete/event.json',
      '${jsonEncode({'schema_version': 1, 'id': operation.id})}\n',
    );
    expect(() => journal.inspect(operation.id), throwsFormatException);
  });

  test(
    'rejects journal links and reports unsafe output replacements',
    () {
      final outside = Directory.systemTemp.createTempSync(
        'devkit journal outside ',
      );
      addTearDown(() => outside.deleteSync(recursive: true));
      Directory(location('.devkit')).createSync();
      final journalLink = Link(location(CreateJournal.storagePath))
        ..createSync(outside.path);
      final hash = _sha('expected');
      expect(journal.list, throwsFormatException);
      expect(() => journal.begin({'output': hash}), throwsFormatException);
      expect(outside.listSync(), isEmpty);
      journalLink.deleteSync();

      final operation = journal.begin({'generated/output': hash});
      final output = write('generated/output', 'expected');
      operation.markCreated('generated/output');
      operation.complete();
      output.deleteSync();
      final outsideFile = File(p.join(outside.path, 'outside'))
        ..writeAsStringSync('expected');
      final link = Link(output.path)..createSync(outsideFile.path);
      expect(journal.inspect(operation.id)['paths'], [
        {
          'path': 'generated/output',
          'expected_sha256': hash,
          'recorded_created': true,
          'status': 'unsafe',
        },
      ]);
      expect(link.existsSync(), isTrue);
      expect(outsideFile.readAsStringSync(), 'expected');

      final plan = File(location('${operationPath(operation)}/plan.json'));
      final moved = plan.renameSync(p.join(outside.path, 'plan.json'));
      Link(plan.path).createSync(moved.path);
      expect(journal.list, throwsFormatException);
      expect(() => journal.inspect(operation.id), throwsFormatException);
    },
    skip: Platform.isWindows
        ? 'Creating symbolic links requires privileges.'
        : false,
  );
}

String _sha(String value) => sha256.convert(utf8.encode(value)).toString();
