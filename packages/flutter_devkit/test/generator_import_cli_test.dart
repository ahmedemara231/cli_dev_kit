import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:flutter_devkit/src/config_edit_writer.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

void main() {
  const minimal = 'schema_version: 1\nprofile: minimal\n';
  const draftPath = 'draft label.json';
  const command = ['generator', 'import', draftPath];
  const preview = [...command, '--dry-run'];
  const marker = 'private_template_text';
  const comment = '# keep this project comment';
  late Directory root;
  late File active;
  late File draft;

  File file(String relative) =>
      File(p.joinAll([root.path, ...relative.split('/')]));
  String digest(File file) => sha256.convert(file.readAsBytesSync()).toString();
  Map<String, String?> snapshot() => {
    for (final entry in root.listSync(recursive: true, followLinks: false))
      p.relative(entry.path, from: root.path): entry is File
          ? base64Encode(entry.readAsBytesSync())
          : null,
  };

  Future<Map<String, dynamic>> run(
    List<String> args, [
    int expected = 0,
  ]) async {
    final output = StringBuffer();
    final errors = StringBuffer();
    final exit = await DevKitCli(
      stdout: output,
      stderr: errors,
    ).run(['--project', root.path, '--json', '--offline', '--no-ai', ...args]);
    expect(errors.toString(), isEmpty);
    expect(
      output.toString(),
      isNot(anyOf(contains(marker), contains(comment))),
    );
    expect(exit, expected, reason: output.toString());
    final report = jsonDecode(output.toString()) as Map<String, dynamic>;
    expect(report['exit_code'], expected);
    return report;
  }

  List<String> approve(Map review) => [
    ...command,
    for (final key in ['baseline', 'candidate', 'generator'])
      if (review.containsKey('${key}_sha256')) ...[
        '--expect-$key',
        review['${key}_sha256'] as String,
      ],
  ];

  setUp(() async {
    root = Directory.systemTemp.createTempSync('devkit-generator-import-');
    active = file('devkit.yaml')..writeAsStringSync(minimal);
    draft = file(draftPath);
    final source = file('label.txt')
      ..writeAsStringSync(
        "// $marker\nclass {{class_name}}Label { static const value = '{{value}}'; }\n",
      );
    await run([
      'generator',
      'create',
      'label',
      draftPath,
      '--template',
      'label.txt',
      '--output',
      'lib/labels',
      '--naming',
      '{{name}}_label.dart',
      '--input',
      'value',
      '--requires',
      'labels',
    ]);
    source.deleteSync();
  });
  tearDown(() => root.deleteSync(recursive: true));

  test(
    'reviews exact bytes without writing and requires three approvals',
    () async {
      final before = snapshot();
      final review = (await run(preview))['data'] as Map;
      expect(review['status'], 'proposed');
      expect(review['generator'], 'label');
      expect(review['missing_dependencies'], ['labels']);
      expect(review['baseline_sha256'], digest(active));
      expect(review['generator_sha256'], digest(draft));
      expect(review['candidate_sha256'], matches(RegExp(r'^[0-9a-f]{64}$')));
      expect((await run(command, 7))['status'], 'approval_required');
      await run(approve({...review}..remove('generator_sha256')), 2);
      await run(approve({...review, 'generator_sha256': 'invalid'}), 2);
      for (final key in ['baseline', 'candidate', 'generator']) {
        await run(approve({...review, '${key}_sha256': '0' * 64}), 2);
      }
      expect(snapshot(), before);
      active.writeAsStringSync('$minimal$comment\n');
      final changed = snapshot();
      await run(approve(review), 2);
      expect(snapshot(), changed);
    },
  );

  test('even whitespace-only draft changes invalidate the review', () async {
    final review = (await run(preview))['data'] as Map;
    draft.writeAsStringSync('\n', mode: FileMode.append);
    final before = snapshot();
    final fresh = (await run(preview))['data'] as Map;
    expect(fresh['candidate_sha256'], review['candidate_sha256']);
    expect(fresh['generator_sha256'], isNot(review['generator_sha256']));
    await run(approve(review), 2);
    expect(snapshot(), before);
  });

  test(
    'registers the reviewed generator and renders from the project',
    () async {
      const original =
          '''${minimal}generators:
  note: {content: retained, naming: '{{name}}.dart', output: lib}
protected_paths: [lib/other] $comment
''';
      active.writeAsStringSync(original);
      final review = (await run(preview))['data'] as Map;
      final applied = (await run(approve(review)))['data'] as Map;
      final backup = applied['backup'] as String;
      expect(applied, {
        ...review,
        'status': 'applied',
        'dry_run': false,
        'backup': backup,
      });
      expect(file(backup).readAsBytesSync(), utf8.encode(original));
      expect(digest(active), review['candidate_sha256']);
      expect(digest(draft), review['generator_sha256']);
      expect(active.readAsStringSync(), contains(comment));
      final config = loadYaml(active.readAsStringSync());
      expect(config['protected_paths'], ['lib/other']);
      expect(config['generators']['note']['content'], 'retained');
      draft.deleteSync();
      file('pubspec.yaml').writeAsStringSync('dependencies: {labels: any}\n');
      await run(['make', 'label', 'book', '--var', 'value=Reading']);
      final generated = file('lib/labels/book_label.dart').readAsStringSync();
      expect(generated, contains('class BookLabel'));
      expect(generated, contains("value = 'Reading'"));
    },
    skip: !ConfigEditWriter.isSupported,
  );

  Future<void> expectRefusal(String reason) async {
    final before = snapshot();
    expect((await run(preview, 2))['message'], contains(reason));
    expect(snapshot(), before);
  }

  test('refuses duplicate project generators and protected destinations', () async {
    active.writeAsStringSync(
      "${minimal}generators:\n  label: {content: retained, naming: '{{name}}.dart', output: lib}\n",
    );
    await expectRefusal('already exists');
    for (final path in ['DevKit.YAML', '.devkit/config-edits']) {
      active.writeAsStringSync('${minimal}protected_paths: [$path]\n');
      await expectRefusal('protected');
    }
  });

  test(
    'missing dependencies do not free built-in or pinned generator names',
    () async {
      final original = draft.readAsStringSync();
      draft.writeAsStringSync(original.replaceFirst('"label"', '"screen"'));
      await expectRefusal('already exists');

      draft.writeAsStringSync(original);
      file('profile.yaml').writeAsStringSync('''
schema_version: 1
id: library
version: 1.0.0
generators:
  label:
    content: retained
    naming: '{{name}}.dart'
    output: lib
    required_dependencies: [shelf]
''');
      await run(['profile', 'import', 'profile.yaml']);
      active.writeAsStringSync(
        'schema_version: 1\nprofile: library\nprofile_version: 1.0.0\n',
      );
      await expectRefusal('already exists');
    },
  );

  test(
    'rejects unsafe sources and nonportable definitions without excerpts',
    () async {
      final document = jsonDecode(draft.readAsStringSync()) as Map;
      final label = document['generators']['label'] as Map;
      final secret = 'ghp_${'a' * 36}';
      for (final invalid in [
        {...document, 'protected_paths': []},
        {
          ...document,
          'generators': {'label': label, 'other': label},
        },
        for (final definition in [
          {...label, 'hook': marker},
          {...label, 'template': 'label.txt'}..remove('content'),
          {...label, 'output': '../outside'},
          {...label, 'content': secret},
        ])
          {
            ...document,
            'generators': {'label': definition},
          },
      ]) {
        draft.writeAsStringSync(jsonEncode(invalid));
        final before = snapshot();
        final refused = await run(preview, 2);
        expect(jsonEncode(refused), isNot(contains(secret)));
        expect(snapshot(), before);
      }
      draft.writeAsStringSync('generators: [$marker');
      final before = snapshot();
      await run(preview, 2);
      await run(['generator', 'import', '../$marker.json', '--dry-run'], 2);
      expect(snapshot(), before);
    },
  );
}
