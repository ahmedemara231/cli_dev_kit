import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;

  const entrypoint = 'lib/generated/copy.dart';
  const generated = '''
abstract class Copy {
  String get heading;
  String greeting(String name);
  String total(int count);
  String get outside;
  String get unused;
}
''';

  File write(String path, String text) {
    final file = File(p.joinAll([root.path, ...path.split('/')]));
    file.parent.createSync(recursive: true);
    return file..writeAsStringSync(text);
  }

  Future<Map<String, dynamic>> runCli(
    List<String> arguments,
    int expected, {
    String? privateText,
    String? messageContains,
  }) async {
    final output = StringBuffer();
    final errors = StringBuffer();
    final code = await DevKitCli(stdout: output, stderr: errors).run([
      '--project',
      root.path,
      '--json',
      '--offline',
      '--no-ai',
      ...arguments,
    ]);
    expect(code, expected, reason: '$output\n$errors');
    if (privateText != null) {
      expect(output.toString(), isNot(contains(privateText)));
      expect(errors.toString(), isNot(contains(privateText)));
    }
    final result = jsonDecode(output.toString()) as Map<String, dynamic>;
    if (messageContains != null) {
      expect(result['message'], contains(messageContains));
    }
    return (result['data'] as Map<String, dynamic>?) ?? result;
  }

  Future<Map<String, dynamic>> run(
    List<String> scope,
    int expected, {
    String command = 'unused',
  }) => runCli([
    'l10n',
    command,
    for (final path in scope) ...['--path', path],
  ], expected);

  setUp(() {
    root = Directory.systemTemp.createTempSync('devkit l10n usage ');
    write('pubspec.yaml', 'name: usage_fixture\n');
    write('l10n.yaml', '''
arb-dir: lib/words
template-arb-file: words_en.arb
output-dir: lib/generated
output-localization-file: copy.dart
output-class: Copy
''');
    write(
      'lib/words/words_en.arb',
      jsonEncode({
        'heading': 'Private heading',
        'greeting': 'Private greeting {name}',
        'total': 'Private total {count}',
        'outside': 'Private outside',
        'unused': 'Private unused',
      }),
    );
    write(entrypoint, generated);
  });

  tearDown(() => root.deleteSync(recursive: true));

  test(
    'counts exact getter, invocation and tear-off within selected paths',
    () async {
      write('lib/greeting.dart', '''
import 'generated/copy.dart' as l10n;
String screen(l10n.Copy strings) => strings.greeting(strings.heading);
''');
      write('lib/details.dart', '''
import 'generated/copy.dart';
String Function(int) formatter(Copy strings) => strings.total;
class Unrelated {
  String get unused => 'Private implementation';
}
/// An example of [Copy.outside].
String unrelated(Unrelated strings) => strings.unused + '.outside';
''');
      write('lib/unselected.dart', '''
import 'generated/copy.dart';
String useOutside(Copy strings) => strings.outside;
''');
      Map<String, String> snapshot() => {
        for (final entity in root.listSync(recursive: true).whereType<File>())
          entity.path: base64Encode(entity.readAsBytesSync()),
      };
      final before = snapshot();

      final report = await run(['lib/greeting.dart', 'lib/details.dart'], 0);
      expect(report['scope'], ['lib/details.dart', 'lib/greeting.dart']);
      expect(report['generated'], {
        'class': 'Copy',
        'path': entrypoint,
        'status': 'matched',
        'accessor_count': 5,
      });
      expect(report['used_keys'], ['greeting', 'heading', 'total']);
      expect(report['unused_candidates'], ['outside', 'unused']);
      expect(report['unused_candidate_count'], 2);
      expect(report['gaps'], isEmpty);
      expect(report['references'], [
        {'key': 'greeting', 'path': 'lib/greeting.dart', 'line': 2},
        {'key': 'heading', 'path': 'lib/greeting.dart', 'line': 2},
        {'key': 'total', 'path': 'lib/details.dart', 'line': 2},
      ]);
      expect(jsonEncode(report), isNot(contains('Private')));
      expect(await run(['lib/details.dart', 'lib/greeting.dart'], 0), report);
      expect(snapshot(), before);
    },
  );

  test(
    'withholds candidates when dynamic access can use a known key',
    () async {
      write('lib/app.dart', '''
import 'generated/copy.dart';
String use(Copy strings) => strings.heading;
String dynamicUse(dynamic strings) => strings.unused;
String dynamicCall(dynamic strings) => strings.greeting('name');
''');
      final report = await run(['lib/app.dart'], 4);
      expect(report['used_keys'], ['heading']);
      expect(report['unused_candidates'], isEmpty);
      expect(report['unused_candidate_count'], isNull);
      expect(report['gaps'], [
        {'kind': 'unresolved_accessor_usage', 'path': 'lib/app.dart'},
      ]);
    },
  );

  test('withholds candidates for direct subclass overrides', () async {
    write('lib/app.dart', '''
import 'generated/copy.dart';
abstract class Variation extends Copy {
  @override
  String get unused => 'A subclass owns this implementation';
}
String use(Variation strings) => strings.unused;
''');
    final report = await run(['lib/app.dart'], 4);
    expect(report['used_keys'], isEmpty);
    expect(report['unused_candidates'], isEmpty);
    expect(report['gaps'], [
      {'kind': 'unresolved_accessor_usage', 'path': 'lib/app.dart'},
    ]);
  });

  test('reports stale, missing and generated input gaps', () async {
    write('lib/app.dart', 'void main() {}\n');
    final entry = write(
      entrypoint,
      generated.replaceFirst('get unused', 'get old'),
    );
    final stale = await run(['lib/app.dart'], 4);
    expect(stale['gaps'], [
      {
        'kind': 'generated_accessors_do_not_match_template',
        'path': entrypoint,
        'missing_count': 1,
        'missing_keys': ['unused'],
        'unexpected_count': 1,
        'unexpected_keys': ['old'],
      },
    ]);
    expect(stale['unused_candidates'], isEmpty);

    entry.deleteSync();
    final missing = await run(['lib/app.dart'], 4);
    expect(missing['gaps'], [
      {'kind': 'dart_source_missing', 'path': entrypoint},
    ]);
    expect(missing['unused_candidates'], isEmpty);

    write(entrypoint, generated);
    final excluded = await run([entrypoint, 'lib/app.dart'], 4);
    expect(excluded['gaps'], [
      {'kind': 'generated_source_excluded', 'path': entrypoint},
    ]);
    expect(excluded['unused_candidates'], isEmpty);
  });

  test(
    'requires safe explicit files and reports selected analysis gaps',
    () async {
      await run([], 2);
      await run(['../app.dart'], 2);
      await run(['lib/app.dart', 'lib/APP.dart'], 2);
      write('lib/broken.dart', 'String broken() => missing;\n');
      final report = await run(['lib/broken.dart', 'lib/absent.dart'], 4);
      expect(report['gaps'], [
        {'kind': 'dart_source_missing', 'path': 'lib/absent.dart'},
        {
          'kind': 'dart_analysis_errors',
          'path': 'lib/broken.dart',
          'codes': ['undefined_unqualified_name_read'],
        },
      ]);
      expect(report['unused_candidate_count'], isNull);
    },
  );

  test('honors explicit paths and refuses an escaping Dart import', () async {
    write(
      'analysis_options.yaml',
      'analyzer:\n  exclude: [lib/excluded.dart]\n',
    );
    write('lib/excluded.dart', '''
import 'generated/copy.dart';
String use(Copy strings) => strings.outside;
''');
    write('lib/escape.dart', "import '../../outside.dart';\n");
    final report = await run(['lib/excluded.dart', 'lib/escape.dart'], 4);
    expect(report['gaps'], [
      {
        'kind': 'dart_directive_outside_supported_scope',
        'path': 'lib/escape.dart',
      },
    ]);
    expect(report['used_keys'], ['outside']);
    expect(report['unused_candidates'], isEmpty);
  });

  group('hardcoded Flutter strings', () {
    const draft = 'drafts/welcome.json';
    const catalog = 'lib/words/words_en.arb';
    const invocation = 'lib/extract.dart';
    const selectWelcome = [
      'l10n',
      'extract',
      'welcome',
      draft,
      '--path',
      invocation,
      '--line',
      '2',
      '--column',
      '33',
    ];

    Future<Map<String, dynamic>> hardcoded(List<String> scope, int expected) =>
        run(scope, expected, command: 'hardcoded');

    Map<String, String> snapshot() => {
      for (final file in root.listSync(recursive: true).whereType<File>())
        p.relative(file.path, from: root.path).replaceAll(p.separator, '/'):
            base64Encode(file.readAsBytesSync()),
    };

    setUp(() {
      write(
        '.dart_tool/package_config.json',
        jsonEncode({
          'configVersion': 2,
          'packages': [
            {
              'name': 'usage_fixture',
              'rootUri': '../',
              'packageUri': 'lib/',
              'languageVersion': '3.3',
            },
            {
              'name': 'flutter',
              'rootUri': '../flutter_fixture/',
              'packageUri': 'lib/',
              'languageVersion': '3.3',
            },
          ],
        }),
      );
      write('flutter_fixture/lib/material.dart', '''
export 'src/material/input_decorator.dart';
export 'src/material/tooltip.dart';
export 'src/painting/text_span.dart';
export 'src/widgets/text.dart';
''');
      write('flutter_fixture/lib/src/widgets/text.dart', '''
import '../painting/text_span.dart';
class Text {
  const Text(String data, {String? debugLabel});
  const Text.rich(TextSpan span);
}
''');
      write(
        'flutter_fixture/lib/src/painting/text_span.dart',
        'class TextSpan { const TextSpan({String? text}); }\n',
      );
      write(
        'flutter_fixture/lib/src/material/tooltip.dart',
        'class Tooltip { const Tooltip({String? message}); }\n',
      );
      write('flutter_fixture/lib/src/material/input_decorator.dart', '''
class InputDecoration {
  const InputDecoration({String? labelText, String? debugLabel});
}
''');
    });

    test(
      'uses resolved Flutter arguments and reports only locations',
      () async {
        const app = 'lib/screens.dart';
        const decoration = 'lib/decoration.dart';
        const screens = r'''
import 'package:flutter/material.dart' as ui;
import 'package:flutter/other.dart' as other;
class Text { const Text(String data); }
List<Object> widgets(String person) => [
  ui.Text('Private headline'),
  ui.Text('Private welcome $person'),
  ui.Text.rich(const ui.TextSpan(text: 'Private nested span')),
  ui.Tooltip(message: 'Private tip'),
  ui.Text(person, debugLabel: 'Private unsupported argument'),
  ui.Text('$person'),
  ui.Text(' '),
  Text('Private local lookalike'),
  other.Text('Private library lookalike'),
];
''';
        const labels = r'''
import 'package:flutter/material.dart';
const field = InputDecoration(
  labelText: 'Private field label',
  debugLabel: 'Private unsupported decoration',
);
''';
        write(app, screens);
        write(decoration, labels);
        write(
          'flutter_fixture/lib/other.dart',
          'class Text { const Text(String data); }\n',
        );
        write('lib/unselected.dart', '''
import 'package:flutter/material.dart';
const unselected = Text('Private unselected heading');
''');
        final before = snapshot();

        final report = await hardcoded([app, decoration], 4);
        expect(report['status'], 'review_required');
        expect(report['scope'], [decoration, app]);
        expect(report['gaps'], isEmpty);
        expect(report['candidate_count'], 5);
        expect(report['candidates'], [
          {
            'path': decoration,
            'line': 3,
            'column': 14,
            'widget': 'InputDecoration',
            'argument': 'labelText',
          },
          {
            'path': app,
            'line': 5,
            'column': 11,
            'widget': 'Text',
            'argument': 'data',
          },
          {
            'path': app,
            'line': 6,
            'column': 11,
            'widget': 'Text',
            'argument': 'data',
          },
          {
            'path': app,
            'line': 7,
            'column': 40,
            'widget': 'TextSpan',
            'argument': 'text',
          },
          {
            'path': app,
            'line': 8,
            'column': 23,
            'widget': 'Tooltip',
            'argument': 'message',
          },
        ]);
        expect(jsonEncode(report), isNot(contains('Private')));
        expect(await hardcoded([decoration, app], 4), report);
        expect(snapshot(), before);
      },
    );

    test('checks exact selectors and records unresolved scope', () async {
      await hardcoded([], 2);
      await hardcoded(['../escape.dart'], 2);
      await hardcoded(['lib/app.txt'], 2);
      await hardcoded(['lib/app.dart', 'lib/App.dart'], 2);

      const cleanPath = 'lib/clean.dart';
      write(cleanPath, r'''
import 'package:flutter/material.dart';
Text read(String localized) => Text(localized);
''');
      final clean = await hardcoded([cleanPath], 0);
      expect(clean['status'], 'passed');
      expect(clean['candidate_count'], 0);
      expect(clean['candidates'], isEmpty);
      expect(clean['gaps'], isEmpty);

      const resolvedPath = 'lib/resolved.dart';
      const brokenPath = 'lib/broken.dart';
      const missingPath = 'lib/absent.dart';
      write(resolvedPath, '''
import 'package:flutter/material.dart';
const known = Text('Private known text');
''');
      write(brokenPath, 'String broken() => privateMissingName;\n');
      final partial = await hardcoded([
        resolvedPath,
        brokenPath,
        missingPath,
      ], 4);
      expect(partial['candidate_count'], 1);
      expect(partial['candidates'], [
        {
          'path': resolvedPath,
          'line': 2,
          'column': 20,
          'widget': 'Text',
          'argument': 'data',
        },
      ]);
      expect(
        partial['gaps'],
        unorderedEquals([
          {'kind': 'dart_source_missing', 'path': missingPath},
          {
            'kind': 'dart_analysis_errors',
            'path': brokenPath,
            'codes': ['undefined_unqualified_name_read'],
          },
        ]),
      );
      expect(jsonEncode(partial), isNot(contains('Private')));
      expect(jsonEncode(partial), isNot(contains('privateMissingName')));
    });

    test('bounds location evidence and retains the observed count', () async {
      final source = StringBuffer('''
import 'package:flutter/material.dart';
const widgets = [
''');
      for (var i = 0; i < 130; i++) {
        source.writeln("  Text('Private repeated $i'),");
      }
      source.writeln('];');
      const path = 'lib/many.dart';
      write(path, source.toString());
      final report = await hardcoded([path], 4);
      expect(report['candidate_count'], 130);
      expect(report['candidates_omitted'], 2);
      final candidates = (report['candidates'] as List).cast<Map>();
      expect(candidates, hasLength(128));
      expect(candidates.first['line'], 3);
      expect(candidates.last['line'], 130);
      expect(report['gaps'], isEmpty);
      expect(jsonEncode(report), isNot(contains('Private')));
    });

    test('extracts a reviewed String placeholder into an add draft', () async {
      await runCli(['init'], 0);
      final source = write(invocation, r'''
import 'package:flutter/material.dart';
Text build(String name) => Text('Private welcome $name');
''');
      final output = File(p.join(root.path, 'drafts', 'welcome.json'));
      final before = snapshot();

      final preview = await runCli(
        [...selectWelcome, '--dry-run'],
        0,
        privateText: 'Private welcome',
      );
      expect(preview['status'], 'proposed');
      expect(preview['dry_run'], isTrue);
      expect(preview['key'], 'welcome');
      expect(preview['path'], invocation);
      expect(preview['output'], draft);
      expect(preview['placeholders'], ['name']);
      expect(
        preview['source_sha256'],
        sha256.convert(source.readAsBytesSync()).toString(),
      );
      final digest = preview['plan_sha256'] as String;
      expect(digest, matches(r'^[0-9a-f]{64}$'));
      await runCli(selectWelcome, 7, privateText: 'Private welcome');
      expect(snapshot(), before);

      final applied = await runCli(
        [...selectWelcome, '--expect-plan', digest],
        0,
        privateText: 'Private welcome',
      );
      expect(applied['status'], 'created');
      expect(applied['dry_run'], isFalse);
      expect(applied['plan_sha256'], digest);
      final bytes = output.readAsBytesSync();
      expect(preview['candidate_sha256'], sha256.convert(bytes).toString());
      expect(applied['candidate_sha256'], preview['candidate_sha256']);
      expect(jsonDecode(utf8.decode(bytes)), {
        'welcome': 'Private welcome {name}',
        '@welcome': {
          'placeholders': {
            'name': {'type': 'String'},
          },
        },
      });
      final after = snapshot();
      final transactionId = applied['transaction_id'] as String;
      final transactionDirectory = '.devkit/transactions/$transactionId/';
      expect(
        Map.of(after)
          ..removeWhere((path, _) => path.startsWith(transactionDirectory)),
        {...before, draft: base64Encode(bytes)},
      );
      final transaction = await runCli(
        ['transaction', 'inspect', transactionId],
        0,
        privateText: 'Private welcome',
      );
      expect(transaction['status'], 'complete');
      expect(
        (transaction['paths'] as List).single,
        allOf(
          containsPair('path', draft),
          containsPair('recorded_created', true),
          containsPair('expected_sha256', preview['candidate_sha256']),
          containsPair('status', 'matches'),
        ),
      );

      final add = await runCli(
        ['l10n', 'add', 'welcome', draft, '--dry-run'],
        0,
        privateText: 'Private welcome',
      );
      expect(add['status'], 'proposed');
      expect(add['path'], catalog);
      expect(add['candidate_sha256'], preview['candidate_sha256']);
      expect(snapshot(), after);
    });

    test(
      'extracts literal ICU-like braces only with configured escaping',
      () async {
        await runCli(['init'], 0);
        write(invocation, r'''
import 'package:flutter/material.dart';
Text build(String name) => Text("Private it's 📦'{" "count, plural, other {boxes}}" " '$name'!");
''');
        final observed = await hardcoded([invocation], 4);
        expect(observed['candidate_count'], 1);
        expect(jsonEncode(observed), isNot(contains('Private')));
        final before = snapshot();
        await runCli(
          [...selectWelcome, '--dry-run'],
          2,
          privateText: 'Private',
          messageContains: 'Literal braces',
        );
        expect(snapshot(), before);
        expect(await hardcoded([invocation], 4), observed);

        File(p.join(root.path, 'l10n.yaml'))
            .writeAsStringSync('use-escaping: true\n', mode: FileMode.append);
        final configured = snapshot();
        final preview = await runCli(
          [...selectWelcome, '--dry-run'],
          0,
          privateText: 'Private',
        );
        expect(preview['status'], 'proposed');
        expect(preview['placeholders'], ['name']);
        expect(snapshot(), configured);
        final plan = preview['plan_sha256'] as String;
        final applied = await runCli(
          [...selectWelcome, '--expect-plan', plan],
          0,
          privateText: 'Private',
        );
        expect(applied['status'], 'created');
        final output = File(p.join(root.path, 'drafts', 'welcome.json'));
        final bytes = output.readAsBytesSync();
        expect(sha256.convert(bytes).toString(), preview['candidate_sha256']);
        expect(jsonDecode(utf8.decode(bytes)), {
          'welcome':
              "Private it''s '📦''{count, plural, other {boxes}} '''{name}''!",
          '@welcome': {
            'placeholders': {
              'name': {'type': 'String'},
            },
          },
        });
        final after = snapshot();
        expect(after[invocation], configured[invocation]);
        expect(after[catalog], configured[catalog]);
        final add = await runCli(
          ['l10n', 'add', 'welcome', draft, '--dry-run'],
          0,
          privateText: 'Private',
        );
        expect(add['status'], 'proposed');
        expect(add['candidate_sha256'], preview['candidate_sha256']);
        expect(snapshot(), after);
      },
    );

    test('refuses a leading apostrophe adjacent to a literal brace', () async {
      await runCli(['init'], 0);
      File(p.join(root.path, 'l10n.yaml'))
          .writeAsStringSync('use-escaping: true\n', mode: FileMode.append);
      write(invocation, r'''
import 'package:flutter/material.dart';
Text build(String name) => Text("'" "{Private} $name");
''');
      final before = snapshot();
      await runCli(
        [...selectWelcome, '--dry-run'],
        2,
        privateText: 'Private',
        messageContains: 'ambiguous escaped quote and brace sequence',
      );
      expect(snapshot(), before);
    });

    test('includes required ARB attributes for a plain literal', () async {
      await runCli(['init'], 0);
      File(p.join(root.path, 'l10n.yaml')).writeAsStringSync(
        'required-resource-attributes: true\n',
        mode: FileMode.append,
      );
      write(catalog, '{"heading":"Existing title","@heading":{}}\n');
      write(invocation, '''
import 'package:flutter/material.dart';
const label = Text('Private plain label');
''');
      final arguments = [...selectWelcome]..last = '20';
      final preview = await runCli(
        [...arguments, '--dry-run'],
        0,
        privateText: 'Private plain label',
      );
      expect(preview['placeholders'], isEmpty);
      await runCli(
        [...arguments, '--expect-plan', preview['plan_sha256'] as String],
        0,
        privateText: 'Private plain label',
      );
      final result = jsonDecode(
        File(p.join(root.path, 'drafts', 'welcome.json')).readAsStringSync(),
      ) as Map;
      expect(result, containsPair('welcome', 'Private plain label'));
      expect(result, containsPair('@welcome', isA<Map>()));
    });

    test(
      'refuses a stale extraction and protected or occupied drafts',
      () async {
        await runCli(['init'], 0);
        const code = r'''
import 'package:flutter/material.dart';
Text build(String name) => Text('Private welcome $name');
''';
        final source = write(invocation, code);
        final preview = await runCli(
          [...selectWelcome, '--dry-run'],
          0,
          privateText: 'Private welcome',
        );
        final apply = [
          ...selectWelcome,
          '--expect-plan',
          preview['plan_sha256'] as String,
        ];
        source.writeAsStringSync('$code\n');
        final stale = snapshot();
        await runCli(apply, 2, privateText: 'Private welcome');
        expect(snapshot(), stale);

        source.writeAsStringSync(code);
        final config = File(p.join(root.path, 'devkit.yaml'));
        final originalConfig = config.readAsStringSync();
        config.writeAsStringSync(
          originalConfig.replaceFirst(
            'protected_paths: []',
            'protected_paths: [drafts]',
          ),
        );
        final protected = snapshot();
        await runCli(
          apply,
          2,
          privateText: 'Private welcome',
          messageContains: 'protected path',
        );
        expect(snapshot(), protected);

        config.writeAsStringSync(originalConfig);
        write(draft, '{"existing":"Keep this draft"}\n');
        final occupied = snapshot();
        await runCli(
          apply,
          2,
          privateText: 'Private welcome',
          messageContains: 'already exists',
        );
        expect(snapshot(), occupied);
      },
    );

    test('refuses extraction from dynamic or computed placeholders', () async {
      await runCli(['init'], 0);
      const candidates = [
        (2, 34, r"Text build(dynamic name) => Text('Private welcome $name');"),
        (
          2,
          33,
          r"Text build(String name) => Text('Private welcome ${name.trim()}');",
        ),
      ];
      for (final (line, column, source) in candidates) {
        write(invocation, "import 'package:flutter/material.dart';\n$source\n");
        final before = snapshot();
        await runCli(
          [
            'l10n',
            'extract',
            'welcome',
            draft,
            '--path',
            invocation,
            '--line',
            '$line',
            '--column',
            '$column',
            '--dry-run',
          ],
          2,
          privateText: 'Private welcome',
        );
        expect(snapshot(), before);
      }
    });
  });
}
