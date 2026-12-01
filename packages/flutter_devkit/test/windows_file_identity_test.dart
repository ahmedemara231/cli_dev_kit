import 'dart:io';

import 'package:flutter_devkit/src/windows_file_identity.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  group('native Windows file identity', () {
    late Directory root;
    late File file;

    void mklink(List<String> args) {
      final result = Process.runSync(
        Platform.environment['ComSpec'] ?? 'cmd.exe',
        ['/d', '/c', 'mklink', ...args],
        workingDirectory: root.path,
      );
      expect(result.exitCode, 0, reason: '${result.stdout}${result.stderr}');
    }

    setUp(() {
      root = Directory.systemTemp.createTempSync('devkit identity café-');
      file = File(p.join(root.path, 'active.yaml'))
        ..writeAsStringSync('active');
    });

    tearDown(() => root.deleteSync(recursive: true));

    test('identifies a file across rename independently of its path', () {
      final identity = readWindowsFileIdentity(file.path, isDirectory: false);
      final directory = readWindowsFileIdentity(root.path, isDirectory: true);
      expect(identity.volume, directory.volume);
      expect(identity, isNot(directory));

      final destination = file.renameSync(p.join(root.path, 'renamed.yaml'));
      final replacement = File(file.path)..writeAsStringSync('active');
      expect(
        readWindowsFileIdentity(destination.path, isDirectory: false),
        identity,
      );
      expect(
        readWindowsFileIdentity(replacement.path, isDirectory: false),
        isNot(identity),
      );
    });

    test('refuses missing paths and an unexpected directory or file', () {
      expect(
        () => readWindowsFileIdentity(file.path, isDirectory: true),
        throwsA(isA<FileSystemException>()),
      );
      expect(
        () => readWindowsFileIdentity(root.path, isDirectory: false),
        throwsA(isA<FileSystemException>()),
      );
      expect(
        () => readWindowsFileIdentity(
          p.join(root.path, 'missing'),
          isDirectory: false,
        ),
        throwsA(isA<FileSystemException>()),
      );
    });

    test('refuses a hard link and its original', () {
      final alias = p.join(root.path, 'alias.yaml');
      mklink(['/H', 'alias.yaml', 'active.yaml']);
      for (final path in [file.path, alias]) {
        expect(
          () => readWindowsFileIdentity(path, isDirectory: false),
          throwsA(isA<FileSystemException>()),
        );
      }
    });

    test('refuses a junction without observing the target as the entry', () {
      Directory(p.join(root.path, 'target')).createSync();
      mklink(['/J', 'junction', 'target']);
      final junction = p.join(root.path, 'junction');
      expect(
        () => readWindowsFileIdentity(junction, isDirectory: true),
        throwsA(isA<FileSystemException>()),
      );
    });
  }, skip: !Platform.isWindows);
}
