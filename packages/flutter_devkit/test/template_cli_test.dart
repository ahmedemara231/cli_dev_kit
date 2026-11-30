import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;

  setUp(() => root = Directory.systemTemp.createTempSync('devkit-template-'));
  tearDown(() => root.deleteSync(recursive: true));

  File write(String relative, String content) {
    final file = File(p.joinAll([root.path, ...relative.split('/')]));
    file.parent.createSync(recursive: true);
    return file..writeAsStringSync(content);
  }

  Map<String, String> snapshot() => {
    for (final entry in root.listSync(recursive: true, followLinks: false))
      p.relative(entry.path, from: root.path): switch (entry) {
        File() => base64Encode(entry.readAsBytesSync()),
        Directory() => 'directory',
        Link() => entry.targetSync(),
        _ => throw StateError('Unexpected fixture entry type.'),
      },
  };

  Future<Map<String, dynamic>> run(List<String> command, int expected) async {
    final output = StringBuffer();
    final errors = StringBuffer();
    final code = await DevKitCli(stdout: output, stderr: errors).run([
      '--project',
      root.path,
      '--json',
      '--offline',
      '--no-ai',
      ...command,
    ]);
    final result = jsonDecode(output.toString()) as Map<String, dynamic>;
    expect(errors.toString(), isEmpty);
    expect(code, expected, reason: result.toString());
    expect(result['exit_code'], expected);
    return result;
  }

  test(
    'lists an empty effective template catalog and validates usage',
    () async {
      await run(['init'], 0);
      final before = snapshot();

      final result = await run(['template', 'list'], 0);
      expect(result['data'], {
        'scope': 'effective_custom_generators',
        'templates': [],
      });
      await run(['template'], 2);
      await run(['template', 'list', 'extra'], 2);
      expect(snapshot(), before);
    },
  );

  test(
    'lists effective profile and project template sources in ID order',
    () async {
      await run(['init'], 0);
      write('profile.yaml', '''
schema_version: 1
id: review
version: 1.0.0
generators:
  zeta: {content: inherited_body_marker, output: lib, naming: '{{name}}.dart'}
  middle: {content: replaced_body_marker, output: lib, naming: '{{name}}.dart'}
''');
      await run(['profile', 'import', 'profile.yaml'], 0);
      write('devkit.yaml', '''
schema_version: 1
profile: review
profile_version: 1.0.0
generators:
  middle: {template: templates/body, output: lib, naming: '{{name}}.dart'}
  alpha: {content: project_body_marker, output: lib, naming: '{{name}}.dart'}
''');
      write('templates/body', '').writeAsBytesSync([0xff, 0xfe, 0x00]);
      final before = snapshot();

      final result = await run(['template', 'list'], 0);
      expect(result['data'], {
        'scope': 'effective_custom_generators',
        'templates': [
          {'generator': 'alpha', 'source': 'inline', 'status': 'configured'},
          {
            'generator': 'middle',
            'source': 'file',
            'status': 'resolved',
            'path': 'templates/body',
          },
          {'generator': 'zeta', 'source': 'inline', 'status': 'configured'},
        ],
      });
      expect(jsonEncode(result), isNot(contains('_body_marker')));
      expect(snapshot(), before);
    },
  );

  test(
    'reports missing, unsafe, and non-file configured template paths',
    () async {
      write('devkit.yaml', '''
schema_version: 1
profile: minimal
generators:
  missing: {template: templates/missing, output: lib, naming: '{{name}}.dart'}
  escape: {template: ../outside_scope_marker, output: lib, naming: '{{name}}.dart'}
  directory: {template: templates/folder, output: lib, naming: '{{name}}.dart'}
  alias: {template: templates/alias, output: lib, naming: '{{name}}.dart'}
''');
      write('templates/Alias', 'unreported_alias_body_marker');
      Directory(p.join(root.path, 'templates', 'folder')).createSync();
      final before = snapshot();

      final result = await run(['template', 'list'], 4);
      expect(result['data'], {
        'scope': 'effective_custom_generators',
        'templates': [
          {
            'generator': 'alias',
            'source': 'file',
            'status': 'missing',
            'path': 'templates/alias',
          },
          {
            'generator': 'directory',
            'source': 'file',
            'status': 'invalid_record',
            'path': 'templates/folder',
          },
          {'generator': 'escape', 'source': 'file', 'status': 'invalid_scope'},
          {
            'generator': 'missing',
            'source': 'file',
            'status': 'missing',
            'path': 'templates/missing',
          },
        ],
      });
      final rendered = jsonEncode(result);
      expect(rendered, isNot(contains('outside_scope_marker')));
      expect(rendered, isNot(contains('_body_marker')));
      expect(snapshot(), before);
    },
  );
}
