import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:flutter_devkit/src/config_edit_writer.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  const project = 'schema_version: 1\nprofile: minimal\n';
  const body = "const privateMarker = '{{name}} café';\n";
  const version = '1.2.3';
  const create = [
    'generator',
    'create',
    'badge',
    'draft.json',
    '--template',
    'badge.txt',
    '--output',
    'lib',
    '--naming',
    '{{name}}.dart',
    '--template-version',
  ];
  const register = ['generator', 'import', 'draft.json'];
  const preview = [...register, '--dry-run'];
  final inlineDigest = sha256.convert(utf8.encode(body)).toString();
  late Directory root;
  late File config;
  late File source;
  late File draft;

  File file(String relative) =>
      File(p.joinAll([root.path, ...relative.split('/')]));
  String digest(File file) => sha256.convert(file.readAsBytesSync()).toString();
  Map<String, String?> snapshot() => {
    for (final entry in root.listSync(recursive: true, followLinks: false))
      p.relative(entry.path, from: root.path): entry is File
          ? digest(entry)
          : null,
  };

  setUp(() {
    root = Directory.systemTemp.createTempSync('devkit-template-pin-');
    config = file('devkit.yaml')..writeAsStringSync(project);
    // Only the file pin covers the byte-order mark removed by UTF-8 decoding.
    source = file('badge.txt')..writeAsStringSync('\uFEFF$body');
    draft = file('draft.json');
  });
  tearDown(() => root.deleteSync(recursive: true));

  Future<Map<String, dynamic>> run(
    List<String> args, [
    int expected = 0,
  ]) async {
    final output = StringBuffer();
    final errors = StringBuffer();
    final code = await DevKitCli(
      stdout: output,
      stderr: errors,
    ).run(['--project', root.path, '--json', '--offline', '--no-ai', ...args]);
    expect(errors.toString(), isEmpty);
    expect(output.toString(), isNot(contains('privateMarker')));
    expect(code, expected, reason: output.toString());
    final report = jsonDecode(output.toString()) as Map<String, dynamic>;
    expect(report['exit_code'], expected);
    return report;
  }

  Future<void> checkPin(
    String kind,
    String expectedDigest, {
    bool changed = false,
  }) async {
    final before = snapshot();
    for (final group in ['generator', 'template']) {
      for (final action in ['inspect', 'validate']) {
        final validate = action == 'validate';
        final result = await run([
          group,
          action,
          'badge',
        ], validate && changed ? 3 : 0);
        final template = result['data']['template'] as Map;
        expect(template['source'], kind);
        expect(template['template_version'], version);
        expect(template['template_sha256'], expectedDigest);
        if (validate) {
          final validation = template['validation'] as Map;
          expect(validation['status'], changed ? 'invalid' : 'valid');
          if (changed) {
            expect(
              (validation['issues'] as List).single,
              containsPair('kind', 'template_digest_mismatch'),
            );
          } else {
            expect(validation['issues'], isEmpty);
          }
        } else {
          expect(template, isNot(contains('validation')));
        }
        expect(snapshot(), before);
      }
    }
    if (changed) {
      for (final dryRun in [true, false]) {
        await run(['make', 'badge', 'page', if (dryRun) '--dry-run'], 2);
        expect(snapshot(), before);
      }
    } else {
      await run(['make', 'badge', 'book']);
      expect(
        file('lib/book.dart').readAsStringSync().trim(),
        "const privateMarker = 'book café';",
      );
    }
  }

  test(
    'create pins captured inline text and preview rejects tampering',
    () async {
      final before = snapshot();
      await run([...create, '^1.2.3'], 2);
      final plan = await run([...create, version, '--dry-run']);
      expect(snapshot(), before);
      await run([...create, version]);
      expect(plan['data']['sha256'], {'draft.json': digest(draft)});
      final document = jsonDecode(draft.readAsStringSync()) as Map;
      final badge = document['generators']['badge'] as Map;
      expect(badge['content'], body);
      expect(badge['template_version'], version);
      expect(badge['template_sha256'], inlineDigest);
      source.deleteSync();
      final captured = snapshot();
      await run(preview);
      expect(snapshot(), captured);

      badge['content'] = body.replaceFirst('café', 'cafÉ');
      draft.writeAsStringSync(jsonEncode(document));
      final changed = snapshot();
      await run(preview, 2);
      expect(snapshot(), changed);
      config.writeAsStringSync(jsonEncode({...document, 'profile': 'minimal'}));
      await checkPin('inline', inlineDigest, changed: true);
    },
  );

  test(
    'reviewed import preserves the pin and renders without the source',
    () async {
      await run([...create, version]);
      source.deleteSync();
      final review = (await run(preview))['data'] as Map;
      await run([
        ...register,
        for (final key in ['baseline', 'candidate', 'generator']) ...[
          '--expect-$key',
          review['${key}_sha256'] as String,
        ],
      ]);
      expect(digest(config), review['candidate_sha256']);
      draft.deleteSync();
      await checkPin('inline', inlineDigest);
    },
    skip: !ConfigEditWriter.isSupported,
  );

  test(
    'file pins cover raw bytes and reject same-size edits before make',
    () async {
      final fileDigest = digest(source);
      expect(fileDigest, isNot(inlineDigest));
      config.writeAsStringSync('''${project}generators:
  badge:
    output: lib
    naming: '{{name}}.dart'
    template: badge.txt
    template_version: '$version'
    template_sha256: '$fileDigest'
''');
      await checkPin('file', fileDigest);
      final size = source.lengthSync();
      source.writeAsStringSync('\uFEFF${body.replaceFirst('café', 'cafÉ')}');
      expect(source.lengthSync(), size);
      await checkPin('file', fileDigest, changed: true);
    },
  );
}
