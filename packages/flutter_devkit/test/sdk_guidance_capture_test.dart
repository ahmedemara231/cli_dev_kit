import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/android_release_guidance.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:flutter_devkit/src/package_release_guidance.dart';
import 'package:flutter_devkit/src/project.dart';
import 'package:flutter_devkit/src/sdk_guidance_capture.dart';
import 'package:flutter_devkit/src/sdk_release_guidance.dart';
import 'package:test/test.dart';

void main() {
  late Directory root;
  late Project project;

  setUp(() {
    root = Directory.systemTemp.createTempSync('devkit-guidance-');
    project = Project.find(path: root.path);
  });
  tearDown(() => root.deleteSync(recursive: true));

  Map<String, String> source(Uri uri, String text) {
    final bytes = utf8.encode(text);
    return {
      'url': uri.toString(),
      'base64': base64.encode(bytes),
      'sha256': sha256.convert(bytes).toString(),
    };
  }

  Map<String, Object?> document(
    String sdk,
    String version,
    Map<String, String> releaseNotes, {
    Map<String, String>? metadata,
  }) => {
    'schema_version': 1,
    'kind': 'sdk_release_guidance',
    'sdk': sdk,
    'version': version,
    'retrieved_at': '2026-12-01T17:00:00.000Z',
    'release_notes': releaseNotes,
    if (metadata != null) 'metadata': metadata,
  };

  void write(Map<String, Object?> cache) =>
      File(project.resolve('guidance.json'))
          .writeAsStringSync(jsonEncode(cache));

  test('replays Flutter notes and preserves the exact-version section gap', () {
    const flutterVersion = '3.44.0';
    final uri = SdkGuidanceCapture.initialSource('flutter', flutterVersion);
    expect(
      uri.toString(),
      'https://docs.flutter.dev/release/release-notes/release-notes-3.44.0.md',
    );
    final notes = source(uri, '# Flutter 3.44.0 release notes\n\n## Changes\n');
    write(document('flutter', flutterVersion, notes));
    final loaded = SdkGuidanceCapture.load(project, 'guidance.json');
    expect(loaded.sdk, 'flutter');
    expect(loaded.version, flutterVersion);
    expect(loaded.report['status'], 'version_section_available');
    expect(loaded.report['path'], 'guidance.json');
    expect(loaded.report['retrieved_at'], '2026-12-01T17:00:00.000Z');
    expect((loaded.report['release_notes'] as Map)['sha256'], notes['sha256']);

    write(
      document(
        'flutter',
        flutterVersion,
        source(uri, '# Flutter 3.44.1 release notes\n'),
      ),
    );
    expect(
      SdkGuidanceCapture.load(project, 'guidance.json').report['status'],
      'version_section_unavailable',
    );
    write(document('flutter', flutterVersion, {...notes, 'sha256': '0' * 64}));
    expect(
      () => SdkGuidanceCapture.load(project, 'guidance.json'),
      throwsFormatException,
    );
  });

  test('binds Dart notes to validated exact VERSION bytes and revision', () {
    const version = '3.14.0';
    const revision = 'fa8c1270c374c1346931583a17c3b7f278d3822d';
    final metadata = source(
      SdkGuidanceCapture.initialSource('dart', version),
      jsonEncode({
        'version': version,
        'revision': revision,
        'date': '2026-11-04',
      }),
    );
    final notes = source(
      Uri.parse(
        'https://raw.githubusercontent.com/dart-lang/sdk/$revision/CHANGELOG.md',
      ),
      '## 3.14.0\n\n- **Breaking change:** Example is gone.\n',
    );
    write(document('dart', version, notes, metadata: metadata));
    final report = SdkGuidanceCapture.load(project, 'guidance.json').report;
    final stable = report['stable_release'] as Map;
    expect(stable['revision'], revision);
    expect(stable['released_on'], '2026-11-04');
    expect(stable['sha256'], metadata['sha256']);

    write(
      document('dart', version, {
        ...notes,
        'url': 'https://example.invalid',
      }, metadata: metadata),
    );
    expect(
      () => SdkGuidanceCapture.load(project, 'guidance.json'),
      throwsFormatException,
    );
    expect(
      () => SdkGuidanceCapture.load(project, '../guidance.json'),
      throwsFormatException,
    );
  });

  test(
    'CLI previews exact sources offline and refuses implicit acquisition',
    () async {
      Future<(int, Map<String, dynamic>)> run(List<String> command) async {
        final output = StringBuffer();
        final code = await DevKitCli(
          stdout: output,
          stderr: StringBuffer(),
        ).run(['--project', root.path, '--json', '--offline', ...command]);
        return (code, jsonDecode(output.toString()) as Map<String, dynamic>);
      }

      const command = [
        'upgrade',
        'fetch-guidance',
        'dart',
        '3.14.0',
        'guidance.json',
      ];
      final (previewCode, preview) = await run([...command, '--dry-run']);
      expect(previewCode, 0);
      expect(
        (preview['data'] as Map)['official_url'],
        SdkGuidanceCapture.initialSource('dart', '3.14.0').toString(),
      );
      expect((await run(command)).$1, 5);
      final native = [...command]
        ..replaceRange(2, 4, ['flutter-android', '3.50.1']);
      final (nativeCode, nativePreview) = await run([...native, '--dry-run']);
      expect(nativeCode, 0);
      expect(
        (nativePreview['data'] as Map)['official_url'],
        AndroidReleaseGuidance.forVersion('3.50.1')!.uri.toString(),
      );
      expect((await run(native)).$1, 5);
      native[3] = '3.50.2';
      expect((await run([...native, '--dry-run'])).$1, 2);
      final package = [...command]
        ..replaceRange(2, 4, ['package:material_ui', '1.1.0']);
      final (packageCode, packagePreview) = await run([
        ...package,
        '--dry-run',
      ]);
      expect(packageCode, 0);
      expect(
        (packagePreview['data'] as Map)['official_url'],
        PackageReleaseGuidance.forVersion(
          'material_ui',
          '1.1.0',
        )!.uri.toString(),
      );
      expect((await run(package)).$1, 5);
      package[3] = '1.0.1';
      expect((await run([...package, '--dry-run'])).$1, 2);
      expect(
        (await run([
          'upgrade',
          'fetch-guidance',
          'flutter',
          '3.14',
          'out.json',
        ])).$1,
        2,
      );
      expect(
        (await run(['upgrade', 'flutter', '--guidance', 'guidance.json'])).$1,
        2,
      );
      expect(root.listSync(), isEmpty);
    },
  );

  test('Android replay requires the independently pinned source digest', () {
    const version = '3.50.1';
    final uri = SdkGuidanceCapture.initialSource('flutter-android', version);
    final record = document('flutter-android', version, {});
    record['native_policy'] = source(
      uri,
      'A different policy with its own digest.',
    );
    record.remove('release_notes');
    write(record);
    expect(
      () => SdkGuidanceCapture.load(project, 'guidance.json'),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains('differs from the reviewed revision'),
        ),
      ),
    );
  });

  test('published package guidance cannot reuse a different changelog', () {
    const sdk = 'package:material_ui';
    const version = '1.0.0';
    final uri = SdkGuidanceCapture.initialSource(sdk, version);
    final record = document(sdk, version, {});
    record['package_changelog'] = source(uri, '## 1.0.0\nCounterfeit');
    record.remove('release_notes');
    write(record);
    expect(
      () => SdkGuidanceCapture.load(project, 'guidance.json'),
      throwsFormatException,
    );
  });

  test('reports reviewed package gaps only for a relevant transition', () {
    Map range(String role) =>
        sdkReleaseGuidance([
              (
                version: '3.50.0',
                rangeRole: role,
                bundledDart: {'3.14.0'},
                revisions: <String>{},
              ),
            ])['package_range']
            as Map;
    expect(range('baseline')['status'], 'review_unavailable_for_range');
    final transition = range('target');
    expect(transition['status'], 'incomplete');
    expect(transition['flutter_transition'], '3.50.0');
    expect((transition['releases'] as List).map((row) => row['status']), [
      'not_captured',
      'not_captured',
      'not_captured',
    ]);
  });

  test('reports exact Android archive revision and capture gaps', () {
    final expected = AndroidReleaseGuidance.forVersion('3.47.7')!.revision;
    final report = sdkReleaseGuidance([
      (
        version: '3.47.7',
        rangeRole: 'baseline',
        bundledDart: {'3.13.5'},
        revisions: {expected},
      ),
      (
        version: '3.47.8',
        rangeRole: 'intervening',
        bundledDart: {'3.13.6'},
        revisions: {},
      ),
      (
        version: '3.50.1',
        rangeRole: 'intervening',
        bundledDart: {'3.14.0'},
        revisions: {'another-revision'},
      ),
      (
        version: '3.50.2',
        rangeRole: 'target',
        bundledDart: {'3.14.1'},
        revisions: {'unreviewed-revision'},
      ),
    ]);
    final native = report['android_toolchain_range'] as Map;
    expect(native['status'], 'incomplete');
    expect((native['releases'] as List).map((row) => row['status']), [
      'not_captured',
      'archive_revision_unresolved',
      'archive_revision_mismatch',
      'review_unavailable',
    ]);
  });
}
