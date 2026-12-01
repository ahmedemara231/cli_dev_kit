import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/config_edit_writer.dart';
import 'package:flutter_devkit/src/project.dart';
import 'package:flutter_devkit/src/windows_file_identity.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  group('native configuration writer', () {
    late Directory root;
    late Project project;
    late File active;
    final original = utf8.encode('schema_version: 1\r\nprofile: original\r\n');
    final replacement = utf8.encode(
      'schema_version: 1\nprofile: replacement\n',
    );

    setUp(() {
      root = Directory.systemTemp.createTempSync('devkit config café-');
      project = Project.find(path: root.path);
      active = File(project.resolve(configurationFile))
        ..writeAsBytesSync(original);
      if (!Platform.isWindows) {
        expect(Process.runSync('chmod', ['0640', active.path]).exitCode, 0);
      }
    });
    tearDown(() => root.deleteSync(recursive: true));

    Future<String> replace([List<String> Function()? recheck]) =>
        ConfigEditWriter(project).replace(
          originalBytes: original,
          candidateBytes: replacement,
          recheck: recheck ?? () => const [],
        );

    test(
      'publishes exact bytes and retains a private original with metadata',
      () async {
        final metadata = _permissions(active.path);
        var checks = 0;
        final relative = await replace(() {
          checks++;
          return const [];
        });
        final backup = File(project.resolve(relative));
        final storage = project.resolve(ConfigEditWriter.storagePath);
        expect(checks, 3);
        expect(active.readAsBytesSync(), replacement);
        expect(backup.readAsBytesSync(), original);
        expect(_permissions(active.path), metadata);
        expect(_permissions(backup.path), metadata);
        expect(Directory(storage).statSync().mode & 0xfff, 0x1c0);
        expect(backup.parent.statSync().mode & 0xfff, 0x1c0);
        expect(
          backup.parent.listSync().map((entry) => p.basename(entry.path)),
          ['backup.yaml'],
        );
        expect(File(p.join(storage, '.gitignore')).readAsStringSync(), '*\n');
      },
      skip: Platform.isWindows,
    );

    test(
      'protected storage stops the edit before any artifact is created',
      () async {
        await expectLater(
          replace(() => const ['.DEVKIT/config-edits/previous']),
          throwsA(
            isA<ConfigEditWriteFailure>().having(
              (error) => error.backupPath,
              'backupPath',
              isNull,
            ),
          ),
        );
        expect(active.readAsBytesSync(), original);
        expect(Directory(project.resolve('.devkit')).existsSync(), isFalse);
      },
    );

    test('a failed final recheck preserves the active file and cleans owned staging', () async {
      const stale = FormatException('Approval became stale.');
      var checks = 0;
      await expectLater(
        replace(() {
          if (++checks == 3) throw stale;
          return const [];
        }),
        throwsA(same(stale)),
      );
      expect(active.readAsBytesSync(), original);
      final storage = Directory(project.resolve(ConfigEditWriter.storagePath));
      expect(
        storage.listSync().map((entry) => p.basename(entry.path)),
        unorderedEquals(['.gitignore', 'edit.lock']),
      );
    });

    test(
      'provides the verified backup when publication reports uncertainty',
      () async {
        ConfigEditWriteFailure? failure;
        try {
          await IOOverrides.runWithIOOverrides(
            replace,
            _UncertainPublication(),
          );
        } on ConfigEditWriteFailure catch (error) {
          failure = error;
        }
        expect(failure?.backupPath, isNotNull);
        expect(active.readAsBytesSync(), replacement);
        final backup = File(project.resolve(failure!.backupPath!));
        expect(backup.readAsBytesSync(), original);
        expect(failure.reason, isNot(contains(root.path)));
      },
      skip: Platform.isWindows,
    );

    final unsafeMetadata = isA<ConfigEditWriteFailure>()
        .having(
          (error) => error.reason,
          'reason',
          contains('metadata is unsafe'),
        )
        .having((error) => error.backupPath, 'backupPath', isNull);

    test('macOS refuses an active ACL even when the file has an extended attribute', () async {
      final projectStorage = Directory(
        project.resolve(ConfigEditWriter.storagePath),
      );
      final addAttribute = Process.runSync('/usr/bin/xattr', [
        '-w',
        'com.example.flutter-devkit-fixture',
        'fixture',
        active.path,
      ]);
      expect(addAttribute.exitCode, 0, reason: addAttribute.stderr as String);
      final addAcl = Process.runSync('/bin/chmod', [
        '+a',
        'everyone allow read',
        active.path,
      ]);
      expect(addAcl.exitCode, 0, reason: addAcl.stderr as String);
      await expectLater(replace(), throwsA(unsafeMetadata));
      expect(active.readAsBytesSync(), original);
      if (projectStorage.existsSync()) {
        expect(
          projectStorage.listSync().map((entry) => p.basename(entry.path)),
          everyElement(isIn(['.gitignore', 'edit.lock'])),
        );
      }
    }, skip: !Platform.isMacOS);

    test(
      'macOS refuses an ACL on existing private storage before reserving files',
      () async {
        final projectStorage = Directory(
          project.resolve(ConfigEditWriter.storagePath),
        )..createSync(recursive: true);
        final setMode = Process.runSync('/bin/chmod', [
          '0700',
          projectStorage.path,
        ]);
        expect(setMode.exitCode, 0, reason: setMode.stderr as String);
        final storageAcl = Process.runSync('/bin/chmod', [
          '+a',
          'everyone allow list',
          projectStorage.path,
        ]);
        expect(storageAcl.exitCode, 0, reason: storageAcl.stderr as String);
        await expectLater(replace(), throwsA(unsafeMetadata));
        expect(active.readAsBytesSync(), original);
        expect(projectStorage.listSync(), isEmpty);
      },
      skip: !Platform.isMacOS,
    );

    test(
      'interruption before rename preserves the original and allows retry',
      () async {
        final script = File(p.join(root.path, 'interrupted_writer.dart'))
          ..writeAsStringSync(r'''
import 'dart:io';
import 'package:flutter_devkit/src/config_edit_writer.dart';
import 'package:flutter_devkit/src/project.dart';

Future<void> main(List<String> args) async {
  final project = Project.find(path: args.single);
  var checks = 0;
  await ConfigEditWriter(project).replace(
    originalBytes: File(project.resolve(configurationFile)).readAsBytesSync(),
    candidateBytes: 'schema_version: 1\nprofile: interrupted\n'.codeUnits,
    recheck: () {
      if (++checks == 3) {
        stdout.writeln('staged');
        stdin.readByteSync();
      }
      return const [];
    },
  );
}
''');
        final child = await Process.start(Platform.resolvedExecutable, [
          '--packages=${p.absolute('.dart_tool/package_config.json')}',
          script.path,
          root.path,
        ]);
        addTearDown(() => child.kill(ProcessSignal.sigkill));
        final stderr = child.stderr.transform(utf8.decoder).join();
        final ready = await child.stdout
            .transform(utf8.decoder)
            .transform(const LineSplitter())
            .first
            .timeout(const Duration(seconds: 15));
        expect(ready, 'staged');
        expect(child.kill(ProcessSignal.sigkill), isTrue);
        expect(
          await child.exitCode.timeout(const Duration(seconds: 15)),
          isNot(0),
        );
        expect(await stderr, isEmpty);
        await child.stdin.close();

        expect(active.readAsBytesSync(), original);
        final backup = File(project.resolve(await replace()));
        expect(active.readAsBytesSync(), replacement);
        expect(backup.readAsBytesSync(), original);
      },
    );

    test('an OS-locked project refuses a second cooperating edit', () async {
      final storage = Directory(project.resolve(ConfigEditWriter.storagePath));
      final lock = File(project.resolve(ConfigEditWriter.lockPath));
      if (Platform.isWindows) {
        storage.parent.createSync();
        final native = WindowsPrivateConfigStorage();
        native.createDirectory(storage.path);
        native.createFile(lock.path);
      } else {
        storage.createSync(recursive: true);
        expect(Process.runSync('chmod', ['0700', storage.path]).exitCode, 0);
        lock.createSync();
      }
      final script = File(p.join(root.path, 'hold_lock.dart'))
        ..writeAsStringSync('''
import 'dart:io';
Future<void> main(List<String> arguments) async {
  final handle = File(arguments.single).openSync(mode: FileMode.append);
  handle.lockSync(FileLock.exclusive);
  stdout.writeln('locked');
  await stdout.flush();
  await stdin.first;
  handle.closeSync();
}
''');
      final child = await Process.start(Platform.resolvedExecutable, [
        script.path,
        lock.path,
      ]);
      addTearDown(child.kill);
      final stderr = child.stderr.transform(utf8.decoder).join();
      final ready = await child.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .first
          .timeout(const Duration(seconds: 15));
      expect(ready, 'locked');

      await expectLater(
        replace(),
        throwsA(
          isA<ConfigEditWriteFailure>().having(
            (error) => error.reason,
            'reason',
            contains('holds the project lock'),
          ),
        ),
      );
      expect(active.readAsBytesSync(), original);
      expect(storage.listSync().map((entry) => entry.path), [lock.path]);
      child.stdin.writeln('release');
      await child.stdin.close();
      expect(
        await child.exitCode.timeout(const Duration(seconds: 15)),
        0,
        reason: await stderr,
      );
    });
  }, skip: !ConfigEditWriter.isSupported);
}

String _permissions(String path) {
  final result = Process.runSync(
    '/usr/bin/stat',
    Platform.isMacOS
        ? ['-f', '%Lp:%u:%g', path]
        : ['--format=%a:%u:%g', '--', path],
  );
  expect(result.exitCode, 0);
  return (result.stdout as String).trim();
}

final class _UncertainPublication extends IOOverrides {
  @override
  File createFile(String path) {
    final file = super.createFile(path);
    return p.basename(path) == 'replacement.yaml'
        ? _UncertainRename(file)
        : file;
  }
}

final class _UncertainRename implements File {
  _UncertainRename(this.file);

  final File file;

  @override
  void createSync({bool recursive = false, bool exclusive = false}) =>
      file.createSync(recursive: recursive, exclusive: exclusive);

  @override
  RandomAccessFile openSync({FileMode mode = FileMode.read}) =>
      file.openSync(mode: mode);

  @override
  void writeAsBytesSync(
    List<int> bytes, {
    FileMode mode = FileMode.write,
    bool flush = false,
  }) => file.writeAsBytesSync(bytes, mode: mode, flush: flush);

  @override
  void deleteSync({bool recursive = false}) =>
      file.deleteSync(recursive: recursive);

  @override
  File renameSync(String newPath) {
    file.renameSync(newPath);
    throw const FileSystemException('Simulated error after atomic rename.');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
