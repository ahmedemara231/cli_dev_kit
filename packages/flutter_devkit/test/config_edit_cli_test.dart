import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/config_edit_writer.dart';
import 'package:flutter_devkit/src/windows_file_identity.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;

  setUp(
    () => root = Directory.systemTemp.createTempSync('devkit-edit-config-'),
  );
  tearDown(() => root.deleteSync(recursive: true));

  File write(String relative, String contents) {
    final file = File(p.joinAll([root.path, ...relative.split('/')]));
    file.parent.createSync(recursive: true);
    return file..writeAsStringSync(contents);
  }

  Map<String, String?> snapshot() => {
    for (final entry in root.listSync(recursive: true, followLinks: false))
      p.relative(entry.path, from: root.path): entry is File
          ? base64Encode(entry.readAsBytesSync())
          : null,
  };

  Future<Map<String, dynamic>> run(List<String> arguments, int code) async {
    final output = StringBuffer();
    final errors = StringBuffer();
    final exit = await DevKitCli(stdout: output, stderr: errors).run([
      '--project',
      root.path,
      '--json',
      '--offline',
      '--no-ai',
      ...arguments,
    ]);
    expect(errors.toString(), isEmpty);
    expect(exit, code, reason: output.toString());
    final report = jsonDecode(output.toString()) as Map<String, dynamic>;
    expect(report['exit_code'], code);
    return report;
  }

  Future<Map<String, dynamic>> edit(
    String path, {
    int code = 0,
    bool preview = true,
  }) => run(['config', 'edit', '--from', path, if (preview) '--dry-run'], code);

  Future<Map<String, dynamic>> apply(String path, Map review, {int code = 0}) =>
      run([
        'config',
        'edit',
        '--from',
        path,
        '--expect-baseline',
        review['baseline_sha256'] as String,
        '--expect-candidate',
        review['candidate_sha256'] as String,
      ], code);

  const activePath = 'devkit.yaml';
  const candidatePath = 'draft options/updated configuration.yaml';
  const minimal = 'schema_version: 1\nprofile: minimal\n';

  test('reports exact byte digests and never applies a preview', () async {
    const baseline =
        'schema_version: 1\r\nprofile: minimal\r\n'
        '# synthetic_baseline_comment\r\n';
    const replacement = '$minimal# synthetic_candidate_comment\n';
    final active = write(activePath, baseline);
    final candidate = write(candidatePath, replacement);
    final before = snapshot();
    final baselineDigest = sha256.convert(utf8.encode(baseline)).toString();
    final candidateDigest = sha256.convert(utf8.encode(replacement)).toString();

    final proposed = await edit(candidatePath);
    expect(proposed['data'], {
      'status': 'proposed',
      'dry_run': true,
      'path': activePath,
      'baseline_sha256': baselineDigest,
      'candidate_sha256': candidateDigest,
    });
    expect(
      jsonEncode(proposed),
      isNot(
        anyOf(
          contains('synthetic_baseline_comment'),
          contains('synthetic_candidate_comment'),
        ),
      ),
    );
    expect(
      (await edit(candidatePath, preview: false, code: 7))['status'],
      'approval_required',
    );
    expect(snapshot(), before);

    candidate.writeAsBytesSync(active.readAsBytesSync());
    final identical = snapshot();
    final unchanged = await edit(candidatePath);
    expect(unchanged['data'], {
      'status': 'unchanged',
      'dry_run': true,
      'path': activePath,
      'baseline_sha256': baselineDigest,
      'candidate_sha256': baselineDigest,
    });
    expect(snapshot(), identical);
  });

  test('effective active protections refuse replacement regardless of case', () async {
    final active = write(activePath, minimal);
    write('profile.yaml', '''
schema_version: 1
id: protected-profile
version: 1.0.0
protected_paths: [DevKit.YAML]
''');
    await run(['profile', 'import', 'profile.yaml'], 0);
    const pinned =
        'schema_version: 1\nprofile: protected-profile\nprofile_version: 1.0.0\n';
    active.writeAsStringSync(pinned);
    final candidate = write(candidatePath, minimal);
    final protected = snapshot();
    final refused = await edit(candidatePath, code: 2);
    expect(refused['message'], contains('protected'));
    expect(snapshot(), protected);

    candidate.writeAsStringSync(pinned);
    final identical = snapshot();
    expect((await edit(candidatePath))['data']['status'], 'unchanged');
    expect(snapshot(), identical);

    active.writeAsStringSync(minimal);
    candidate.writeAsStringSync('${minimal}protected_paths: [devkit.yaml]\n');
    final addsProtection = snapshot();
    expect((await edit(candidatePath))['data']['status'], 'proposed');
    expect(snapshot(), addsProtection);
  });

  test(
    'applies exact reviewed bytes and retains native permissions and recovery',
    () async {
      const baseline = '$minimal# synthetic_original_comment\n';
      const replacement =
          'schema_version: 1\r\nprofile: minimal\r\n'
          '# synthetic_replacement_comment with café\r\n';
      final active = write(activePath, baseline);
      final candidate = write(candidatePath, replacement);
      final posixMode = Platform.isMacOS ? 0x100 : 0x180;
      WindowsConfigPermissions? windowsPermissions;
      if (Platform.isWindows) {
        final grant = Process.runSync('icacls.exe', [
          active.path,
          '/grant',
          '*S-1-1-0:(R)',
        ]);
        expect(grant.exitCode, 0, reason: '${grant.stdout}${grant.stderr}');
        windowsPermissions = readWindowsConfigPermissions(active.path);
        expect(windowsPermissions.acl, contains(';;;WD)'));
      } else {
        final chmod = await Process.run('chmod', [
          posixMode.toRadixString(8),
          active.path,
        ]);
        expect(chmod.exitCode, 0, reason: chmod.stderr as String);
        expect(active.statSync().mode & 0x1ff, posixMode);
      }
      final review = (await edit(candidatePath))['data'] as Map;

      final report = await apply(candidatePath, review);
      final applied = report['data'] as Map;
      final backup = applied['backup'] as String;
      expect(backup, isNotEmpty);
      expect(p.posix.isAbsolute(backup), isFalse);
      expect(p.windows.isAbsolute(backup), isFalse);
      expect(backup.split('/'), isNot(contains('..')));
      expect(applied, {
        ...review,
        'status': 'applied',
        'dry_run': false,
        'backup': backup,
      });
      expect(active.readAsBytesSync(), utf8.encode(replacement));
      expect(candidate.readAsBytesSync(), utf8.encode(replacement));
      final previous = File(p.joinAll([root.path, ...backup.split('/')]));
      expect(previous.readAsBytesSync(), utf8.encode(baseline));
      if (Platform.isWindows) {
        expect(readWindowsConfigPermissions(active.path), windowsPermissions);
        final identity = WindowsPrivateConfigStorage().verify(
          previous.path,
          isDirectory: false,
        );
        expect(
          identity.volume,
          readWindowsFileIdentity(active.path, isDirectory: false).volume,
        );
      } else {
        expect(active.statSync().mode & 0x1ff, posixMode);
        expect(previous.statSync().mode & 0x1ff, posixMode);
      }
      final output = jsonEncode(report);
      expect(output, isNot(contains('synthetic_original_comment')));
      expect(output, isNot(contains('synthetic_replacement_comment')));
    },
    skip: !ConfigEditWriter.isSupported,
  );

  test('identical reviewed bytes need no backup or platform writer', () async {
    write(activePath, minimal);
    write(candidatePath, minimal);
    final identical = snapshot();
    final review = (await edit(candidatePath))['data'] as Map;
    expect(review['status'], 'unchanged');
    final noOp = (await apply(candidatePath, review))['data'] as Map;
    expect(noOp, {...review, 'dry_run': false});
    expect(noOp, isNot(contains('backup')));
    expect(snapshot(), identical);
  });

  test('changed apply reports unsupported platforms without writing', () async {
    write(activePath, minimal);
    write(candidatePath, '$minimal# reviewed change\n');
    final before = snapshot();
    final review = (await edit(candidatePath))['data'] as Map;
    final refused = await apply(candidatePath, review, code: 5);
    expect(refused['status'], contains('unavailable'));
    expect(snapshot(), before);
  }, skip: ConfigEditWriter.isSupported);

  test(
    'requires review evidence before loading files or applying an edit',
    () async {
      write(activePath, minimal);
      final before = snapshot();
      final missingReview = await run([
        'config',
        'edit',
        '--from',
        candidatePath,
      ], 7);
      expect(missingReview['status'], 'approval_required');
      expect(missingReview['message'], contains('--dry-run'));
      expect(snapshot(), before);
    },
  );

  test(
    'refuses stale approval for either file without creating artifacts',
    () async {
      final active = write(activePath, minimal);
      const replacement = '$minimal# reviewed candidate\n';
      final candidate = write(candidatePath, replacement);
      final review = (await edit(candidatePath))['data'] as Map;
      final before = snapshot();
      expect(
        (await run([
          'config',
          'edit',
          '--from',
          candidatePath,
          '--expect-baseline',
          review['baseline_sha256'] as String,
        ], 2))['status'],
        'invalid_input',
      );
      expect(snapshot(), before);

      active.writeAsStringSync('$minimal# edited active configuration\n');
      final activeChanged = snapshot();
      expect(
        (await apply(candidatePath, review, code: 2))['status'],
        'invalid_input',
      );
      expect(snapshot(), activeChanged);

      active.writeAsStringSync(minimal);
      candidate.writeAsStringSync('$replacement# edited candidate\n');
      final candidateChanged = snapshot();
      expect(
        (await apply(candidatePath, review, code: 2))['status'],
        'invalid_input',
      );
      expect(snapshot(), candidateChanged);
    },
  );

  test('checks effective protection changes made after review', () async {
    final active = write(activePath, minimal);
    write('profile.yaml', '''
schema_version: 1
id: evolving-profile
version: 1.0.0
''');
    final installed = (await run([
      'profile',
      'import',
      'profile.yaml',
    ], 0))['data'];
    final relativeRecord = (installed['files'] as List).single as String;
    final record = File(p.joinAll([root.path, ...relativeRecord.split('/')]));
    active.writeAsStringSync(
      'schema_version: 1\nprofile: evolving-profile\nprofile_version: 1.0.0\n',
    );
    write(candidatePath, minimal);
    final review = (await edit(candidatePath))['data'] as Map;
    final profile = jsonDecode(record.readAsStringSync()) as Map;
    profile['protected_paths'] = ['DevKit.YAML'];
    record.writeAsStringSync(jsonEncode(profile));

    final protected = snapshot();
    final refused = await apply(candidatePath, review, code: 2);
    expect(refused['message'], contains('protected'));
    expect(snapshot(), protected);
  });

  test(
    'invalid or unsafe inputs leave the active configuration untouched',
    () async {
      const marker = 'synthetic_unshared_config_text';
      final active = write(activePath, minimal);
      write('malformed.yaml', 'name: [$marker\n');
      write('incompatible.yaml', 'schema_version: 2\nprofile: minimal\n');
      write('invalid-settings.yaml', '${minimal}generators: $marker\n');
      final candidate = write(candidatePath, minimal);
      const linkedCandidate = '${marker}_link.yaml';
      if (!Platform.isWindows) {
        Link(p.join(root.path, linkedCandidate)).createSync(candidate.path);
      }
      final before = snapshot();
      for (final (path, status) in [
        ('malformed.yaml', 'invalid_yaml'),
        ('incompatible.yaml', 'invalid_input'),
        ('invalid-settings.yaml', 'invalid_input'),
        ('../$marker.yaml', 'invalid_input'),
        if (!Platform.isWindows) (linkedCandidate, 'invalid_input'),
      ]) {
        final refused = await edit(path, code: 2);
        expect(refused['status'], status);
        expect(jsonEncode(refused), isNot(contains(marker)));
        expect(snapshot(), before);
      }

      active.deleteSync();
      final withoutBaseline = snapshot();
      expect((await edit(candidatePath, code: 2))['status'], 'invalid_input');
      expect(snapshot(), withoutBaseline);
    },
  );
}
