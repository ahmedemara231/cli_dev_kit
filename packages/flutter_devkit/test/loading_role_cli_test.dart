import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/cli.dart';
import 'package:flutter_devkit/src/infrastructure.dart';
import 'package:flutter_devkit/src/project.dart';
import 'package:flutter_devkit/src/shared_widget.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory project;
  const widgetImport = "import 'package:flutter/widgets.dart';";
  const loader =
      '''
$widgetImport
class WaitPanel extends Widget {
  WaitPanel({String? label});
}
''';
  const list = [
    'api',
    'generate',
    'list',
    'item',
    '--contract',
    'contract',
    '--operation',
    'listItems',
  ];
  const selection = ['--loading-role', 'pending_view'];
  const form = [
    'api',
    'generate',
    'form',
    'item',
    '--contract',
    'contract',
    '--operation',
    'addItem',
  ];

  File file(String path) => File(p.joinAll([project.path, ...path.split('/')]));

  void write(String path, String contents) {
    final target = file(path);
    target.parent.createSync(recursive: true);
    target.writeAsStringSync(contents);
  }

  Map<String, String?> snapshot() => {
    for (final entry in project.listSync(recursive: true))
      p.relative(entry.path, from: project.path): entry is File
          ? entry.readAsStringSync()
          : null,
  };

  Future<Map> cli(List<String> args, int expected) async {
    final output = StringBuffer();
    final errors = StringBuffer();
    final code = await DevKitCli(stdout: output, stderr: errors).run([
      '--project',
      project.path,
      '--json',
      '--offline',
      '--no-ai',
      ...args,
    ]);
    expect(errors.toString(), isEmpty);
    final result = jsonDecode(output.toString()) as Map;
    expect(code, expected, reason: result.toString());
    expect(result['exit_code'], expected);
    return result;
  }

  Future<void> reject(List<String> args) async {
    final before = snapshot();
    await cli(args, 2);
    expect(snapshot(), before);
  }

  setUp(() async {
    project = Directory.systemTemp.createTempSync('devkit-loading-');
    write('pubspec.yaml', '''
name: inventory
environment:
  sdk: ^3.13.0
dependencies:
  flutter: {sdk: flutter}
''');
    write(
      '.dart_tool/package_config.json',
      jsonEncode({
        'configVersion': 2,
        'packages': [
          for (final (name, root) in [
            ('inventory', '../'),
            ('flutter', '../flutter/'),
          ])
            {
              'name': name,
              'rootUri': root,
              'packageUri': 'lib/',
              'languageVersion': '3.13',
            },
        ],
      }),
    );
    write('flutter/lib/widgets.dart', 'abstract class Widget {}');
    write('devkit.yaml', '''
schema_version: 1
profile: minimal
infrastructure_roots: [lib/src]
protected_paths: [lib/src, lib/shared.dart]
infrastructure_roles:
  pending_view: {symbol: WaitPanel}
''');
    write('lib/src/panel.dart', loader);
    write('lib/shared.dart', "export 'src/panel.dart';");
    final contract = File(
      p.join('integration_test', 'fixtures', 'openapi', 'contract.yaml'),
    );
    write('contract.yaml', contract.readAsStringSync());
    await cli(['api', 'import', 'contract.yaml'], 0);
  });
  tearDown(() => project.deleteSync(recursive: true));

  test(
    'uses the public export and calls the selected loading widget',
    () async {
      final before = snapshot();
      await cli(['--dry-run', ...list, ...selection], 0);
      expect(snapshot(), before);
      await cli([...list, ...selection], 0);
      final source = file('lib/devkit_generated/item_list.dart')
          .readAsStringSync();
      final prefix = RegExp(
        r'''import ['"]package:inventory/shared\.dart['"] as (\w+);''',
      ).firstMatch(source);
      expect(prefix, isNotNull, reason: source);
      expect(source, contains('${prefix!.group(1)}.WaitPanel()'));
      expect(source, isNot(contains('package:inventory/src/')));
      expect(source, isNot(contains('CircularProgressIndicator')));
      expect(file('lib/src/panel.dart').readAsStringSync(), loader);
    },
  );

  test(
    'core diff reads captured widget slots after profile withdrawal',
    () async {
      write('inventory.yaml', '''
schema_version: 1
id: inventory
version: 1.0.0
api_widget_roles:
  list: {loading: pending_view}
  form: {error: pending_view}
''');
      await cli(['profile', 'import', 'inventory.yaml'], 0);
      final config = file('devkit.yaml').readAsStringSync();
      final pin = config.replaceFirst(
        'profile: minimal',
        'profile: inventory\nprofile_version: 1.0.0',
      );
      write('devkit.yaml', pin);
      await cli(['core', 'index', 'first'], 0);
      final drift = loader.replaceFirst(
        'String? label',
        'required String label',
      );
      write('lib/src/panel.dart', drift);
      write(
        'devkit.yaml',
        '${pin}api_widget_roles: {list: {empty: pending_view}}\n',
      );
      await cli(['core', 'index', 'second', '--include-graph'], 0);
      write('devkit.yaml', config);
      final before = snapshot();
      final result = await cli(['core', 'diff', 'first', 'second'], 0);
      final data = result['data'] as Map;
      expect(data['affected_roles'], ['pending_view']);
      expect(data['api_widget_impact']['status'], 'available');
      expect(data['api_widget_impact']['affected_slots'], [
        'form.error',
        'list.empty',
        'list.loading',
      ]);
      expect(data['generator_impact']['affected_generators'], isEmpty);
      expect(snapshot(), before);
      expect(file('lib/src/panel.dart').readAsStringSync(), drift);
    },
  );

  Future<Map> validateDefaults(int expected) async {
    final before = snapshot();
    final result = await cli(['core', 'validate'], expected);
    expect(snapshot(), before);
    return result['data'] as Map;
  }

  test(
    'core validate distinguishes undeclared and incompatible defaults',
    () async {
      final config = file('devkit.yaml');
      config.writeAsStringSync('''
api_widget_roles:
  list: {retry: pending_view}
  form: {error: absent}
''', mode: FileMode.append);
      final data = await validateDefaults(3);
      expect(data['roles'].single['status'], 'resolved');
      expect(data['api_widget_roles'], [
        {
          'role': 'absent',
          'slots': ['form.error'],
          'status': 'unconfigured',
        },
        {
          'role': 'pending_view',
          'slots': ['list.retry'],
          'status': 'incompatible',
        },
      ]);
    },
  );

  test('core validate preserves conflicts, export ambiguity and recovery', () async {
    final config = file('devkit.yaml');
    final base = config.readAsStringSync();
    config.writeAsStringSync(
      '${base}api_widget_roles: {list: {retry: pending_view, loading: pending_view}}\n',
    );
    final conflict = await validateDefaults(3);
    expect(conflict['api_widget_roles'].single['status'], 'conflicting_slots');
    config.writeAsStringSync('''${base}api_widget_roles:
  list: {loading: pending_view}
  form: {error: pending_view}
''');
    write('lib/other.dart', "export 'src/panel.dart';");
    final ambiguous = await validateDefaults(3);
    expect(ambiguous['api_widget_roles'].single['status'], 'ambiguous_import');
    file('lib/other.dart').deleteSync();
    final restored = await validateDefaults(0);
    expect(restored['api_widget_roles'], [
      {
        'role': 'pending_view',
        'slots': ['form.error', 'list.loading'],
        'status': 'resolved',
      },
    ]);
  });

  test(
    'core validate leaves the report unchanged without API defaults',
    () async {
      final report = await validateDefaults(0);
      expect(report, isNot(contains('api_widget_roles')));
      expect(report['symbols'].single, isNot(contains('compatible_roles')));
    },
  );

  test('project roles are applied by slot and isolated by kind', () async {
    file('devkit.yaml').writeAsStringSync('''
api_widget_roles:
  list: {loading: pending_view, empty: pending_view}
  form: {error: absent}
''', mode: FileMode.append);
    await reject(form);
    await cli(list, 0);
    final source = file('lib/devkit_generated/item_list.dart')
        .readAsStringSync();
    expect('devkitLoading.WaitPanel()'.allMatches(source), hasLength(2));
    expect(source, contains('Could not load items.'));
    await cli([...form, '--error-role', 'pending_view'], 0);
    final submission = file('lib/devkit_generated/item_form.dart')
        .readAsStringSync();
    expect(submission, contains('devkitError.WaitPanel()'));
    expect(submission, contains('Submitted.'));
  });

  test(
    'invalid defaults and a failed explicit override never fall back',
    () async {
      final config = file('devkit.yaml');
      final base = config.readAsStringSync();
      config.writeAsStringSync(
        '${base}api_widget_roles: {form: {retry: pending_view}}\n',
      );
      await reject(form);
      config.writeAsStringSync(
        '${base}api_widget_roles: {list: {loading: pending_view}}\n',
      );
      await reject([...list, '--loading-role', 'absent']);
    },
  );

  test('retains the Material loader without an explicit role', () async {
    await cli(list, 0);
    final source = file('lib/devkit_generated/item_list.dart')
        .readAsStringSync();
    expect(source, contains('CircularProgressIndicator('));
    expect(source, isNot(contains('package:inventory/')));
  });

  test(
    'rejects unknown, repeated and form loading roles without writes',
    () async {
      await reject([...list, '--loading-role', 'unknown']);
      await reject([...list, ...selection, '--loading-role=pending_view']);
      await reject([
        'api',
        'generate',
        'form',
        'item',
        '--contract',
        'contract',
        '--operation',
        'addItem',
        ...selection,
      ]);
    },
  );

  test('uses shared status roles from distinct exports and verifies every selection', () async {
    file('devkit.yaml').writeAsStringSync(
      '  empty_view: {symbol: EmptyPanel}\n',
      mode: FileMode.append,
    );
    write(
      'lib/src/empty.dart',
      '$widgetImport\nclass EmptyPanel extends Widget {}',
    );
    write('lib/empty.dart', "export 'src/empty.dart';");
    const args = [...list, ...selection, '--empty-role', 'empty_view'];
    await reject([...list, ...selection, '--empty-role', 'absent']);
    await cli(args, 0);
    final source = file('lib/devkit_generated/item_list.dart')
        .readAsStringSync();
    expect(source, contains('package:inventory/shared.dart'));
    expect(source, contains('package:inventory/empty.dart'));
    expect(source, contains('return devkitLoading.WaitPanel();'));
    expect(
      source,
      contains('if (items.isEmpty) return devkitEmpty.EmptyPanel();'),
    );
    expect(source, isNot(contains('No items.')));
  });

  test('uses an empty role alone and accepts a form progress role', () async {
    await cli([...list, '--empty-role', 'pending_view'], 0);
    final source = file('lib/devkit_generated/item_list.dart')
        .readAsStringSync();
    expect(source, contains('CircularProgressIndicator('));
    expect(source, contains('devkitEmpty.WaitPanel()'));
    await cli([...form, '--submitting-role', 'pending_view'], 0);
    final submission = file('lib/devkit_generated/item_form.dart')
        .readAsStringSync();
    expect(submission, contains('devkitSubmitting.WaitPanel()'));
    expect(submission, isNot(contains('LinearProgressIndicator')));
  });

  test('custom list failure preserves retry and default empty state', () async {
    await cli([...list, '--error-role', 'pending_view'], 0);
    final source = file('lib/devkit_generated/item_list.dart')
        .readAsStringSync();
    expect(source, contains('devkitError.WaitPanel()'));
    expect(source, contains('onPressed: _retry'));
    expect(source, isNot(contains('Could not load items.')));
    expect(source, contains('No items.'));
  });

  test(
    'custom success retains default failure and live announcements',
    () async {
      await cli([...form, '--success-role', 'pending_view'], 0);
      final submission = file('lib/devkit_generated/item_form.dart')
          .readAsStringSync();
      expect(submission, contains('devkitSuccess.WaitPanel()'));
      expect(submission, matches(RegExp(r'Semantics\(\s*liveRegion:\s*true,')));
      expect(submission, contains('Could not submit. Please try again.'));
      expect(submission, isNot(contains('Submitted.')));
    },
  );

  test('a stale form error role prevents writes after preview', () async {
    const args = [...form, '--error-role', 'pending_view'];
    final before = snapshot();
    await cli(['--dry-run', ...args], 0);
    expect(snapshot(), before);
    write(
      'lib/src/panel.dart',
      loader.replaceFirst('String? label', 'required String label'),
    );
    await reject(args);
  });

  const action =
      '''
$widgetImport
typedef Tap = void Function();
class ActionButton extends Widget {
  ActionButton({required String label, required Tap? onPressed, int? key});
}
''';

  void addAction() {
    file('devkit.yaml').writeAsStringSync(
      '  action: {symbol: ActionButton}\n',
      mode: FileMode.append,
    );
    write('lib/src/action.dart', action);
    write('lib/action.dart', "export 'src/action.dart';");
  }

  test(
    'checks separate status and action contracts before list creation',
    () async {
      addAction();
      const args = [...list, ...selection, '--retry-role', 'action'];
      await reject([...list, ...selection, '--retry-role', 'pending_view']);
      await cli(args, 0);
      final source = file('lib/devkit_generated/item_list.dart')
          .readAsStringSync();
      expect(source, contains('devkitLoading.WaitPanel()'));
      expect(source, contains('devkitAction.ActionButton('));
      expect(source, contains("label: 'Retry'"));
      expect(source, contains('onPressed: _retry'));
      expect(source, isNot(contains('TextButton(')));
    },
  );

  test(
    'refuses a submit callback that loses nullability after preview',
    () async {
      addAction();
      const args = [...form, '--submit-role', 'action'];
      final before = snapshot();
      await cli(['--dry-run', ...args], 0);
      expect(snapshot(), before);
      write('lib/src/action.dart', action.replaceFirst('Tap?', 'Tap'));
      await reject(args);
    },
  );

  test('action checks use resolved label and callback types for each role', () async {
    const shapes = {
      'Compatible':
          'required String label, required void Function()? onPressed',
      'NoLabel': 'void Function()? onPressed',
      'WrongLabel': 'required int label, void Function()? onPressed',
      'WrongReturn': 'required String label, int Function()? onPressed',
      'TakesArgument': 'required String label, void Function(int)? onPressed',
      'Generic': 'required String label, void Function<T>()? onPressed',
      'NeedsMore':
          'required String label, void Function()? onPressed, required int id',
      'NotNullable':
          'required String label, required void Function() onPressed',
    };
    write(
      'lib/src/buttons.dart',
      [
        widgetImport,
        for (final entry in shapes.entries)
          'class ${entry.key} extends Widget { ${entry.key}({${entry.value}}); }',
      ].join('\n'),
    );
    final report =
        await InfrastructureService(Project.find(path: project.path), {
          'infrastructure_roots': ['lib/src'],
          'infrastructure_roles': {
            for (final name in shapes.keys) name: {'symbol': name},
            'other': {'symbol': 'Compatible'},
          },
        }).discoverForClassContracts({
          for (final name in shapes.keys) name: supportsActionWidget,
          'other': supportsStatusWidget,
        });
    final classes = (report['symbols'] as List).cast<Map>();
    for (final name in shapes.keys) {
      final symbol = classes.singleWhere((s) => s['name'] == name);
      expect(
        symbol['compatible_roles'],
        name == 'Compatible' ? [name] : isEmpty,
        reason: name,
      );
    }
  });

  test('rejects duplicate or misplaced status roles before writing', () async {
    for (final args in [
      [...list, '--submitting-role', 'pending_view'],
      [...form, '--empty-role', 'pending_view'],
      [
        ...form,
        '--submitting-role',
        'pending_view',
        '--submitting-role',
        'other',
      ],
      [...list, '--empty-role', 'pending_view', '--empty-role', 'other'],
      [...list, '--empty-role', ' '],
      [...list, '--success-role', 'pending_view'],
      [...list, '--submit-role', 'pending_view'],
      [...form, '--retry-role', 'pending_view'],
      [...form, '--submit-role', 'action', '--submit-role=other'],
      [...list, '--error-role', 'pending_view', '--error-role=pending_view'],
      [...form, '--success-role', 'pending_view', '--success-role=other'],
      [...form, '--error-role', ' pending_view'],
      [...form, '--error-role', 'pending_view', '--success-role', 'missing'],
    ]) {
      await reject(args);
    }
  });

  test('rejects competing public exports without writes', () async {
    write('lib/other.dart', "export 'src/panel.dart';");
    await reject([...list, ...selection]);
  });

  test('rejects competing widget declarations without writes', () async {
    write('lib/src/other.dart', loader);
    write('lib/other.dart', "export 'src/other.dart';");
    await reject([...list, ...selection]);
  });

  test('rejects an unrelated Widget class without writes', () async {
    write(
      'lib/src/panel.dart',
      'class Widget {} class WaitPanel extends Widget {}',
    );
    await reject([...list, ...selection]);
  });

  for (final (reason, declaration) in [
    ('missing symbol', 'class Other extends Widget {}'),
    ('abstract class', 'abstract class WaitPanel extends Widget {}'),
    ('generic class', 'class WaitPanel<T> extends Widget {}'),
    (
      'named constructor only',
      'class WaitPanel extends Widget { WaitPanel.named(); }',
    ),
    (
      'required positional argument',
      'class WaitPanel extends Widget { WaitPanel(int count); }',
    ),
    (
      'required named argument',
      'class WaitPanel extends Widget { WaitPanel({required int count}); }',
    ),
  ]) {
    test('rejects $reason without writes', () async {
      write('lib/src/panel.dart', '$widgetImport\n$declaration');
      await reject([...list, ...selection]);
    });
  }
}
