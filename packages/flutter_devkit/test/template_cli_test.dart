import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:flutter_devkit/src/config_edit_writer.dart';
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
    'validates template, static paths and package gates without rendering',
    () async {
      const command = ['generator', 'validate', 'card'];
      void configure({String output = 'lib', String naming = '{{name}}.dart'}) {
        write('devkit.yaml', '''
schema_version: 1
profile: custom
generators:
  card:
    template: card.txt
    output: '$output'
    naming: '$naming'
    variables: {label: null}
    required_dependencies: [display]
''');
      }

      configure();
      final missing = (await run(command, 4))['data'];
      expect(missing['missing_dependencies'], ['display']);
      expect(missing['template']['validation']['status'], 'unavailable');
      write('card.txt', 'private_source {{unknown}}');
      final invalid = await run(command, 3);
      expect(jsonEncode(invalid), isNot(contains('private_source')));
      expect(invalid['data']['status'], 'invalid');
      write('card.txt', 'class {{class_name}} { final label = "{{label}}"; }');
      expect((await run(command, 4))['data']['status'], 'partial');
      write('pubspec.yaml', 'dependencies: {display: any}');
      configure(output: '../lib', naming: 'nested/{{name}}.txt');
      expect((await run(command, 3))['data']['invalid_path_patterns'], [
        'output',
        'naming',
      ]);
      configure(naming: '{{feature_path}}.dart');
      expect((await run(command, 3))['data']['invalid_path_patterns'], [
        'naming',
      ]);
      configure();
      final before = snapshot();
      final complete = (await run(command, 0))['data'];
      expect(complete['status'], 'valid');
      expect(complete['validation_scope'], 'definition');
      expect(complete['core_bindings'], 'not_required');
      expect(snapshot(), before);
    },
  );

  String bindingFixture() {
    write('pubspec.yaml', 'name: demo\nenvironment:\n  sdk: ^3.13.0\n');
    write(
      '.dart_tool/package_config.json',
      jsonEncode({
        'configVersion': 2,
        'packages': [
          {
            'name': 'demo',
            'rootUri': '../',
            'packageUri': 'lib/',
            'languageVersion': '3.13',
          },
        ],
      }),
    );
    write('lib/src/model.dart', 'class LocalModel {}');
    write('lib/demo.dart', "export 'src/model.dart';");
    const config = '''
schema_version: 1
profile: custom
infrastructure_roots: [lib/src]
infrastructure_roles:
  model: {symbol: LocalModel}
generators:
  card:
    content: "import '{{uri}}';"
    output: lib/cards
    naming: '{{name}}.dart'
    variables: {uri: null}
generator_role_bindings:
  card:
    uri: {role: model, select: import_uri}
''';
    return config;
  }

  const bindingCheck = ['generator', 'validate', 'card'];

  test(
    'validates actual public bindings without exposing resolved values',
    () async {
      final config = bindingFixture();
      write('devkit.yaml', config.replaceFirst('role: model', 'role: unknown'));
      expect((await run(bindingCheck, 3))['data']['unconfigured_role_inputs'], [
        'uri',
      ]);
      write('devkit.yaml', config.replaceFirst('uri: {role:', 'other: {role:'));
      expect((await run(bindingCheck, 3))['data']['undeclared_bindings'], [
        'other',
      ]);
      write('devkit.yaml', config);
      final before = snapshot();
      final resolved = await run(bindingCheck, 0);
      expect(resolved['data']['core_bindings'], 'resolved');
      expect(jsonEncode(resolved), isNot(contains('package:demo')));
      expect(jsonEncode(resolved), isNot(contains('LocalModel')));
      expect(snapshot(), before);
      write('lib/demo.dart', 'library;');
      final after = snapshot();
      expect(
        (await run(bindingCheck, 4))['data']['core_bindings'],
        'unresolved',
      );
      expect(snapshot(), after);
    },
  );

  test(
    'core diff uses captured generator bindings after configuration changes',
    () async {
      final config = bindingFixture();
      write('devkit.yaml', config);
      final model = write(
        'lib/src/model.dart',
        'class LocalModel { void load(int id) {} }',
      );
      await run(['core', 'index', 'before'], 0);
      model.writeAsStringSync('class LocalModel { void load(String id) {} }');
      await run(['core', 'index', 'after', '--include-graph'], 0);
      for (final id in ['before', 'after']) {
        final file = File(
          p.join(root.path, '.devkit', 'registry', 'core', '$id.json'),
        );
        expect(file.readAsStringSync(), isNot(contains('{{uri}}')));
      }

      write('devkit.yaml', config.split('generator_role_bindings:').first);
      final before = snapshot();
      final data = (await run(['core', 'diff', 'before', 'after'], 0))['data'];
      expect(data['affected_roles'], ['model']);
      expect(data['generator_impact']['status'], 'available');
      expect(data['generator_impact']['affected_generators'], ['card']);
      expect(jsonEncode(data), isNot(contains('{{uri}}')));
      expect(snapshot(), before);
    },
  );

  test(
    'refuses role generation until a broken library part is repaired',
    () async {
      write('devkit.yaml', bindingFixture());
      write('lib/src/model.dart', "part 'helper.dart'; class LocalModel {}");
      final helper = write(
        'lib/src/helper.dart',
        "part of 'model.dart'; void helper() => missing();",
      );
      final broken = snapshot();
      final unavailable = await run(bindingCheck, 4);
      expect(unavailable['data']['core_bindings'], 'unresolved');
      expect(jsonEncode(unavailable), isNot(contains('LocalModel')));
      const make = ['make', 'card', 'sample', '--journal'];
      await run([...make, '--dry-run'], 2);
      await run(make, 2);
      expect(snapshot(), broken);
      helper.writeAsStringSync("part of 'model.dart'; void helper() {}");
      final repaired = snapshot();
      await run([...make, '--dry-run'], 0);
      expect(snapshot(), repaired);
    },
  );

  test(
    'missing instance method blocks a role before publishing files',
    () async {
      final config = bindingFixture().replaceFirst(
        'symbol: LocalModel',
        'symbol: LocalModel, required_methods: [load]',
      );
      write('devkit.yaml', config);
      final model = write(
        'lib/src/model.dart',
        'class LocalModel { static void load() {} }',
      );
      final before = snapshot();
      final check = await run(['core', 'validate'], 3);
      final role = (check['data']['roles'] as List).single;
      expect(role['status'], 'incompatible');
      expect(role['missing_methods'], ['load']);
      expect(role, isNot(contains('contract_id')));
      final validation = await run(bindingCheck, 4);
      expect(validation['data']['core_bindings'], 'unresolved');
      expect(jsonEncode(validation), isNot(contains('LocalModel')));
      const make = ['make', 'card', 'sample', '--journal'];
      await run(make, 2);
      expect(snapshot(), before);
      model.writeAsStringSync('class LocalModel { void load() {} }');
      final result = await run(make, 0);
      expect(result['data']['transaction_id'], isNotNull);
      expect(
        File(p.join(root.path, 'lib', 'cards', 'sample.dart'))
            .readAsStringSync()
            .trim(),
        "import 'package:demo/demo.dart';",
      );
    },
  );

  test(
    'variable roles block type and declaration drift before approved creation',
    () async {
      final config = bindingFixture().replaceFirst(
        'symbol: LocalModel',
        "symbol: catalog, required_variable_type: 'List<String>'",
      );
      write('devkit.yaml', config);
      const original = "final catalog = ['one'];";
      final model = write('lib/src/model.dart', original);
      const make = ['make', 'card', 'sample', '--journal'];
      final plan = (await run([...make, '--dry-run'], 0))['data'];
      final apply = [...make, '--expect-plan', plan['plan_sha256'] as String];
      for (final drift in [
        "final catalog = <String?>['one'];",
        "List<String> get catalog => ['one'];",
        "List<String> catalog() => ['one'];",
      ]) {
        model.writeAsStringSync(drift);
        final before = snapshot();
        final check = await run(['core', 'validate'], 3);
        final role = (check['data']['roles'] as List).single;
        expect(role['status'], 'incompatible');
        expect(role['variable_type_mismatch'], isTrue);
        expect(role, isNot(contains('contract_id')));
        await run(apply, 2);
        expect(snapshot(), before);
      }
      model.writeAsStringSync(original);
      expect((await run(apply, 0))['data']['sha256'], plan['sha256']);
    },
  );

  test('static field drift blocks reviewed output before journaling', () async {
    final config = bindingFixture().replaceFirst(
      'symbol: LocalModel',
      "symbol: LocalModel, required_methods: [load], required_static_fields: {zones: 'List<String>', count: int}",
    );
    write('devkit.yaml', config);
    const original =
        'class LocalModel { static const zones = ["A"]; static const count = 1; void load() {} }';
    final model = write('lib/src/model.dart', original);
    const make = ['make', 'card', 'sample', '--journal'];
    final plan = (await run([...make, '--dry-run'], 0))['data'];
    final apply = [...make, '--expect-plan', plan['plan_sha256'] as String];
    model.writeAsStringSync(
      'class LocalModel { static const zones = [1]; final count = 1; }',
    );
    final before = snapshot();
    final check = await run(['core', 'validate'], 3);
    final role = (check['data']['roles'] as List).single;
    expect(role['status'], 'incompatible');
    expect(role['missing_methods'], ['load']);
    expect(role['missing_static_fields'], ['count']);
    expect(role['static_field_mismatches'], ['zones']);
    expect(role, isNot(contains('contract_id')));
    await run(apply, 2);
    expect(snapshot(), before);
    model.writeAsStringSync(original.replaceFirst('["A"]', '[1]'));
    final mismatch = snapshot();
    await run(apply, 2);
    expect(snapshot(), mismatch);
    model.writeAsStringSync(original);
    expect((await run(apply, 0))['data']['sha256'], plan['sha256']);
  });

  test(
    'method signature drift invalidates a reviewed make without writing',
    () async {
      final config = bindingFixture().replaceFirst(
        'symbol: LocalModel',
        'symbol: LocalModel, required_methods: [{name: load, return_type: String, parameters: [{name: key, type: int, named: true, required: true}]}]',
      );
      write('devkit.yaml', config);
      const original =
          "class LocalModel { String load({required int key}) => 'value'; }";
      final model = write('lib/src/model.dart', original);
      const make = ['make', 'card', 'sample', '--journal'];
      final plan = (await run([...make, '--dry-run'], 0))['data'];
      final apply = [...make, '--expect-plan', plan['plan_sha256'] as String];
      model.writeAsStringSync(
        original.replaceFirst('required int key', 'int? key'),
      );
      final before = snapshot();
      final check = await run(['core', 'validate'], 3);
      expect((check['data']['roles'] as List).single['signature_mismatches'], [
        'load',
      ]);
      await run(apply, 2);
      expect(snapshot(), before);
      model.writeAsStringSync(original);
      final receipt = (await run(apply, 0))['data'];
      expect(receipt['sha256'], plan['sha256']);
    },
  );

  test(
    'pinned profile roles resolve only inside explicit project roots',
    () async {
      final config = bindingFixture().replaceFirst(
        'infrastructure_roles:\n  model: {symbol: LocalModel}\n',
        'profile_version: 1.0.0\n',
      );
      write('profile.yaml', '''
schema_version: 1
id: custom
version: 1.0.0
infrastructure_roles:
  model:
    symbol: LocalModel
    source: lib/src/model.dart
    required_methods:
      - {name: load, return_type: int, parameters: []}
''');
      await run(['profile', 'import', 'profile.yaml'], 0);
      write('devkit.yaml', 'schema_version: 1\nprofile: minimal\n');
      final preview = await run([
        'profile',
        'use',
        'custom',
        '1.0.0',
        '--dry-run',
      ], 0);
      expect(preview['data']['after']['infrastructure_role_count'], 1);
      expect(jsonEncode(preview), isNot(contains('LocalModel')));
      final settings = write(
        'devkit.yaml',
        config.replaceFirst('infrastructure_roots: [lib/src]\n', ''),
      );
      write('lib/src/model.dart', 'class LocalModel { int load() => 42; }');
      const make = ['make', 'card', 'sample', '--journal'];
      final blocked = snapshot();
      await run(make, 2);
      expect(snapshot(), blocked);
      settings.writeAsStringSync(config);
      final inspected = await run(['profile', 'inspect'], 0);
      expect(inspected['data']['infrastructure_role_count'], 1);
      expect(jsonEncode(inspected), isNot(contains('LocalModel')));
      await run(bindingCheck, 0);
      final result = await run(make, 0);
      expect(result['data']['transaction_id'], isNotNull);
      expect(
        File(p.join(root.path, 'lib', 'cards', 'sample.dart'))
            .readAsStringSync()
            .trim(),
        "import 'package:demo/demo.dart';",
      );
    },
  );

  test(
    'core validation and generation require the same public export choice',
    () async {
      final config = bindingFixture().replaceFirst(
        'symbol: LocalModel',
        'symbol: LocalModel, required_methods: [load], library_uri: package:demo/src/model.dart',
      );
      write('lib/src/model.dart', 'class LocalModel { void load() {} }');
      write('lib/other.dart', "export 'src/model.dart';");
      final settings = write('devkit.yaml', config);
      final before = snapshot();
      const validate = ['core', 'validate'];
      final rejected = await run(validate, 3);
      final role = (rejected['data']['roles'] as List).single;
      expect(role['status'], 'ambiguous_import');
      expect(role['import_candidates'], [
        'package:demo/demo.dart',
        'package:demo/other.dart',
      ]);
      expect(role, isNot(contains('contract_id')));
      expect(role, isNot(contains('selected_import')));
      const make = ['make', 'card', 'sample'];
      await run(make, 2);
      expect(snapshot(), before);
      settings.writeAsStringSync(
        config.replaceFirst('src/model.dart', 'other.dart'),
      );
      final selected = await run(validate, 0);
      expect(
        (selected['data']['roles'] as List).single['selected_import'],
        'package:demo/other.dart',
      );
      await run(make, 0);
      expect(
        File(p.join(root.path, 'lib', 'cards', 'sample.dart'))
            .readAsStringSync()
            .trim(),
        "import 'package:demo/other.dart';",
      );
    },
  );

  List<String> createGenerator({
    String file = 'drafts/label.json',
    String template = 'templates/label',
    String output = 'lib/labels',
    String naming = '{{name}}_label.dart',
  }) => [
    'generator',
    'create',
    'label',
    file,
    '--template',
    template,
    '--output',
    output,
    '--naming',
    naming,
    '--input',
    'value',
    '--requires',
    'labels',
  ];

  test('packages pre- and post-checks without assuming the destination has the rules', () async {
    await run(['init'], 0);
    write('templates/label', 'class {{class_name}}Label {}');
    final command = [
      ...createGenerator(),
      '--pre-check',
      'UI-2',
      '--pre-check',
      'UI-1',
      '--post-check',
      'STYLE-01',
    ];
    final before = snapshot();
    await run([...command, '--pre-check', 'UI-2'], 2);
    await run([...command, '--pre-check', 'bad rule'], 2);
    await run([...command, '--post-check', 'bad rule'], 2);
    await run([...command, '--post-check', 'STYLE-01'], 2);
    await run([...command, '--dry-run'], 0);
    expect(snapshot(), before);
    await run(command, 0);
    final data = (await run([
      'generator',
      'import',
      'drafts/label.json',
      '--dry-run',
    ], 0))['data'];
    expect(data['pre_checks'], {'UI-1': 'missing', 'UI-2': 'missing'});
    expect(data['post_checks'], {'STYLE-01': 'missing'});
  });

  test('packages an independent generator with deterministic preview and rendering', () async {
    await run(['init'], 0);
    const body =
        "class {{class_name}}Label { static const value = '{{value}}'; }\n";
    final source = write('templates/label', body);
    final before = snapshot();
    final command = createGenerator();
    final preview = await run([...command, '--dry-run'], 0);
    expect(snapshot(), before);
    expect(jsonEncode(preview), isNot(contains('static const')));
    final applied = await run(command, 0);
    final file = File(p.join(root.path, 'drafts', 'label.json'));
    expect(applied['data']['sha256'], preview['data']['sha256']);
    expect(applied['data']['sha256'], {
      'drafts/label.json': sha256.convert(file.readAsBytesSync()).toString(),
    });
    final draft = jsonDecode(file.readAsStringSync());
    expect(draft['generators']['label']['content'], body);
    expect(draft['generators']['label']['variables'], {'value': null});
    expect(draft['generators']['label']['required_dependencies'], ['labels']);
    final after = snapshot();
    await run(command, 2);
    expect(snapshot(), after);
    source.deleteSync();
    write('devkit.yaml', jsonEncode({...draft as Map, 'profile': 'custom'}));
    await run(['generator', 'inspect', 'label'], 4);
    write('pubspec.yaml', 'dependencies: {labels: any}');
    await run(['generator', 'validate', 'label'], 0);
    await run(['make', 'label', 'book', '--var', 'value=Reading'], 0);
    final code = File(p.join(root.path, 'lib', 'labels', 'book_label.dart'))
        .readAsStringSync();
    expect(code, contains('class BookLabel'));
    expect(code, contains("value = 'Reading'"));
  });

  test(
    'rejects invalid portable generators without writing or reporting source',
    () async {
      write(
        'devkit.yaml',
        'schema_version: 1\nprofile: minimal\nprotected_paths: [locked]',
      );
      write('templates/label', 'class {{class_name}} {}');
      write('templates/bad', '{{unknown}}');
      final secret = 'ghp_${'a' * 36}';
      write('templates/private', "const token = '$secret';");
      write('templates/utf8', '').writeAsBytesSync([0xff]);
      final before = snapshot();
      for (final args in [
        createGenerator(file: 'locked/card.yaml'),
        createGenerator(file: '.devkit/profiles/foo/1.0.0.json'),
        createGenerator(file: 'bad.dart'),
        createGenerator(template: 'templates/bad'),
        createGenerator(template: 'templates/utf8'),
        createGenerator(template: 'templates/private'),
        createGenerator(template: '../label'),
        createGenerator(output: '../outside'),
        createGenerator(naming: '../x.dart'),
        [...createGenerator(), '--input', 'value'],
        [...createGenerator(), '--requires', 'labels'],
        [...createGenerator(), '--input', 'name'],
        ['generator', 'create', 'label', 'missing.json'],
      ]) {
        final result = await run(args, 2);
        expect(jsonEncode(result), isNot(contains(secret)));
        expect(snapshot(), before);
      }
    },
  );

  Map<String, dynamic> templateFrom(Map<String, dynamic> result) {
    final data = result['data'] as Map;
    expect(data['scope'], 'effective_custom_generators');
    return data['template'] as Map<String, dynamic>;
  }

  test(
    'inspects a pinned generator and its project override without rendering',
    () async {
      await run(['init'], 0);
      write('profile.yaml', '''
schema_version: 1
id: library
version: 1.0.0
generators:
  reading:
    output: lib/books
    naming: '{{name}}_book.dart'
    content: 'body_marker {{reader}} {{title}} {{length}}'
    variables:
      title: null
      reader: null
      length: private_default
    required_dependencies: [shelf, bookmarks]
''');
      await run(['profile', 'import', 'profile.yaml'], 0);
      const config = '''
schema_version: 1
profile: library
profile_version: 1.0.0
generator_role_bindings:
  reading:
    reader: {role: library_reader, select: symbol}
''';
      write('devkit.yaml', config);
      write(
        'pubspec.yaml',
        'dependencies: {shelf: any}\ndev_dependencies: {bookmarks: any}',
      );
      const command = ['generator', 'inspect', 'reading'];
      final before = snapshot();
      final result = await run(command, 4);
      final data = result['data'] as Map;
      expect(data['origin'], 'catalog');
      expect(data['profile'], 'library');
      expect(data['profile_version'], '1.0.0');
      expect(data['required_dependencies'], ['bookmarks', 'shelf']);
      expect(data['missing_dependencies'], ['bookmarks']);
      expect(data['inputs'], [
        {'name': 'length', 'source': 'default'},
        {
          'name': 'reader',
          'source': 'core_role',
          'role': 'library_reader',
          'select': 'symbol',
        },
        {'name': 'title', 'source': 'required'},
      ]);
      expect(data['output'], 'lib/books');
      expect(data['naming'], '{{name}}_book.dart');
      expect(jsonEncode(result), isNot(contains('body_marker')));
      expect(jsonEncode(result), isNot(contains('private_default')));
      expect(snapshot(), before);

      write('devkit.yaml', '''${config}generators:
  reading:
    output: lib/local
    naming: '{{name}}.dart'
    template: templates/local
    variables: {reader: null}
''');
      final missing = templateFrom(await run(command, 4));
      expect(missing['status'], 'missing');
      write('templates/local', '').writeAsBytesSync([0xff]);
      final files = snapshot();
      final local = (await run(command, 0))['data'] as Map;
      expect(local['origin'], 'project');
      expect(local['status'], 'inspected');
      expect(local['required_dependencies'], isEmpty);
      expect(local['template'], containsPair('path', 'templates/local'));
      expect(local['output'], 'lib/local');
      expect(snapshot(), files);
    },
  );

  test(
    'reports extra bindings and refuses unknown generator requests',
    () async {
      write('devkit.yaml', '''
schema_version: 1
profile: minimal
generators:
  note: {output: lib, naming: '{{name}}.dart', content: private_body}
generator_role_bindings:
  note:
    missing: {role: data_source, select: import_uri}
''');
      final before = snapshot();
      final report = await run(['generator', 'inspect', 'note'], 4);
      expect(report['data']['undeclared_bindings'], ['missing']);
      expect(jsonEncode(report), isNot(contains('private_body')));
      for (final args in [
        <String>[],
        ['list'],
        ['model'],
        ['../note'],
        ['note', 'extra'],
      ]) {
        await run(['generator', 'inspect', ...args], 2);
      }
      expect(snapshot(), before);
    },
  );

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
      final inspected = await run(['template', 'inspect', 'middle'], 0);
      expect(templateFrom(inspected), {
        'generator': 'middle',
        'source': 'file',
        'status': 'resolved',
        'path': 'templates/body',
      });
      await run(['template', 'inspect', 'Middle'], 2);
      await run(['template', 'validate', 'unknown'], 2);
      final inherited = await run(['template', 'validate', 'zeta'], 0);
      expect(templateFrom(inherited), {
        'generator': 'zeta',
        'source': 'inline',
        'status': 'configured',
        'validation': {'status': 'valid', 'issues': []},
      });
      final binary = await run(['template', 'validate', 'middle'], 3);
      final validation = templateFrom(binary)['validation'] as Map;
      expect(validation['status'], 'invalid');
      expect(
        (validation['issues'] as List).single,
        containsPair('kind', 'invalid_utf8'),
      );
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

  test(
    'validates standard and declared placeholders without rendering',
    () async {
      write('devkit.yaml', '''
schema_version: 1
profile: minimal
generators:
  receipt:
    template: templates/receipt
    output: '{{feature_path}}/{{ output_folder }}'
    naming: '{{name}}.dart'
    variables:
      output_folder:
      value: default_value_marker
''');
      write('templates/receipt', '''
class {{ class_name }} {
  final String {{camel_name}} = '{{value}}';
}
''');
      final before = snapshot();

      final result = await run(['template', 'validate', 'receipt'], 0);
      expect(templateFrom(result), {
        'generator': 'receipt',
        'source': 'file',
        'status': 'resolved',
        'path': 'templates/receipt',
        'validation': {'status': 'valid', 'issues': []},
      });
      expect(jsonEncode(result), isNot(contains('default_value_marker')));
      expect(snapshot(), before);
    },
  );

  test(
    'reports unknown and malformed placeholders without exposing content',
    () async {
      write('devkit.yaml', '''
schema_version: 1
profile: minimal
generators:
  receipt:
    content: 'body_marker {{raw_source_marker}} {{other_source_marker}}'
    output: 'lib/{{raw_output_marker}}'
    naming: '{{raw_naming_marker}}_{{bad-name-marker}}_{{unclosed_marker.dart'
''');
      final before = snapshot();

      final result = await run(['template', 'validate', 'receipt'], 3);
      final validation = templateFrom(result)['validation'] as Map;
      expect(validation['status'], 'invalid');
      expect(
        validation['issues'],
        unorderedEquals([
          {'kind': 'unknown_placeholder', 'field': 'source', 'count': 2},
          {'kind': 'unknown_placeholder', 'field': 'output', 'count': 1},
          {'kind': 'unknown_placeholder', 'field': 'naming', 'count': 1},
          {'kind': 'malformed_placeholder', 'field': 'naming', 'count': 2},
        ]),
      );
      expect(jsonEncode(result), isNot(contains('_marker')));
      expect(jsonEncode(result), isNot(contains('bad-name-marker')));
      expect(snapshot(), before);
    },
  );

  test('make rechecks the unpinned template path and encoding', () async {
    write('devkit.yaml', '''
schema_version: 1
profile: minimal
generators:
  card: {template: templates/card, output: lib}
''');
    final source = write('templates/card', 'class {{class_name}}Card {}');
    const command = ['make', 'card', 'shelf', '--journal'];
    await run([...command, '--dry-run'], 0);
    source.writeAsBytesSync([...utf8.encode('private_source_marker'), 0xff]);
    final invalid = snapshot();
    final result = await run(command, 2);
    expect(result['message'], contains('invalid_utf8'));
    expect(jsonEncode(result), isNot(contains('private_source_marker')));
    expect(snapshot(), invalid);

    source.deleteSync();
    write('templates/Card', 'class {{class_name}}Card {}');
    final mismatch = snapshot();
    for (final dryRun in [true, false]) {
      final response = await run([...command, if (dryRun) '--dry-run'], 2);
      expect(response['message'], contains('source_unavailable'));
      expect(snapshot(), mismatch);
    }
  });

  test('distinguishes an empty template from an unavailable source', () async {
    write('devkit.yaml', '''
schema_version: 1
profile: minimal
generators:
  empty: {content: '   ', output: lib, naming: '{{name}}.dart'}
  missing: {template: templates/missing, output: lib, naming: '{{name}}.dart'}
''');
    final before = snapshot();

    final empty = await run(['template', 'validate', 'empty'], 3);
    final invalid = templateFrom(empty)['validation'] as Map;
    expect(invalid['status'], 'invalid');
    expect(
      (invalid['issues'] as List).single,
      containsPair('kind', 'empty_source'),
    );
    final metadata = await run(['template', 'inspect', 'missing'], 4);
    expect(templateFrom(metadata), {
      'generator': 'missing',
      'source': 'file',
      'status': 'missing',
      'path': 'templates/missing',
    });
    final missing = await run(['template', 'validate', 'missing'], 4);
    final unavailable = templateFrom(missing)['validation'] as Map;
    expect(unavailable['status'], 'unavailable');
    expect(
      (unavailable['issues'] as List).single,
      containsPair('kind', 'source_unavailable'),
    );
    expect(snapshot(), before);
  });

  test(
    'reports a source beyond the bounded read size as unavailable',
    () async {
      write('devkit.yaml', '''
schema_version: 1
profile: minimal
generators:
  oversized: {template: templates/oversized, output: lib, naming: '{{name}}.dart'}
''');
      final source = write('templates/oversized', 'source_limit_marker');
      final file = source.openSync(mode: FileMode.append);
      try {
        file.truncateSync(16 * 1024 * 1024 + 1);
      } finally {
        file.closeSync();
      }
      final before = source.statSync();

      final result = await run(['template', 'validate', 'oversized'], 4);
      final template = templateFrom(result);
      expect(template['status'], 'resolved');
      expect(template['validation'], {
        'status': 'unavailable',
        'issues': [
          {'kind': 'source_too_large', 'field': 'source'},
        ],
      });
      expect(jsonEncode(result), isNot(contains('source_limit_marker')));
      for (final dryRun in [true, false]) {
        final refusal = await run([
          'make',
          'oversized',
          'book',
          '--journal',
          if (dryRun) '--dry-run',
        ], 2);
        expect(refusal['message'], contains('source_too_large'));
        expect(jsonEncode(refusal), isNot(contains('source_limit_marker')));
        expect(
          root.listSync().map((e) => p.basename(e.path)),
          unorderedEquals(['devkit.yaml', 'templates']),
        );
      }
      expect(source.lengthSync(), before.size);
      expect(source.lastModifiedSync(), before.modified);
    },
  );

  test(
    'extracts exact overlapping substitutions and generates from the result',
    () async {
      await run(['init'], 0);
      const original = '''
class InventoryEntry {
  const InventoryEntry();
  static const label = 'Inventory';
}
''';
      final source = write('lib/source.dart', original);
      final before = snapshot();
      const path = 'templates/new_generator.source';
      const command = [
        'template',
        'extract',
        'lib/source.dart',
        path,
        '--replace',
        'name=Inventory',
        '--replace',
        'class_name=InventoryEntry',
      ];

      final preview = await run([...command, '--dry-run'], 0);
      final proposed = preview['data'] as Map;
      expect(proposed['dry_run'], isTrue);
      expect(proposed['files'], [path]);
      expect(snapshot(), before);

      final applied = await run(command, 0);
      final receipt = applied['data'] as Map;
      expect(receipt['dry_run'], isFalse);
      expect(receipt['files'], proposed['files']);
      expect(receipt['sha256'], proposed['sha256']);
      final template = File(
        p.join(root.path, 'templates', 'new_generator.source'),
      );
      expect(receipt['sha256'], {
        path: sha256.convert(template.readAsBytesSync()).toString(),
      });
      expect(template.readAsStringSync(), '''
class {{class_name}} {
  const {{class_name}}();
  static const label = '{{name}}';
}
''');
      for (final result in [preview, applied]) {
        expect(jsonEncode(result), isNot(contains('Inventory')));
        expect(jsonEncode(result), isNot(contains('static const label')));
      }
      expect(source.readAsStringSync(), original);

      write('devkit.yaml', '''
schema_version: 1
profile: minimal
generators:
  from_example: {template: $path, output: lib/generated, naming: '{{name}}.dart'}
''');
      await run(['template', 'validate', 'from_example'], 0);
      await run(['make', 'from_example', 'delivery'], 0);
      final generated = File(
        p.join(root.path, 'lib', 'generated', 'delivery.dart'),
      );
      expect(generated.readAsStringSync(), '''
class Delivery {
  const Delivery();
  static const label = 'delivery';
}
''');
      expect(source.readAsStringSync(), original);
    },
  );

  test(
    'rejects ambiguous selections and unsafe extraction inputs without writes',
    () async {
      await run(['init', '--protect', 'protected'], 0);
      final credential = 'ghp_${'a' * 36}';
      write('lib/source.dart', 'class InventoryEntry {}\n');
      write('lib/templated.dart', 'class InventoryEntry {} // {{existing}}\n');
      write(
        'lib/credential.dart',
        "class InventoryEntry {}\nconst token = '$credential';\n",
      );
      write('lib/other.txt', 'class InventoryEntry {}\n');
      write('existing.source', 'Keep this existing template.');
      final before = snapshot();
      const extraction = ['template', 'extract'];
      const selected = ['--replace', 'class_name=InventoryEntry'];
      for (final (input, output) in [
        ('lib/source.dart', 'existing.source'),
        ('lib/source.dart', 'protected/output.source'),
        ('lib/source.dart', '../output.source'),
        ('lib/source.dart', 'output.dart'),
        ('../source.dart', 'output.source'),
        ('lib/other.txt', 'output.source'),
        ('lib/templated.dart', 'output.source'),
        ('lib/credential.dart', 'output.source'),
      ]) {
        final result = await run([
          ...extraction,
          input,
          output,
          ...selected,
        ], 2);
        expect(jsonEncode(result), isNot(contains(credential)));
        expect(jsonEncode(result), isNot(contains('{{existing}}')));
      }
      const command = [...extraction, 'lib/source.dart', 'output.source'];
      for (final options in const <List<String>>[
        [],
        ['--replace', 'class_name'],
        ['--replace', 'class_name='],
        ['--replace', 'ClassName=InventoryEntry'],
        ['--replace', 'class_name=Unmatched'],
        [
          '--replace',
          'class_name=InventoryEntry',
          '--replace',
          'class_name=Inventory',
        ],
        [
          '--replace',
          'class_name=InventoryEntry',
          '--replace',
          'name=InventoryEntry',
        ],
      ]) {
        await run([...command, ...options], 2);
      }
      expect(snapshot(), before);
    },
  );

  test(
    'rejects linked extraction sources and destinations',
    () async {
      await run(['init'], 0);
      final source = write('lib/source.dart', 'class InventoryEntry {}\n');
      Link(p.join(source.parent.path, 'aliased.dart')).createSync(source.path);
      final target = Directory(p.join(root.path, 'destination'))..createSync();
      Link(p.join(root.path, 'aliased')).createSync(target.path);
      final before = snapshot();

      for (final (input, output) in [
        ('lib/aliased.dart', 'output.source'),
        ('lib/source.dart', 'aliased/output.source'),
      ]) {
        await run([
          'template',
          'extract',
          input,
          output,
          '--replace',
          'class_name=InventoryEntry',
        ], 2);
      }
      expect(snapshot(), before);
    },
    skip: Platform.isWindows
        ? 'Creating symbolic links may require privileges.'
        : false,
  );

  List<String> createFromSkill(
    String output, {
    String skill = 'catalog',
    String example = 'examples/card.dart',
    String? version,
  }) => [
    'template',
    'create',
    output,
    '--from-skills',
    skill,
    '--example',
    example,
    if (version != null) ...['--skill-version', version],
    '--replace',
    'class_name=CardTemplate',
  ];

  const manifest = '''
---
name: catalog
description: Example templates for a catalog fixture.
---
Unselected skill instructions.
''';
  const activeExample = '''
class CardTemplate {
  static const origin = 'active_fixture';
}
''';

  test(
    'file review binds raw bytes, source, profile and output before journaling',
    () async {
      const config = 'schema_version: 1\nprofile: minimal\n';
      final configuration = write('devkit.yaml', config);
      final source = write('lib/card.dart', activeExample);
      write('lib/other.dart', activeExample);
      const args = [
        'template',
        'extract',
        'lib/card.dart',
        'card.tmpl',
        '--replace',
        'class_name=CardTemplate',
      ];
      final before = snapshot();
      final plan = (await run([...args, '--dry-run'], 0))['data'] as Map;
      expect(
        plan['source_sha256'],
        sha256.convert(source.readAsBytesSync()).toString(),
      );
      expect(plan['variables'], ['class_name']);
      expect(snapshot(), before);
      final approval = ['--expect-plan', plan['plan_sha256'] as String];
      final approved = [...args, ...approval];
      Future<void> refuse(List<String> command) async {
        final baseline = snapshot();
        final error = await run(command, 2);
        expect(jsonEncode(error), isNot(contains('CardTemplate')));
        expect(snapshot(), baseline);
      }

      for (final command in [
        [...approved, '--dry-run'],
        [...approved, ...approval],
        [...args, '--expect-plan', 'invalid'],
        [...approved]..[2] = 'lib/other.dart',
        [...approved]..[3] = 'other.tmpl',
        [...approved]..[5] = 'other_name=CardTemplate',
      ]) {
        await refuse(command);
      }

      source.writeAsStringSync('\uFEFF$activeExample');
      final updated = (await run([...args, '--dry-run'], 0))['data'] as Map;
      expect(updated['sha256'], plan['sha256']);
      expect(updated['source_sha256'], isNot(plan['source_sha256']));
      await refuse(approved);
      source.writeAsStringSync(activeExample);
      configuration.writeAsStringSync(config.replaceFirst('minimal', 'custom'));
      await refuse(approved);
      configuration.writeAsStringSync(config);
      expect(snapshot(), before);

      final result = (await run(approved, 0))['data'] as Map;
      expect(result['plan_sha256'], plan['plan_sha256']);
      expect(result['sha256'], plan['sha256']);
      final journal = await run([
        'transaction',
        'inspect',
        result['transaction_id'] as String,
      ], 0);
      expect(journal['data']['status'], 'complete');
      await refuse(approved);
    },
  );

  test(
    'skill approval rejects equivalent local and reselected examples',
    () async {
      await run(['init'], 0);
      for (final skill in ['catalog', 'alternate']) {
        write(
          'skills/$skill/SKILL.md',
          manifest.replaceFirst('name: catalog', 'name: $skill'),
        );
        write('skills/$skill/examples/card.dart', activeExample);
      }
      const target = 'out.tmpl';
      final args = createFromSkill(target);
      final before = snapshot();
      final plan = (await run([...args, '--dry-run'], 0))['data'] as Map;
      final approval = ['--expect-plan', plan['plan_sha256'] as String];
      for (final changed in [
        createFromSkill(target, skill: 'alternate'),
        [
          'template',
          'extract',
          'skills/catalog/examples/card.dart',
          target,
          '--replace',
          'class_name=CardTemplate',
        ],
      ]) {
        final other = (await run([...changed, '--dry-run'], 0))['data'] as Map;
        expect(other['sha256'], plan['sha256']);
        expect(other['source_sha256'], plan['source_sha256']);
        final result = await run([...changed, ...approval], 2);
        expect(jsonEncode(result), contains('reviewed plan'));
        expect(snapshot(), before);
      }
      final result = (await run([...args, ...approval], 0))['data'] as Map;
      expect(result['plan_sha256'], plan['plan_sha256']);
      expect(jsonEncode(result), isNot(contains('active_fixture')));
      expect(
        File(p.join(root.path, target)).readAsStringSync(),
        activeExample.replaceFirst('CardTemplate', '{{class_name}}'),
      );
    },
  );

  test(
    'screens links and selectors before publishing file or skill templates',
    () async {
      await run(['init'], 0);
      write('skills/catalog/SKILL.md', manifest);
      const local = [
        'template',
        'extract',
        'lib/card.dart',
        'out.source',
        '--replace',
        'class_name=CardTemplate',
      ];
      final token = 'ghp_${'a' * 36}';
      const marker = 'never_disclose';
      Future<void> refuse(List<String> command) async {
        final before = snapshot();
        for (final options in [
          <String>['--dry-run'],
          <String>[],
        ]) {
          final report = jsonEncode(await run([...command, ...options], 2));
          expect(report, isNot(contains(token)));
          expect(report, isNot(contains(marker)));
          expect(snapshot(), before);
        }
      }

      for (final link in [
        'https://user:$marker@example.invalid/card',
        'https://example.invalid/card?access_token=$marker',
      ]) {
        final text = "$activeExample\nconst endpoint = '$link';\n";
        write('lib/card.dart', text);
        write('skills/catalog/examples/card.dart', text);
        await refuse(local);
        await refuse(createFromSkill('out.source'));
      }
      write('lib/card.dart', activeExample);
      write('skills/catalog/examples/card.dart', activeExample);
      for (final command in [
        [...local]..[2] = '../$token.dart',
        [...local]..[3] = 'templates/$token.source',
        [...local]..[3] = '.DevKit/skills/new.source',
        [...local]..[3] = '.git/config',
        [...local]..[3] = 'pubspec.yaml',
        [...local]..[5] = '$token=CardTemplate',
        [...local]..[5] = 'label__text=CardTemplate',
        [...local]..[5] = 'label_=CardTemplate',
        createFromSkill('.devkit/skills/catalog/extra.source'),
        createFromSkill('out.source', skill: token),
      ]) {
        await refuse(command);
      }
    },
  );

  test(
    'rejects duplicate skill selectors instead of using the last one',
    () async {
      await run(['init'], 0);
      write('skills/catalog/SKILL.md', manifest);
      write('skills/catalog/examples/card.dart', activeExample);
      final before = snapshot();
      for (final option in ['--from-skills', '--example', '--skill-version']) {
        final args = createFromSkill('out.source');
        args.insertAll(3, [option, 'unavailable']);
        if (option == '--skill-version') args.addAll([option, '1.0.0']);
        final result = await run(args, 2);
        expect(jsonEncode(result), contains('one skill'));
        expect(snapshot(), before);
      }
    },
  );

  test(
    'creates from the active example or the exact managed version',
    () async {
      await run(['init'], 0);
      const version = '1.2.3-rc.1';
      write('skills/catalog/SKILL.md', manifest);
      write('skills/catalog/examples/card.dart', activeExample);
      write(
        'incoming/catalog/SKILL.md',
        manifest.replaceFirst(
          '\n---\nUnselected',
          '\nmetadata: {version: $version}\n---\nUnselected',
        ),
      );
      write(
        'incoming/catalog/examples/card.dart',
        activeExample.replaceFirst('active_fixture', 'managed_fixture'),
      );
      await run(['skill', 'add', 'incoming/catalog', '--versioned'], 0);
      final before = snapshot();
      await run(createFromSkill('alias.source', version: '1.2.3-RC.1'), 2);
      expect(snapshot(), before);

      const activeOutput = 'active.source';
      await run(createFromSkill(activeOutput), 0);
      final active = File(p.join(root.path, activeOutput));
      expect(
        active.readAsStringSync(),
        activeExample.replaceFirst('CardTemplate', '{{class_name}}'),
      );

      const managedOutput = 'managed.source';
      final command = createFromSkill(managedOutput, version: version);
      final activeCreated = snapshot();
      final preview = (await run([...command, '--dry-run'], 0))['data'] as Map;
      expect(preview['dry_run'], isTrue);
      expect(preview['files'], [managedOutput]);
      expect(snapshot(), activeCreated);

      final receipt = (await run(command, 0))['data'] as Map;
      final managed = File(p.join(root.path, managedOutput));
      expect(receipt['sha256'], preview['sha256']);
      expect(receipt['sha256'], {
        managedOutput: sha256.convert(managed.readAsBytesSync()).toString(),
      });
      expect(
        managed.readAsStringSync(),
        activeExample
            .replaceFirst('CardTemplate', '{{class_name}}')
            .replaceFirst('active_fixture', 'managed_fixture'),
      );
      expect(jsonEncode(receipt), isNot(contains('managed_fixture')));
      expect(
        snapshot()
          ..remove(activeOutput)
          ..remove(managedOutput),
        before,
      );

      write('devkit.yaml', '''
schema_version: 1
profile: minimal
generators:
  from_skill: {template: $managedOutput, output: lib, naming: '{{name}}.dart'}
''');
      await run(['make', 'from_skill', 'card'], 0);
      expect(
        File(p.join(root.path, 'lib', 'card.dart')).readAsStringSync(),
        activeExample
            .replaceFirst('CardTemplate', 'Card')
            .replaceFirst('active_fixture', 'managed_fixture'),
      );
    },
  );

  test(
    'reviewed skill template survives pinned registration and source removal',
    () async {
      await run(['init'], 0);
      write('skills/catalog/SKILL.md', manifest);
      final example = write('skills/catalog/examples/card.dart', activeExample);

      Future<Map> reviewed(List<String> args) async {
        final before = snapshot();
        final plan = (await run([...args, '--dry-run'], 0))['data'] as Map;
        expect(snapshot(), before);
        final receipt =
            (await run([
                  ...args,
                  '--expect-plan',
                  plan['plan_sha256'] as String,
                ], 0))['data']
                as Map;
        expect(receipt['sha256'], plan['sha256']);
        expect(receipt['transaction_id'], isNotNull);
        return receipt;
      }

      const template = 'card.source';
      const draft = 'draft.json';
      const version = '1.2.3';
      final extracted = await reviewed([
        ...createFromSkill(template),
        '--replace',
        'source_label=active_fixture',
      ]);
      final digest = extracted['sha256'][template];
      final captured = File(p.join(root.path, template));
      expect(
        captured.readAsStringSync(),
        activeExample
            .replaceFirst('CardTemplate', '{{class_name}}')
            .replaceFirst('active_fixture', '{{source_label}}'),
      );
      await run([
        'generator',
        'create',
        'card',
        draft,
        '--template',
        template,
        '--output',
        'lib',
        '--naming',
        '{{name}}.dart',
        '--input',
        'source_label',
        '--template-version',
        version,
      ], 0);
      example.deleteSync();
      captured.deleteSync();

      const register = ['generator', 'import', draft];
      final review = (await run([...register, '--dry-run'], 0))['data'] as Map;
      await run([
        ...register,
        for (final key in ['baseline', 'candidate', 'generator']) ...[
          '--expect-$key',
          review['${key}_sha256'] as String,
        ],
      ], 0);
      File(p.join(root.path, draft)).deleteSync();
      final validated = await run(['template', 'validate', 'card'], 0);
      final definition = validated['data']['template'] as Map;
      expect(definition['template_version'], version);
      expect(definition['template_sha256'], digest);

      const generate = ['make', 'card', 'book_review', '--journal'];
      final before = snapshot();
      await run(generate, 2);
      expect(snapshot(), before);
      final receipt = await reviewed([
        ...generate,
        '--var',
        'source_label=Reading list',
      ]);
      const golden =
          "class BookReview {\n  static const origin = 'Reading list';\n}\n";
      expect(
        File(p.join(root.path, 'lib', 'book_review.dart')).readAsStringSync(),
        golden,
      );
      expect(receipt['sha256'], {
        'lib/book_review.dart': sha256.convert(utf8.encode(golden)).toString(),
      });
    },
    skip: !ConfigEditWriter.isSupported,
  );

  test(
    'requires scoped skill examples and ordinary create protections',
    () async {
      await run(['init', '--protect', 'protected'], 0);
      write('skills/catalog/SKILL.md', manifest);
      write('skills/catalog/examples/card.dart', activeExample);
      write('skills/catalog/scripts/card.dart', activeExample);
      write('existing.source', 'Preserve this file.');
      final before = snapshot();

      for (final args in [
        createFromSkill('output.source', skill: 'missing'),
        createFromSkill('output.source', version: '1.2.3'),
        createFromSkill('output.source', version: '^1.2.3'),
        createFromSkill('output.source', example: 'examples/missing.dart'),
        createFromSkill('output.source', example: 'examples/Card.dart'),
        createFromSkill('output.source', example: 'scripts/card.dart'),
        createFromSkill(
          'output.source',
          example: 'examples/../scripts/card.dart',
        ),
        createFromSkill('protected/output.source'),
        createFromSkill('existing.source'),
      ]) {
        await run(args, 2);
      }
      expect(snapshot(), before);
    },
  );

  test(
    'rejects a linked skill example',
    () async {
      await run(['init'], 0);
      write('skills/catalog/SKILL.md', manifest);
      final source = write('skills/catalog/scripts/card.dart', activeExample);
      final examples = Directory(
        p.join(root.path, 'skills', 'catalog', 'examples'),
      )..createSync();
      Link(p.join(examples.path, 'card.dart')).createSync(source.path);
      final before = snapshot();

      await run(createFromSkill('output.source'), 2);
      expect(snapshot(), before);
    },
    skip: Platform.isWindows
        ? 'Creating symbolic links may require privileges.'
        : false,
  );
}
