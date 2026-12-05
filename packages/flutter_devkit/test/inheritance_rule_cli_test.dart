import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;
  setUp(
    () => root = Directory.systemTemp.createTempSync('devkit-inheritance-'),
  );
  tearDown(() => root.deleteSync(recursive: true));

  File write(String relative, String content) =>
      File(p.joinAll([root.path, ...relative.split('/')]))
        ..createSync(recursive: true)
        ..writeAsStringSync(content);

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
    final report = jsonDecode(stdout.toString()) as Map<String, dynamic>;
    expect(stderr.toString(), isEmpty);
    expect(exit, expected, reason: report.toString());
    expect(report['exit_code'], expected);
    return report['data'] as Map<String, dynamic>;
  }

  const id = 'INHERITANCE-001';
  const rule = <String, Object?>{
    'id': id,
    'severity': 'error',
    'enforcement': 'deterministic',
    'validator': 'forbidden_inheritance',
    'exceptions': ['lib/exceptions/**'],
    'config': {
      'types': ['Blocked', 'legacy.Blocked'],
    },
  };
  const explain = ['rule', 'explain', id];
  const validate = ['rule', 'validate'];

  void configure([Map<String, Object?> definition = rule]) => write(
    'devkit.yaml',
    jsonEncode({
      'schema_version': 1,
      'profile': 'minimal',
      'rules': [definition],
    }),
  );

  List<Map> findings(Map<String, dynamic> report) =>
      (report['findings'] as List).cast<Map>();

  test('finds only direct forbidden names in inheritance clauses', () async {
    configure();
    const allowed = '''
// class Commented extends Blocked {}
@Blocked()
class Allowed<T extends Blocked> extends Safe<Blocked> {
  Blocked identity(Blocked value) => value;
}
class CaseDiffers extends blocked {}
class PrefixDiffers extends safe.Blocked {}
class NameDiffers extends legacy.Other {}
class LongerName extends BlockedMore {}
typedef TypeAlias = Blocked;
extension Members on Blocked {}
''';
    write('lib/feature/allowed.dart', allowed);
    write('lib/feature/declarations.dart', '''
class Derived
    extends Blocked<int>
    with legacy.Blocked
    implements Blocked<String>, Safe<Blocked> {}
class Applied = Blocked<int> with legacy.Blocked implements Blocked;
mixin Behavior on Blocked<int>, legacy.Blocked implements Blocked {}
enum Choice with Blocked implements legacy.Blocked { first }
extension type Wrapped(int value) implements legacy.Blocked {}
class Descendant extends Derived {}
''');
    for (final path in ['lib/exceptions/ignored.dart', 'test/outside.dart']) {
      write(path, 'class Ignored extends Blocked {}');
    }

    final before = snapshot();
    final report = await run(explain, 3);
    expect(report['rule'], rule);
    expect(report['evaluation'], 'failed');
    final actual = findings(report);
    expect(actual.every((item) => item['status'] == 'failed'), isTrue);
    expect(actual.map((item) => item['path']).toSet(), {
      'lib/feature/declarations.dart',
    });
    expect(
      actual.map((item) => (item['line'], item['evidence'])),
      unorderedEquals([
        (2, 'Forbidden Dart inheritance reference in extends.'),
        (3, 'Forbidden Dart inheritance reference in with.'),
        (4, 'Forbidden Dart inheritance reference in implements.'),
        (5, 'Forbidden Dart inheritance reference in extends.'),
        (5, 'Forbidden Dart inheritance reference in with.'),
        (5, 'Forbidden Dart inheritance reference in implements.'),
        (6, 'Forbidden Dart inheritance reference in on.'),
        (6, 'Forbidden Dart inheritance reference in on.'),
        (6, 'Forbidden Dart inheritance reference in implements.'),
        (7, 'Forbidden Dart inheritance reference in with.'),
        (7, 'Forbidden Dart inheritance reference in implements.'),
        (8, 'Forbidden Dart inheritance reference in implements.'),
      ]),
    );
    expect(findings(await run(validate, 3)), actual);
    expect(snapshot(), before);

    write('lib/feature/declarations.dart', allowed);
    expect((await run(explain, 0))['evaluation'], 'passed');
  });

  test(
    'keeps qualified and unqualified selectors separate in explicit scope',
    () async {
      configure({
        ...rule,
        'scope': ['test/**'],
        'config': {
          'types': ['legacy.Blocked'],
        },
      });
      write(
        'lib/feature/outside.dart',
        'class Outside extends legacy.Blocked {}',
      );
      write('test/scoped.dart', '''
class Unqualified extends Blocked {}
class DifferentPrefix extends other.Blocked {}
class Qualified extends legacy.Blocked<int> {}
''');

      final violation = findings(await run(explain, 3)).single;
      expect(violation['path'], 'test/scoped.dart');
      expect(violation['line'], 3);
    },
  );

  test(
    'rejects malformed, empty and duplicated inheritance type selectors',
    () async {
      for (final config in <Map<String, Object?>>[
        {},
        {'types': 'Blocked'},
        {'types': []},
        {
          'types': [1],
        },
        {
          'types': [''],
        },
        {
          'types': ['Blocked', 'Blocked'],
        },
        {
          'types': [' Blocked'],
        },
        {
          'types': ['Blocked\n'],
        },
        {
          'types': ['1Blocked'],
        },
        {
          'types': ['legacy.Blocked.Extra'],
        },
        {
          'types': ['legacy..Blocked'],
        },
        {
          'types': ['Blocked<T>'],
        },
        {
          'types': ['Blocked?'],
        },
        {
          'types': ['Blocked'],
          'unknown': true,
        },
      ]) {
        configure({...rule, 'config': config});
        final before = snapshot();
        await run(explain, 2);
        expect(snapshot(), before);
      }
    },
  );

  test(
    'reports incomplete source evidence alongside known inheritance failures',
    () async {
      configure();
      expect((await run(explain, 4))['evaluation'], 'pending');
      const malformedPath = 'lib/feature/broken.dart';
      final malformed = write(
        malformedPath,
        'void broken( { /* hidden_source_text */\n',
      );
      const invalidPath = 'lib/feature/invalid.dart';
      write(invalidPath, '').writeAsBytesSync([0xff, 0xfe, 0x41]);
      const oversizedPath = 'lib/feature/oversized.dart';
      final oversized = write(
        oversizedPath,
        'class Denied extends Blocked {}\n',
      );
      final handle = oversized.openSync(mode: FileMode.append);
      try {
        handle.truncateSync(1024 * 1024 + 1);
      } finally {
        handle.closeSync();
      }
      final pending = await run(explain, 4);
      expect(pending['evaluation'], 'pending');
      expect(
        findings(pending).map((item) => (item['path'], item['status'])),
        unorderedEquals([
          (malformedPath, 'pending'),
          (invalidPath, 'pending'),
          (oversizedPath, 'pending'),
        ]),
      );
      expect(jsonEncode(pending), isNot(contains('hidden_source_text')));

      malformed.writeAsStringSync(
        'class Denied extends Blocked {}\nvoid broken( {\n',
      );
      final before = snapshot();
      final mixed = await run(explain, 3);
      expect(mixed['evaluation'], 'failed');
      expect(
        findings(mixed).map((item) => (item['path'], item['status'])),
        unorderedEquals([
          (malformedPath, 'failed'),
          (malformedPath, 'pending'),
          (invalidPath, 'pending'),
          (oversizedPath, 'pending'),
        ]),
      );
      expect(snapshot(), before);
    },
  );

  test(
    'applies the same type selectors to profile and managed rules',
    () async {
      await run(['init'], 0);
      const version = '1.2.3';
      const managedId = 'INHERITANCE-MANAGED';
      final managed = {...rule, 'id': managedId};
      final profileRule = {
        ...rule,
        'config': {
          'types': ['legacy.Blocked'],
        },
      };
      final invalid = {
        ...rule,
        'config': {
          'types': ['Blocked', 'Blocked'],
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
      final before = snapshot();
      await run(importProfile, 2);
      await run(addRule, 2);
      expect(snapshot(), before);

      write(
        'profile.yaml',
        jsonEncode({
          ...profile,
          'rules': [profileRule],
        }),
      );
      write('rule.yaml', jsonEncode({...manifest, 'rule': managed}));
      await run(importProfile, 0);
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
      write('lib/feature/source.dart', '''
class A extends legacy.Blocked {}
class B extends Blocked {}
''');

      final selected = snapshot();
      expect(
        (await run(['rule', 'inspect', managedId, version], 0))['rule'],
        managed,
      );
      expect(
        findings(await run(validate, 3))
            .map((item) => (item['id'], item['line'])),
        unorderedEquals([(id, 1), (managedId, 1), (managedId, 2)]),
      );
      expect(snapshot(), selected);
    },
  );
}
