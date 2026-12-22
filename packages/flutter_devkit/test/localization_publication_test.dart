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

  String publish(Map<String, List<int>> files, {bool complete = true}) {
    final operation = CreateJournal(project).begin({
      for (final file in files.entries)
        file.key: sha256.convert(file.value).toString(),
    });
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
      throwsA(
        isA<FormatException>().having(
          (error) => error.toString(),
          'diagnostic',
          isNot(contains('Private')),
        ),
      ),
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
}
