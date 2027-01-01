import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;
  const directory = 'lib/features/login';
  const source = 'class PrivateMarker {}\n';
  final credential = 'ghp_${'a' * 36}';

  File write(String relative, String content) {
    final file = File(p.joinAll([root.path, ...relative.split('/')]));
    file.parent.createSync(recursive: true);
    return file..writeAsStringSync(content);
  }

  setUp(() {
    root = Directory.systemTemp.createTempSync('devkit-feature-template-');
    write('devkit.yaml', 'schema_version: 1\nprofile: minimal\n');
  });
  tearDown(() => root.deleteSync(recursive: true));

  String digest(List<int> bytes) => sha256.convert(bytes).toString();

  Map<String, String> snapshot() => {
    for (final entry in root.listSync(recursive: true, followLinks: false))
      p.relative(entry.path, from: root.path): switch (entry) {
        File() => digest(entry.readAsBytesSync()),
        Directory() => 'directory',
        Link() => entry.targetSync(),
        _ => throw StateError('Unexpected fixture entry type.'),
      },
  };

  Future<Map<String, dynamic>> review(
    List<String> args, {
    int expected = 0,
  }) async {
    final before = snapshot();
    final output = StringBuffer();
    final errors = StringBuffer();
    final code = await DevKitCli(stdout: output, stderr: errors).run([
      '--project',
      root.path,
      '--json',
      '--offline',
      '--no-ai',
      'template',
      'extract',
      ...args,
    ]);
    expect(snapshot(), before);
    expect(errors.toString(), isEmpty);
    expect(output.toString(), isNot(contains('PrivateMarker')));
    expect(output.toString(), isNot(contains(credential)));
    final result = jsonDecode(output.toString()) as Map<String, dynamic>;
    expect(code, expected, reason: '$args: $result');
    expect(result['exit_code'], expected);
    if (expected != 0) expect(result['data'], isEmpty);
    return result['data'] as Map<String, dynamic>;
  }

  Map<String, Object> record(String path, String contents) {
    final bytes = utf8.encode(contents);
    return {'path': path, 'bytes': bytes.length, 'sha256': digest(bytes)};
  }

  test(
    'reviews sorted Dart paths and original UTF-8 bytes without writing',
    () async {
      const nested = "\ufeffconst label = 'PrivateMarker مرحبا';\r\n";
      write('$directory/view.dart', source);
      write('$directory/data/nested/model.dart', nested);
      write('$directory/data/notes.txt', '').writeAsBytesSync([0xff]);
      write('lib/features/login_extra/model.dart', '').writeAsBytesSync([0xff]);
      final sources = [
        record('$directory/data/nested/model.dart', nested),
        record('$directory/view.dart', source),
      ];
      final result = await review(['login']);
      expect(result, {
        'feature': 'login',
        'directory': directory,
        'sources': sources,
        'source_sha256': digest(utf8.encode(jsonEncode(sources))),
      });
      expect(await review(['login', '--dry-run']), result);
    },
  );

  test(
    'binds the review to same-size edits, BOM changes and renames',
    () async {
      final file = write('$directory/model.dart', source);
      final original = await review(['login']);
      final edited = source.replaceFirst('class', 'mixin');
      file.writeAsStringSync(edited);
      final changed = await review(['login']);
      expect(changed['sources'], [record('$directory/model.dart', edited)]);
      expect(changed['source_sha256'], isNot(original['source_sha256']));
      file.writeAsStringSync('\ufeff$edited');
      final withBom = await review(['login']);
      expect(withBom['source_sha256'], isNot(changed['source_sha256']));
      file.renameSync(p.join(file.parent.path, 'renamed.dart'));
      final renamed = await review(['login']);
      expect(renamed['source_sha256'], isNot(withBom['source_sha256']));
      expect(renamed['sources'], [
        record('$directory/renamed.dart', '\ufeff$edited'),
      ]);
    },
  );

  test(
    'requires an explicit feature parent outside the minimal profile',
    () async {
      write('devkit.yaml', 'schema_version: 1\nprofile: custom\n');
      write('$directory/view.dart', source);
      const path = 'modules/auth/login/view.dart';
      write(path, source);
      await review(['login'], expected: 2);
      final data = await review(['login', '--root', 'modules/auth']);
      expect(data['directory'], 'modules/auth/login');
      expect(data['sources'], [record(path, source)]);
    },
  );

  test('refuses missing, empty, non-Dart and miscased directories', () async {
    await review(['login'], expected: 2);
    final empty = Directory(p.join(root.path, 'lib', 'features', 'login'))
      ..createSync(recursive: true);
    await review(['login'], expected: 2);
    write('$directory/notes.txt', source);
    await review(['login'], expected: 2);
    empty.deleteSync(recursive: true);
    write('lib/features/Login/view.dart', source);
    await review(['login'], expected: 2);
  });

  test(
    'rejects traversal, ambiguous roots and substitutions in review mode',
    () async {
      write('$directory/view.dart', source);
      for (final args in [
        ['../features/login'],
        ['login', '--root', 'lib/../lib/features'],
        ['login', '--root', p.join(root.path, 'lib', 'features')],
        ['login', '--root', 'lib/Features'],
        ['login', '--root', 'lib/features', '--root=lib/features'],
        ['login', '--replace', 'class_name=PrivateMarker'],
      ]) {
        await review(args, expected: 2);
      }
    },
  );

  test(
    'refuses the entire review if one source is unsafe or malformed',
    () async {
      write('$directory/a.dart', source);
      for (final contents in [
        "const token = '$credential';",
        '  \n',
        'class {{existing}} {}',
      ]) {
        write('$directory/data/PrivateMarker.dart', contents);
        await review(['login'], expected: 2);
      }
      write(
        '$directory/data/PrivateMarker.dart',
        '',
      ).writeAsBytesSync([...utf8.encode(source), 0xff]);
      await review(['login'], expected: 2);
    },
  );

  test(
    'bounds total source bytes and source count across directories',
    () async {
      write('$directory/a.dart', source);
      final large = write('$directory/data/b.dart', source);
      final handle = large.openSync(mode: FileMode.append);
      try {
        handle.truncateSync(16 * 1024 * 1024);
      } finally {
        handle.closeSync();
      }
      await review(['login'], expected: 2);
      large.deleteSync();
      for (var i = 0; i < 128; i++) {
        write('$directory/data/file_$i.dart', source);
      }
      await review(['login'], expected: 2);
    },
  );

  test(
    'rejects linked parents, feature directories and nested sources',
    () async {
      final file = write('$directory/view.dart', source);
      final feature = file.parent;
      Link(p.join(root.path, 'alias')).createSync(feature.parent.path);
      await review(['login', '--root', 'alias'], expected: 2);
      Link(p.join(feature.parent.path, 'linked')).createSync(feature.path);
      await review(['linked'], expected: 2);
      final other = write('other/hidden.dart', source);
      final nested = Link(p.join(feature.path, 'data'))
        ..createSync(other.parent.path);
      await review(['login'], expected: 2);
      nested.deleteSync();
      Link(p.join(feature.path, 'alias.dart')).createSync(other.path);
      await review(['login'], expected: 2);
    },
    skip: Platform.isWindows
        ? 'Creating symbolic links may require privileges.'
        : false,
  );

  test('rejects ambiguous or unsafe multi-file extraction options', () async {
    write('$directory/view.dart', source);
    const options = ['login', '--replace', 'class_name=PrivateMarker'];
    const output = ['--output', 'templates/auth'];
    for (final args in [
      ['--output', directory],
      ['--output', '$directory/drafts'],
      ['--output', 'lib/features'],
      ['--output', '.devkit/profiles'],
      ['--output', 'templates/../elsewhere'],
      [...output, ...output],
      [...output, '--exclude', 'missing.dart'],
      [...output, '--exclude', 'view.dart'],
      [...output, '--exclude', 'view.dart', '--exclude', 'view.dart'],
      [...output, '--replace', 'name=PrivateMarker'],
      [...output, '--expect-plan', 'a' * 64],
      [...output, '--replace', 'class_name=other'],
    ]) {
      await review([...options, ...args, '--dry-run'], expected: 2);
    }
    for (final values in [
      ['invalid'],
      ['A' * 64],
      ['a' * 64, '--expect-plan', 'a' * 64],
    ]) {
      await review([
        ...options,
        ...output,
        '--expect-plan',
        ...values,
      ], expected: 2);
    }
    await review(['login', ...output, '--dry-run'], expected: 2);
    await review([
      '$directory/view.dart',
      'out.tmpl',
      ...output,
      '--replace',
      'class_name=PrivateMarker',
    ], expected: 2);
  });
}
