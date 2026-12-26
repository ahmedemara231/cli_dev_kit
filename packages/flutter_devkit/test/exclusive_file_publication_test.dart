import 'dart:io';

import 'package:flutter_devkit/src/exclusive_file_publication.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;
  late File stage;
  late File destination;
  final pathFreeFailure = throwsA(
    isA<FileSystemException>().having(
      (error) => error.path ?? '',
      'path',
      isEmpty,
    ),
  );

  setUp(() {
    root = Directory.systemTemp.createTempSync('devkit publication ');
    stage = File(p.join(root.path, 'staged bytes'));
    destination = File(p.join(root.path, 'published é.yaml'));
  });

  tearDown(() => root.deleteSync(recursive: true));

  test(
    'publishes exact binary bytes and leaves stage cleanup to the caller',
    () {
      final bytes = [0x00, 0x0a, 0xff, 0x13];
      stage.writeAsBytesSync(bytes, flush: true);

      publishExclusiveFile(stage.path, destination.path);

      expect(destination.readAsBytesSync(), bytes);
      expect(stage.readAsBytesSync(), bytes);
      expect(
        root.listSync().map((entry) => entry.path),
        unorderedEquals([stage.path, destination.path]),
      );
      stage.deleteSync();
      expect(destination.readAsBytesSync(), bytes);
    },
    skip: !isExclusiveFilePublicationSupported,
  );

  test('refuses to replace an existing file or directory', () {
    stage.writeAsStringSync('staged');
    destination.writeAsStringSync('existing');
    expect(
      () => publishExclusiveFile(stage.path, destination.path),
      pathFreeFailure,
    );
    expect(destination.readAsStringSync(), 'existing');
    expect(stage.readAsStringSync(), 'staged');

    destination.deleteSync();
    final directory = Directory(destination.path)..createSync();
    final child = File(p.join(directory.path, 'keep.txt'))
      ..writeAsStringSync('keep');
    expect(
      () => publishExclusiveFile(stage.path, directory.path),
      pathFreeFailure,
    );
    expect(child.readAsStringSync(), 'keep');
    expect(stage.readAsStringSync(), 'staged');
  }, skip: !isExclusiveFilePublicationSupported);

  test('refuses to replace a dangling symbolic link', () {
    stage.writeAsStringSync('staged');
    final absent = p.join(root.path, 'absent');
    final link = Link(destination.path)..createSync(absent);

    expect(() => publishExclusiveFile(stage.path, link.path), pathFreeFailure);
    expect(link.targetSync(), absent);
    expect(File(absent).existsSync(), isFalse);
    expect(stage.readAsStringSync(), 'staged');
  }, skip: !isExclusiveFilePublicationSupported || Platform.isWindows);

  test('refuses missing stages and paths truncated by native NUL handling', () {
    expect(
      () => publishExclusiveFile(stage.path, destination.path),
      pathFreeFailure,
    );
    expect(root.listSync(), isEmpty);

    stage.writeAsStringSync('staged');
    expect(
      () =>
          publishExclusiveFile(stage.path, '${destination.path}\u0000ignored'),
      pathFreeFailure,
    );
    expect(root.listSync().map((entry) => entry.path), [stage.path]);
    expect(stage.readAsStringSync(), 'staged');
  }, skip: !isExclusiveFilePublicationSupported);
}
