import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;

  setUp(() => root = Directory.systemTemp.createTempSync('devkit-imports-'));
  tearDown(() => root.deleteSync(recursive: true));

  File file(String relative) =>
      File(p.joinAll([root.path, ...relative.split('/')]));

  File write(String relative, String content) {
    final source = file(relative);
    source.parent.createSync(recursive: true);
    return source..writeAsStringSync(content);
  }

  Map<String, String?> snapshot() => {
    for (final item in root.listSync(recursive: true, followLinks: false))
      p.relative(item.path, from: root.path): item is File
          ? base64Encode(item.readAsBytesSync())
          : null,
  };

  Future<Map<String, dynamic>> run(List<String> command, int expected) async {
    final stdout = StringBuffer();
    final stderr = StringBuffer();
    final exit = await DevKitCli(stdout: stdout, stderr: stderr).run([
      '--project',
      root.path,
      '--json',
      '--offline',
      '--no-ai',
      ...command,
    ]);
    final result = jsonDecode(stdout.toString()) as Map<String, dynamic>;
    expect(stderr.toString(), isEmpty);
    expect(exit, expected, reason: result.toString());
    expect(result['exit_code'], expected);
    return result['data'] as Map<String, dynamic>;
  }

  const id = 'IMPORT-001';
  const definition = <String, Object?>{
    'id': id,
    'severity': 'error',
    'enforcement': 'deterministic',
    'scope': ['lib/**'],
    'exceptions': ['lib/exceptions/**'],
    'validator': 'forbidden_imports',
    'config': {
      'uris': ['dart:io', 'package:demo/private.dart'],
    },
  };
  const explain = ['rule', 'explain', id];
  const validate = ['rule', 'validate'];

  void configure([Map<String, Object?> rule = definition]) => write(
    'devkit.yaml',
    jsonEncode({
      'schema_version': 1,
      'profile': 'minimal',
      'rules': [rule],
    }),
  );

  List<Map> findings(Map<String, dynamic> data) =>
      (data['findings'] as List).cast<Map>();

  test(
    'reports only scoped exact import literals with their source lines',
    () async {
      configure();
      const allowed = '''
// import 'dart:io';
import 'package:demo/private.dart.other';
export 'dart:io';
const text = "import 'package:demo/private.dart';";
''';
      write('lib/allowed.dart', allowed);
      write('lib/conditional.dart', '''
// The default is portable.
import 'dart:async';
import 'dart:collection'
  if (dart.library.io) 'dart:io'
  if (dart.library.js_interop) 'package:demo/private.dart';
''');
      write('lib/direct.dart', "\nimport 'dart:io';\n");
      for (final path in [
        'lib/exceptions/ignored.dart',
        'test/outside.dart',
        'lib/notes.txt',
      ]) {
        write(path, "import 'dart:io';\n");
      }

      final before = snapshot();
      final report = await run(explain, 3);
      expect(report['rule'], definition);
      expect(report['evaluation'], 'failed');
      expect(
        findings(report)
            .map((item) => (item['status'], item['path'], item['line'])),
        unorderedEquals([
          ('failed', 'lib/conditional.dart', 4),
          ('failed', 'lib/conditional.dart', 5),
          ('failed', 'lib/direct.dart', 2),
        ]),
      );
      expect(findings(await run(validate, 3)), findings(report));
      expect(snapshot(), before);

      write('lib/conditional.dart', allowed);
      write('lib/direct.dart', allowed);
      final permitted = snapshot();
      expect((await run(explain, 0))['evaluation'], 'passed');
      await run(validate, 0);
      expect(snapshot(), permitted);
    },
  );

  test(
    'matches lexical URI prefixes once per direct or conditional literal',
    () async {
      final mixedRule = {
        ...definition,
        'config': {
          'uris': ['dart:io', 'package:demo/private/codec.dart'],
          'uri_prefixes': ['package:demo/', 'package:demo/private/'],
        },
      };
      configure(mixedRule);
      write('lib/conditional.dart', r'''
import 'package:demo_feature/portable.dart'
  if (dart.library.io) 'dart:io'
  if (dart.library.js_interop) 'package:demo/\u0070rivate/codec.dart';
import 'package:demo/public.dart';
import 'package:demo_other/public.dart';
import 'package:Demo/public.dart';
import 'package:demo%2Fprivate/codec.dart';
export 'package:demo/public.dart';
''');
      write(
        'lib/exceptions/ignored.dart',
        "import 'package:demo/private/codec.dart';\n",
      );
      write('test/outside.dart', "import 'package:demo/public.dart';\n");

      final before = snapshot();
      final report = await run(explain, 3);
      expect(report['rule'], mixedRule);
      expect(report['evaluation'], 'failed');
      expect(
        findings(report)
            .map((item) => (item['status'], item['path'], item['line'])),
        unorderedEquals([
          ('failed', 'lib/conditional.dart', 2),
          ('failed', 'lib/conditional.dart', 3),
          ('failed', 'lib/conditional.dart', 4),
        ]),
      );
      expect(findings(await run(validate, 3)), findings(report));
      expect(snapshot(), before);
    },
  );

  test(
    'rejects malformed URI selectors and unsupported validator options',
    () async {
      for (final config in <Map<String, Object?>>[
        {},
        {'uri_prefixes': null},
        {'uri_prefixes': 'package:demo/'},
        {'uri_prefixes': []},
        {
          'uri_prefixes': [1],
        },
        {
          'uri_prefixes': [''],
        },
        {
          'uri_prefixes': [' package:demo/'],
        },
        {
          'uri_prefixes': ['package:demo/\u0000private/'],
        },
        {
          'uri_prefixes': ['package:demo/', 'package:demo/'],
        },
        {
          'uris': [],
          'uri_prefixes': ['package:demo/'],
        },
        {
          'uris': ['dart:io'],
          'uri_prefixes': [],
        },
        {
          'uri_prefixes': ['package:demo/'],
          'unknown': true,
        },
      ]) {
        configure({...definition, 'config': config});
        final before = snapshot();
        await run(explain, 2);
        expect(snapshot(), before);
      }
    },
  );

  test(
    'keeps empty, malformed, and oversized source evidence pending',
    () async {
      configure();
      expect((await run(explain, 4))['evaluation'], 'pending');
      write('lib/invalid.dart', 'void broken( { /* unshared_body_marker */\n');
      write('lib/invalid_utf8.dart', '').writeAsBytesSync([0xff, 0xfe, 0x41]);
      final large = write('lib/oversized.dart', "import 'dart:io';\n");
      final handle = large.openSync(mode: FileMode.append);
      const oversized = 1024 * 1024 + 1;
      try {
        handle.truncateSync(oversized);
      } finally {
        handle.closeSync();
      }
      final report = await run(explain, 4);
      expect(report['evaluation'], 'pending');
      expect(
        findings(report).map((item) => (item['status'], item['path'])),
        unorderedEquals([
          ('pending', 'lib/invalid.dart'),
          ('pending', 'lib/invalid_utf8.dart'),
          ('pending', 'lib/oversized.dart'),
        ]),
      );
      expect(jsonEncode(report), isNot(contains('unshared_body_marker')));
      expect(large.lengthSync(), oversized);

      write('lib/blocked.dart', "import 'dart:io';\n");
      final mixed = await run(explain, 3);
      expect(mixed['evaluation'], 'failed');
      expect(
        findings(mixed).map((item) => item['status']),
        unorderedEquals(['failed', 'pending', 'pending', 'pending']),
      );
    },
  );

  test(
    'reports a linked Dart input as pending',
    () async {
      configure();
      final target = write('outside/blocked.dart', "import 'dart:io';\n");
      file('lib/linked.dart').parent.createSync();
      Link(file('lib/linked.dart').path).createSync(target.path);
      final before = snapshot();
      final report = await run(explain, 4);
      expect(report['evaluation'], 'pending');
      expect(
        findings(report).single,
        allOf(
          containsPair('status', 'pending'),
          containsPair('path', 'lib/linked.dart'),
        ),
      );
      expect(snapshot(), before);
    },
    skip: Platform.isWindows
        ? 'Creating symbolic links may require privileges.'
        : false,
  );

  test(
    'validates URI prefixes in installed profiles and managed rule versions',
    () async {
      await run(['init'], 0);
      const managedId = 'MANAGED-IMPORT';
      const version = '1.2.3';
      final profileRule = {
        ...definition,
        'config': {
          'uri_prefixes': ['package:demo/'],
        },
      };
      final managed = {
        ...definition,
        'id': managedId,
        'config': {
          'uris': ['dart:io'],
          'uri_prefixes': ['package:demo/private/'],
        },
      };
      final invalid = {
        ...definition,
        'config': {
          'uri_prefixes': ['package:demo/', 'package:demo/'],
        },
      };
      final profile = {'schema_version': 1, 'id': 'review', 'version': version};
      final manifest = {'schema_version': 1, 'version': version};
      const importProfile = ['profile', 'import', 'profile.yaml'];
      const addRule = ['rule', 'add', 'rule.yaml'];
      write(
        'profile.yaml',
        jsonEncode({
          ...profile,
          'rules': [invalid],
        }),
      );
      write('rule.yaml', jsonEncode({...manifest, 'rule': invalid}));
      final invalidBefore = snapshot();
      await run(importProfile, 2);
      await run(addRule, 2);
      expect(snapshot(), invalidBefore);
      write(
        'profile.yaml',
        jsonEncode({
          ...profile,
          'rules': [profileRule],
        }),
      );
      await run(importProfile, 0);
      write('rule.yaml', jsonEncode({...manifest, 'rule': managed}));
      await run(addRule, 0);
      write(
        'devkit.yaml',
        jsonEncode({
          'schema_version': 1,
          'profile': 'review',
          'profile_version': version,
          'rule_versions': {managedId: version},
        }),
      );
      write('lib/source.dart', '''
import 'package:demo/public.dart';
import 'package:demo/private/codec.dart';
import 'dart:io';
''');
      final before = snapshot();
      expect(
        (await run(['rule', 'inspect', managedId, version], 0))['rule'],
        managed,
      );
      expect(
        findings(await run(validate, 3))
            .map((item) => (item['id'], item['path'], item['line'])),
        unorderedEquals([
          (id, 'lib/source.dart', 1),
          (id, 'lib/source.dart', 2),
          (managedId, 'lib/source.dart', 2),
          (managedId, 'lib/source.dart', 3),
        ]),
      );
      expect(snapshot(), before);
    },
  );
}
