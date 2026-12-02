import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/flutter_migration_guidance.dart';
import 'package:flutter_devkit/src/project.dart';
import 'package:flutter_devkit/src/web_safe_area_assessment.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const _path = 'web/index.html';
const _cover =
    '<meta name=viewport content="width=device-width, viewport-fit=cover">';

void main() {
  final guide = FlutterMigrationGuidance.forSource(
    'flutter-guide:viewport-fit-cover-safe-area',
    '3.50.0',
  )!;
  final capturedGuide = <String, Object?>{
    ...guide.report(),
    'retrieved_at': '2026-12-02T04:30:00.000Z',
    'authenticity': 'verified_pinned_source',
    'source': {
      'url': guide.uri.toString(),
      'sha256': guide.sha256,
      'revision': guide.revision,
    },
  };
  late Project project;
  late File index;

  setUp(() {
    final root = Directory.systemTemp.createTempSync('devkit-web-safe-area-');
    addTearDown(() => root.deleteSync(recursive: true));
    project = Project.find(path: root.path);
    index = File(p.join(root.path, 'web', 'index.html'));
  });

  Map<String, Object?> assess({
    String pathStatus = 'present',
    Map<String, Object?>? capturedSource,
  }) {
    final result = HttpOverrides.runZoned(
      () => flutterWebSafeAreaAssessment(
        project,
        pathStatus: pathStatus,
        capturedSource: capturedSource,
      ),
      createHttpClient: (_) => throw StateError('Unexpected HTTP client'),
    );
    expect(result['id'], 'flutter_3_50_0_web_safe_area');
    expect(result['runtime_status'], 'pending');
    return result;
  }

  void write(List<int> bytes) => index
    ..createSync(recursive: true)
    ..writeAsBytesSync(bytes);

  test('observes only the real head viewport declaration and keeps bytes', () {
    final bytes = utf8.encode('''
<!doctype html>
<html><head>
<!-- <meta name=viewport content="viewport-fit=contain"> -->
<script>const markup = '<meta name=viewport content="viewport-fit=auto">';</script>
<META nAmE=VIEWPORT CoNtEnT="width=device-width, Viewport-Fit = Co&#118;Er">
</head><body></body></html>
''');
    write(bytes);

    final result = assess(capturedSource: capturedGuide);
    expect(result['status'], 'review_required');
    expect(result['guide_status'], 'captured');
    expect(result['viewport'], {
      'path': _path,
      'status': 'cover_declared',
      'viewport_fit': 'cover',
      'sha256': sha256.convert(bytes).toString(),
    });
    expect(index.readAsBytesSync(), bytes);

    final noGuide = assess();
    expect(noGuide['status'], 'partial');
    expect(noGuide['guide_status'], 'not_captured');
    expect(noGuide['viewport'], result['viewport']);
    expect(index.readAsBytesSync(), bytes);
  });

  test(
    'distinguishes observed non-cover and missing viewport declarations',
    () {
      for (final (head, status, fit) in [
        (
          '<meta name=viewport content=viewport-fit&#61;contain>',
          'other_fit_declared',
          'contain',
        ),
        (
          '<meta name=viewport content="viewport-fit=auto">',
          'other_fit_declared',
          'auto',
        ),
        (
          '<meta name=viewport content="width=device-width">',
          'fit_not_declared',
          null,
        ),
        (
          '<meta name=description content="viewport-fit=cover">',
          'viewport_not_declared',
          null,
        ),
      ]) {
        final bytes = utf8.encode('<!doctype html><head>$head</head>');
        write(bytes);
        final result = assess(capturedSource: capturedGuide);
        expect(result['status'], 'observed');
        expect(result['guide_status'], 'captured');
        expect(result['viewport'], {
          'path': _path,
          'status': status,
          if (fit != null) 'viewport_fit': fit,
          'sha256': sha256.convert(bytes).toString(),
        });
        expect(index.readAsBytesSync(), bytes);
      }
    },
  );

  test(
    'leaves duplicate, misplaced, or unknown viewport declarations ambiguous',
    () {
      const privateFit = 'fixture-private-fit';
      for (final markup in [
        '<head>$_cover$_cover</head>',
        '<head><meta name=viewport content="viewport-fit=cover, viewport-fit=contain"></head>',
        '<head><meta name=viewport content="viewport-fit=cover" content="viewport-fit=auto"></head>',
        '<head><meta name=viewport content="viewport-fit=$privateFit"></head>',
        '<head></head><body>$_cover</body>',
      ]) {
        final bytes = utf8.encode('<!doctype html>$markup');
        write(bytes);
        final result = assess(capturedSource: capturedGuide);
        expect(result['status'], 'partial');
        expect(result['viewport'], {
          'path': _path,
          'status': 'ambiguous',
          'sha256': sha256.convert(bytes).toString(),
        }, reason: markup);
        expect(jsonEncode(result), isNot(contains(privateFit)));
        expect(index.readAsBytesSync(), bytes);
      }
    },
  );

  test('reports absent and unverified paths without creating files', () {
    for (final status in ['absent', 'path_unverified']) {
      final result = assess(pathStatus: status, capturedSource: capturedGuide);
      expect(result['status'], 'partial');
      expect(result['viewport'], {'path': _path, 'status': status});
      expect(index.existsSync(), isFalse);
      expect(index.parent.existsSync(), isFalse);
    }
  });

  test('reports invalid UTF-8 and an oversized index as unavailable', () {
    for (final bytes in [
      [0xff, 0xfe],
      [
        ...utf8.encode('<head>$_cover</head>'),
        ...List.filled(256 * 1024, 0x20),
      ],
    ]) {
      write(bytes);
      final result = assess(capturedSource: capturedGuide);
      expect(result['status'], 'partial');
      expect(result['viewport'], {'path': _path, 'status': 'unavailable'});
      expect(index.readAsBytesSync(), bytes);
    }
  });

  test('does not read an index linked outside the project', () {
    final outside = Directory.systemTemp.createTempSync('devkit-web-linked-');
    addTearDown(() => outside.deleteSync(recursive: true));
    final target = File(p.join(outside.path, 'index.html'));
    final bytes = utf8.encode('<head>$_cover</head>');
    target.writeAsBytesSync(bytes);
    index.parent.createSync();
    final link = Link(index.path)..createSync(target.path);

    final result = assess(capturedSource: capturedGuide);
    expect(result['status'], 'partial');
    expect(result['viewport'], {'path': _path, 'status': 'unavailable'});
    expect(link.targetSync(), target.path);
    expect(target.readAsBytesSync(), bytes);
  }, skip: Platform.isWindows);
}
