import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/analyzer_inputs.dart';
import 'package:flutter_devkit/src/project.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;
  late AnalyzerInputs evidence;

  String path(String relative) =>
      p.joinAll([root.path, ...relative.split('/')]);

  List<Map<String, Object?>> rows(Map<String, Object?> observation) =>
      (observation['paths'] as List).cast<Map<String, Object?>>();

  setUp(() {
    root = Directory.systemTemp.createTempSync('analyzer_input_evidence_');
    evidence = AnalyzerInputs(Project.find(path: root.path));
  });
  tearDown(() => root.deleteSync(recursive: true));

  test('observes exact present and absent paths without returning content', () {
    const contents = 'synthetic package configuration';
    final file = File(path('.dart_tool/package_config.json'))
      ..createSync(recursive: true)
      ..writeAsStringSync(contents);
    File(path('pubspec.lock')).createSync();
    File(path('pubspec_overrides.yaml')).writeAsStringSync('untracked here');

    final first = evidence.observe();
    expect(first['status'], 'available');
    expect(
      rows(first).map((row) => row['path']),
      AnalyzerInputs.knownPaths.keys,
    );
    expect(rows(first).first, {
      'path': '.dart_tool/package_config.json',
      'kind': 'package_configuration',
      'status': 'present',
      'sha256': sha256.convert(utf8.encode(contents)).toString(),
      'bytes': contents.length,
    });
    expect(rows(first)[1], {
      'path': 'analysis_options.yaml',
      'kind': 'analysis_options',
      'status': 'absent',
    });
    expect(rows(first)[3]['status'], 'present');
    expect(rows(first)[3]['bytes'], 0);
    expect(jsonEncode(first), isNot(contains(contents)));
    expect(jsonEncode(evidence.observe()), jsonEncode(first));

    file.writeAsStringSync(contents.toUpperCase());
    final changed = rows(evidence.observe()).first;
    expect(changed['bytes'], rows(first).first['bytes']);
    expect(changed['sha256'], isNot(rows(first).first['sha256']));
    file.deleteSync();
    expect(rows(evidence.observe()).first['status'], 'absent');
  });

  test('reports matching evidence and distinguishes all live path deltas', () {
    const packageConfig = '.dart_tool/package_config.json';
    final settings = File(path(packageConfig))
      ..createSync(recursive: true)
      ..writeAsStringSync('before');
    final lock = File(path('pubspec.lock'))..createSync();
    final captured = evidence.observe();
    expect(evidence.compareCaptured(captured), {
      'status': 'matching',
      'added_paths': <String>[],
      'removed_paths': <String>[],
      'changed_paths': <String>[],
      'unavailable_paths': <String>[],
    });
    expect(AnalyzerInputs.blockingReason(captured, evidence.observe()), isNull);

    settings.writeAsStringSync('BEFORE');
    lock.deleteSync();
    File(path('pubspec.yaml')).createSync();
    File(path('analysis_options.yaml')).createSync();
    File(path('pubspec_overrides.yaml')).createSync();
    expect(evidence.compareCaptured(captured), {
      'status': 'changed',
      'added_paths': ['analysis_options.yaml', 'pubspec.yaml'],
      'removed_paths': ['pubspec.lock'],
      'changed_paths': [packageConfig],
      'unavailable_paths': <String>[],
    });
    expect(
      AnalyzerInputs.blockingReason(captured, evidence.observe()),
      'analyzer_inputs_changed',
    );
  });

  test('retains known deltas when another input is unavailable', () {
    final manifest = File(path('pubspec.yaml'))..createSync();
    final settings = File(path('analysis_options.yaml'))..createSync();
    final lock = File(path('pubspec.lock'))..createSync();
    final captured = evidence.observe();

    settings.deleteSync();
    Directory(path('analysis_options.yaml')).createSync();
    File(path('devkit.yaml')).createSync();
    lock.deleteSync();
    manifest.writeAsStringSync('a');

    expect(evidence.compareCaptured(captured), {
      'status': 'unavailable',
      'added_paths': ['devkit.yaml'],
      'removed_paths': ['pubspec.lock'],
      'changed_paths': ['pubspec.yaml'],
      'unavailable_paths': ['analysis_options.yaml'],
    });
    expect(
      AnalyzerInputs.blockingReason(captured, evidence.observe()),
      'analyzer_inputs_unavailable',
    );
  });

  test('missing captured evidence returns without reading live input', () {
    File(path('pubspec.yaml')).createSync();
    final comparison = IOOverrides.runZoned(
      () => evidence.compareCaptured(null),
      createFile: (path) => throw StateError('Unexpected file read: $path'),
    );
    expect(comparison, {
      'status': 'unavailable',
      'reason': 'captured_inputs_unavailable',
    });
  });

  test(
    'oversized file, directory and non-directory parent are unavailable',
    () {
      final oversized = File(path('analysis_options.yaml'))
          .openSync(mode: FileMode.write);
      try {
        oversized.truncateSync(maxProjectDocumentBytes + 1);
      } finally {
        oversized.closeSync();
      }
      Directory(path('devkit.yaml')).createSync();
      File(path('.dart_tool')).createSync();

      final observation = evidence.observe();
      expect(observation['status'], 'partial');
      expect(rows(observation).map((row) => row['status']), [
        'unavailable',
        'unavailable',
        'unavailable',
        'absent',
        'absent',
      ]);
      expect(rows(observation).take(3).every((row) => row.length == 3), isTrue);
      expect(() => AnalyzerInputs.validate(observation), throwsFormatException);
    },
  );

  test('symlinks at the input or its parent are unavailable', () {
    final target = Directory(path('target'))..createSync();
    final packageConfig = File(p.join(target.path, 'package_config.json'))
      ..writeAsStringSync('content behind the link');
    Link(path('.dart_tool')).createSync(target.path);
    Link(path('pubspec.yaml')).createSync(packageConfig.path);
    Link(path('pubspec.lock')).createSync(path('missing'));

    final observation = evidence.observe();
    expect(observation['status'], 'partial');
    expect(rows(observation).map((row) => row['status']), [
      'unavailable',
      'absent',
      'absent',
      'unavailable',
      'unavailable',
    ]);
  }, skip: Platform.isWindows);

  test('does not open a named pipe as an analyzer input', () async {
    final result = await Process.run('mkfifo', [path('analysis_options.yaml')]);
    expect(result.exitCode, 0, reason: '${result.stderr}');
    final observation = evidence.observe();
    expect(observation['status'], 'partial');
    expect(rows(observation)[1]['status'], 'unavailable');
  }, skip: Platform.isWindows);

  test('validates and orders persisted rows independent of the worktree', () {
    final file = File(path('pubspec.yaml'))..writeAsStringSync('name: fixture');
    final observation = evidence.observe();
    final persisted = jsonDecode(
      jsonEncode({
        'status': 'available',
        'paths': rows(observation).reversed.toList(),
      }),
    );
    file.deleteSync();
    expect(
      jsonEncode(AnalyzerInputs.validate(persisted)),
      jsonEncode(observation),
    );
  });

  test('rejects evidence with missing, extra or malformed exact rows', () {
    final expected = rows(evidence.observe());
    final first = expected.first;
    final tail = expected.skip(1);
    final present = {
      ...first,
      'status': 'present',
      'sha256': 'a' * 64,
      'bytes': 4,
    };
    final badPaths = [
      expected.take(4).toList(),
      [...expected, first],
      [expected[1], ...tail],
      [
        {...first, 'path': '../pubspec.yaml'},
        ...tail,
      ],
      [
        {...first, 'kind': 'package_manifest'},
        ...tail,
      ],
      [
        {...first, 'status': 'unavailable'},
        ...tail,
      ],
      [
        {...first, 'sha256': 'a' * 64},
        ...tail,
      ],
      [
        {...present, 'sha256': '${'a' * 64}\n'},
        ...tail,
      ],
      [
        {...present, 'sha256': 'A' * 64},
        ...tail,
      ],
      [
        {...present, 'bytes': '4'},
        ...tail,
      ],
      [
        {...present, 'bytes': -1},
        ...tail,
      ],
      [
        {...present, 'bytes': maxProjectDocumentBytes + 1},
        ...tail,
      ],
      [
        {...present, 'contents': 'redacted'},
        ...tail,
      ],
    ];
    for (final paths in badPaths) {
      expect(
        () => AnalyzerInputs.validate({'status': 'available', 'paths': paths}),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            'Invalid analyzer input evidence.',
          ),
        ),
      );
    }
    expect(
      () => AnalyzerInputs.validate({...evidence.observe(), 'extra': true}),
      throwsFormatException,
    );
  });
}
