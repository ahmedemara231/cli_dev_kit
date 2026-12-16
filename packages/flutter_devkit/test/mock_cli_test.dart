import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;
  setUp(() => root = Directory.systemTemp.createTempSync('devkit-mock-cli-'));
  tearDown(() => root.deleteSync(recursive: true));

  Future<Map<String, dynamic>> run(
    List<String> args,
    int expected, {
    bool mock = true,
  }) async {
    final output = StringBuffer();
    final errors = StringBuffer();
    final code = await DevKitCli(stdout: output, stderr: errors).run([
      '--project',
      root.path,
      '--json',
      '--offline',
      '--no-ai',
      if (mock) 'mock',
      ...args,
    ]);
    final result = jsonDecode(output.toString()) as Map<String, dynamic>;
    expect(code, expected, reason: result.toString());
    expect(errors.toString(), isEmpty);
    return result;
  }

  test('generates deterministic local success and empty fixtures', () async {
    File(p.join(root.path, 'schema.yaml')).writeAsStringSync('''
type: array
items:
  type: object
  required: [label, quantity]
  properties:
    label:
      type: string
      maxLength: 16
      example: fixture_input_value
    quantity:
      type: integer
      minimum: 1
      maximum: 8
''');
    const args = ['generate', 'schema.yaml', '--seed', '17'];
    final first = (await run(args, 0))['data'] as Map;
    final second = (await run(args, 0))['data'] as Map;
    expect(first, second);
    expect(first['synthetic'], isTrue);
    expect(first['assumptions'], {
      'undeclared_constraints': 'unknown',
      'service_behavior': 'unknown',
    });
    expect(first['seed'], 17);
    final fixture = first['fixture'] as List;
    expect(fixture, isNotEmpty);
    final data = fixture.first as Map;
    expect(data.keys, unorderedEquals(['label', 'quantity']));
    expect(data['quantity'], inInclusiveRange(1, 8));
    expect(data['label'], isNot('fixture_input_value'));
    final empty = await run([
      'generate',
      'schema.yaml',
      '--scenario',
      'empty',
    ], 0);
    expect(empty['data']['fixture'], isEmpty);
    expect(root.listSync(), hasLength(1));
  });

  test('rejects unsafe schema locations and invalid options', () async {
    await run(['generate', '../outside.yaml'], 2);
    await run(['generate', 'schema.yaml', '--seed', 'NaN'], 2);
    await run(['generate', 'schema.yaml', '--scenario', 'unknown'], 2);
    expect(root.listSync(), isEmpty);
  });

  test('omits an explicitly selected optional standalone property', () async {
    final source = File(p.join(root.path, 'object.yaml'))
      ..writeAsStringSync('''
type: object
additionalProperties: false
required: [record]
properties:
  record:
    type: object
    required: [label]
    properties:
      label: {type: string, minLength: 14, maxLength: 14}
  note:
    type: string
    default: withheld_optional_default
    example: withheld_optional_example
  access_token: {type: string}
  internalNote: {type: string, x-sensitive: true}
''');
    final original = source.readAsBytesSync();
    const success = ['generate', 'object.yaml', '--seed', '27'];
    const scenario = [...success, '--scenario', 'missing_optional'];
    const command = [...scenario, '--omit-property', 'note'];
    final baseline = (await run(success, 0))['data'] as Map;
    final report = await run(command, 0);
    final data = report['data'];
    expect(data, {
      ...baseline,
      'scenario': 'missing_optional',
      'omitted_property': 'note',
    });
    expect(data['synthetic'], isTrue);
    expect((data['fixture'] as Map).keys, ['record']);
    expect(
      data['fixture']['record']['label'],
      matches(r'^synthetic_[0-9a-f]{4}$'),
    );
    expect(data['source'], {
      'format': 'standalone_schema',
      'path': 'object.yaml',
      'sha256': sha256.convert(original).toString(),
    });
    expect(jsonEncode(report), isNot(contains('withheld_optional_')));
    expect((await run(command, 0))['data'], data);

    await run(scenario, 2);
    await run([...success, '--omit-property', 'note'], 2);
    await run([...command, '--stored'], 2);
    for (final property in [
      'unknown',
      'record',
      'access_token',
      'internalNote',
    ]) {
      final rejected = await run([...scenario, '--omit-property', property], 2);
      expect(jsonEncode(rejected), isNot(contains(property)));
    }
    expect(source.readAsBytesSync(), original);

    File(p.join(root.path, 'array.yaml')).writeAsStringSync('''
type: array
items:
  type: object
  properties:
    note: {type: string}
''');
    await run([
      'generate',
      'array.yaml',
      '--scenario',
      'missing_optional',
      '--omit-property',
      'note',
    ], 2);
  });

  test('opts into exact recorded feature list presentation for either API selection', () async {
    await run(['init'], 0, mock: false);
    File(p.join(root.path, 'pubspec.yaml')).writeAsStringSync(
      'name: fixture\ndependencies:\n  flutter:\n    sdk: flutter\n',
    );
    final contract = File(p.join(root.path, 'display.yaml'))
      ..writeAsStringSync('''
openapi: 3.1.0
paths:
  /items:
    get:
      operationId: listItems
      x-devkit-presentation: {titleField: legacyLabel}
      responses:
        '200':
          content:
            application/json:
              schema:
                type: array
                items:
                  type: object
                  required: [legacyLabel, featureLabel, count]
                  properties:
                    legacyLabel: {type: string}
                    featureLabel: {type: string}
                    count: {type: integer, minimum: 7, maximum: 7}
                    details: {type: object}
''');
    final originalHash = sha256.convert(contract.readAsBytesSync()).toString();
    await run(['api', 'import', 'display.yaml'], 0, mock: false);
    contract.renameSync(p.join(root.path, 'display.archive'));
    final record = File(
      p.join(root.path, '.devkit', 'contracts', 'display.json'),
    );
    final recordBytes = record.readAsBytesSync();
    const featurePath = '.devkit/features/catalog/inventory.yaml';
    final feature = File(p.joinAll([root.path, ...featurePath.split('/')]))
      ..parent.createSync(recursive: true);
    const presentation = {
      'type': 'list',
      'title_field': 'featureLabel',
      'subtitle_field': 'count',
    };
    void writeFeature(Object? data, {int version = 9}) =>
        feature.writeAsStringSync('''
schema_version: $version
scope: catalog
name: inventory
type: read
profile: null
profile_version: null
requirements: [Show inventory.]
acceptance: [Show synthetic inventory.]
navigation: null
permissions: null
apis: [{id: inventory, contract: display, operation: listItems}]
business_rules: null
related_features: null
tests: null
skill_versions: null
rule_versions: null
${version >= 9 ? 'presentation: ${jsonEncode(data)}' : ''}
''');
    Map<String, String> snapshot() => {
      for (final file in root.listSync(recursive: true).whereType<File>())
        file.path: base64Encode(file.readAsBytesSync()),
    };
    const preview = ['preview', 'catalog', 'inventory'];
    const explicit = [
      ...preview,
      '--contract',
      'display',
      '--operation',
      'listItems',
    ];
    const manual = [...explicit, '--status', '200'];
    const recorded = [
      ...preview,
      '--api-binding',
      'inventory',
      '--status',
      '200',
    ];
    const optIn = '--feature-presentation';
    writeFeature(presentation, version: 8);
    final legacyShape = snapshot();
    await run([...manual, optIn], 2, mock: false);
    expect(snapshot(), legacyShape);
    for (final invalid in [
      null,
      {...presentation, 'type': null},
      {
        ...presentation,
        'fields': {
          'count': {'visible': false},
        },
      },
      {...presentation, 'title_field': 'details'},
      {...presentation, 'title_field': 'missing'},
    ]) {
      writeFeature(invalid);
      final before = snapshot();
      await run([...recorded, optIn], 2, mock: false);
      expect(snapshot(), before);
    }
    writeFeature(presentation);
    final before = snapshot();
    await run([...explicit, '--kind', 'form', optIn], 2, mock: false);
    final legacy =
        (await run(['--dry-run', ...manual], 0, mock: false))['data'] as Map;
    final chosen =
        (await run(['--dry-run', ...manual, optIn], 0, mock: false))['data']
            as Map;
    final bound = (await run(
      ['--dry-run', ...recorded, optIn],
      0,
      mock: false,
    ))['data'];
    expect(bound, {
      ...chosen,
      'selection': 'recorded_api_binding',
      'api_binding': 'inventory',
    });
    expect(chosen['presentation'], {
      'source': 'feature_specification',
      'title_field': 'featureLabel',
      'subtitle_field': 'count',
    });
    expect(chosen['feature']['path'], featurePath);
    expect(
      chosen['feature']['sha256'],
      sha256.convert(feature.readAsBytesSync()).toString(),
    );
    expect(chosen['source']['sha256'], sha256.convert(recordBytes).toString());
    expect(chosen['source']['original_source']['sha256'], originalHash);
    expect(legacy.containsKey('presentation'), isFalse);
    expect(chosen['sha256'], isNot(legacy['sha256']));
    expect(snapshot(), before);
    expect(Directory(p.join(root.path, 'tool')).existsSync(), isFalse);

    final emitted = (await run([...recorded, optIn], 0, mock: false))['data'];
    expect(emitted, {...bound as Map, 'dry_run': false});
    final output = File(
      p.joinAll([root.path, ...(emitted['entrypoint'] as String).split('/')]),
    );
    expect(
      sha256.convert(output.readAsBytesSync()).toString(),
      chosen['sha256'][emitted['entrypoint']],
    );
    expect(output.readAsStringSync(), contains('featureLabel'));
    expect(output.readAsStringSync(), isNot(contains('legacyLabel')));
    expect(snapshot(), {
      ...before,
      output.path: base64Encode(output.readAsBytesSync()),
    });
  });

  test(
    'previews only a selected active Flutter feature in a guarded tool file',
    () async {
      File write(String path, String text) {
        final file = File(p.join(root.path, path));
        file.parent.createSync(recursive: true);
        return file..writeAsStringSync(text);
      }

      await run(['init'], 0, mock: false);
      final manifest = write(
        'pubspec.yaml',
        'name: test_app\ndependencies:\n  flutter:\n    sdk: flutter\n',
      );
      final main = write('lib/main.dart', 'void main() {}\n');
      write('feature.yaml', '''
schema_version: 1
scope: catalog
name: inventory
type: read
requirements: [Review synthetic fixture states.]
acceptance: [Preview is runnable.]
unknowns: []
pending_enhancements: []
''');
      await run(['feature', 'import', 'feature.yaml'], 0, mock: false);
      final contract = write('preview.yaml', '''
openapi: 3.1.0
paths:
  /items:
    get:
      operationId: listItems
      x-devkit-presentation: {titleField: label}
      responses:
        '200':
          content:
            application/json:
              schema:
                type: array
                minItems: 1
                items:
                  type: object
                  required: [label, privateNote]
                  properties:
                    label: {type: string, example: withheld_source_label}
                    privateNote: {type: string}
    post:
      operationId: createItem
      requestBody:
        content:
          application/json:
            schema:
              type: object
              required: [label, quantity]
              properties:
                label:
                  type: string
                  minLength: 3
                  default: withheld_default_label
                  example: withheld_form_example
                quantity: {type: integer, minimum: 1, maximum: 4, default: 2}
                category:
                  type: string
                  minLength: 17
                  maxLength: 17
                  enum: [x, withheld_choice_a, withheld_choice_b, withheld_choice_long]
                  default: withheld_choice_a
                  example: withheld_choice_b
      responses:
        '201': {}
    put:
      operationId: replaceItem
      requestBody:
        content:
          application/json:
            schema:
              type: object
              required: [category]
              properties:
                category: {type: string, minLength: 40, enum: [withheld_choice]}
      responses:
        '200': {}
    patch:
      operationId: oversizedChoices
      requestBody:
        content:
          application/json:
            schema:
              type: object
              required: [category]
              properties:
                category: {type: string, enum: ${jsonEncode(List.generate(65, (index) => 'withheld_choice_$index'))}}
      responses:
        '200': {}
''');
      final sourceHash = sha256.convert(contract.readAsBytesSync()).toString();
      await run(['api', 'import', 'preview.yaml'], 0, mock: false);
      contract.renameSync(p.join(root.path, 'preview.archive'));
      const args = [
        'preview',
        'catalog',
        'inventory',
        '--contract',
        'preview',
        '--operation',
        'listItems',
        '--status',
        '200',
      ];
      const target = 'tool/devkit_preview/catalog/inventory_preview.dart';
      final config = File(p.join(root.path, 'devkit.yaml'));
      final originalConfig = config.readAsStringSync();
      config.writeAsStringSync(
        originalConfig.replaceFirst(
          'protected_paths: []',
          'protected_paths: [tool/devkit_preview]',
        ),
      );
      await run(['--dry-run', ...args], 2, mock: false);
      config.writeAsStringSync(originalConfig);
      final tool = Directory(p.join(root.path, 'tool'));
      final planned = (await run(
        ['--dry-run', ...args],
        0,
        mock: false,
      ))['data'];
      expect(tool.existsSync(), isFalse);
      expect(planned['entrypoint'], target);
      expect(planned['files'], [target]);
      expect(planned['scenarios'], [
        'success',
        'loading',
        'error',
        'refresh_failure',
      ]);
      expect(planned['selection'], 'caller_selected');
      expect(planned['source']['original_source']['sha256'], sourceHash);
      final manifestBefore = manifest.readAsBytesSync();
      final mainBefore = main.readAsBytesSync();
      final applied = (await run(args, 0, mock: false))['data'];
      expect(applied['sha256'], planned['sha256']);
      final output = File(p.join(root.path, target));
      final bytes = output.readAsBytesSync();
      expect(sha256.convert(bytes).toString(), planned['sha256'][target]);
      expect(
        utf8.decode(bytes),
        isNot(matches('withheld_source_label|privateNote|_Scenario.empty')),
      );
      await run(args, 2, mock: false);
      expect(output.readAsBytesSync(), bytes);

      const formArgs = [
        'preview',
        'catalog',
        'inventory',
        '--kind',
        'form',
        '--contract',
        'preview',
        '--operation',
      ];
      final invalid = await run([...formArgs, 'replaceItem'], 2, mock: false);
      expect(jsonEncode(invalid), isNot(contains('withheld_choice')));
      final oversized = await run(
        [...formArgs, 'oversizedChoices'],
        2,
        mock: false,
      );
      expect(jsonEncode(oversized), isNot(contains('withheld_choice')));
      await run([...formArgs, 'listItems'], 2, mock: false);
      await run([...formArgs, 'createItem', '--status', '201'], 2, mock: false);
      await run([...formArgs, 'createItem', '--seed', '3'], 2, mock: false);
      final form = (await run(
        [...formArgs, 'createItem'],
        0,
        mock: false,
      ))['data'];
      const formTarget =
          'tool/devkit_preview/catalog/inventory_form_preview.dart';
      expect(form['files'], [formTarget]);
      expect(form['submission'], 'simulated');
      expect(form['scenarios'], ['validation', 'success', 'error']);
      expect(form['source']['original_source']['sha256'], sourceHash);
      final generatedForm = File(p.join(root.path, formTarget))
          .readAsStringSync();
      expect(generatedForm, contains('Option 1'));
      expect(generatedForm, contains('Option 2'));
      expect(generatedForm, isNot(contains('Option 3')));
      expect(
        generatedForm,
        isNot(
          matches(
            'withheld_default|withheld_form_example|withheld_choice|defaultValue: 2',
          ),
        ),
      );
      expect(manifest.readAsBytesSync(), manifestBefore);
      expect(main.readAsBytesSync(), mainBefore);
    },
  );

  test(
    'generates declared numeric boundaries for required local fields',
    () async {
      final source = File(p.join(root.path, 'object.yaml'))
        ..writeAsStringSync('''
type: object
required: [quantity, ratio, label, oneSided, available]
properties:
  quantity: {type: integer, minimum: -2.4, maximum: 6.9}
  ratio: {type: number, minimum: -0.25, maximum: 0.75}
  label: {type: string, minLength: 12, maxLength: 12}
  oneSided: {type: number, minimum: 0}
  available: {type: boolean}
  optional: {type: number, minimum: 0, maximum: 1}
''');
      final bytes = source.readAsBytesSync();
      const generate = ['generate', 'object.yaml', '--seed', '27'];
      const boundary = [...generate, '--scenario', 'boundary'];
      final success = (await run(generate, 0))['data']['fixture'] as Map;
      for (final (property, bound, value) in [
        ('quantity', 'minimum', -2),
        ('quantity', 'maximum', 6),
        ('ratio', 'minimum', -0.25),
        ('ratio', 'maximum', 0.75),
        ('oneSided', 'minimum', 0),
      ]) {
        final args = [...boundary, '--bound', bound, '--property', property];
        final data = (await run(args, 0))['data'];
        expect(data['synthetic'], isTrue);
        expect(data['scenario'], 'boundary');
        expect(data['boundary'], {'bound': bound, 'property': property});
        expect(data['source'], {
          'format': 'standalone_schema',
          'path': 'object.yaml',
          'sha256': sha256.convert(bytes).toString(),
        });
        expect(data['fixture'], {...success, property: value});
        expect((await run(args, 0))['data'], data);
      }
      await run([...boundary, '--property', 'quantity'], 2);
      await run([...boundary, '--bound', 'minimum'], 2);
      for (final property in ['optional', 'oneSided', 'available']) {
        await run([
          ...boundary,
          '--bound',
          'maximum',
          '--property',
          property,
        ], 2);
      }
      expect(source.readAsBytesSync(), bytes);

      source.writeAsStringSync('''
type: object
required: [quantity]
properties:
  quantity: {type: integer, minimum: 6, maximum: 2}
''');
      await run([
        ...boundary,
        '--bound',
        'minimum',
        '--property',
        'quantity',
      ], 2);
    },
  );

  test('generates only admissible numeric and boolean enum values', () async {
    final source = File(p.join(root.path, 'enum.yaml'))
      ..writeAsStringSync('''
type: object
required: [count, ratio, available]
properties:
  count: {type: integer, minimum: 1, maximum: 8, enum: [6, 2.5, 3.0, 0, 9, false]}
  ratio: {type: number, minimum: -1, maximum: 2, enum: [1.5, -0.25, -2, 3, true]}
  available: {type: boolean, enum: [null, false, 1]}
''');
    final bytes = source.readAsBytesSync();
    const generate = ['generate', 'enum.yaml', '--seed'];
    for (final seed in ['4', '17', '27']) {
      final args = [...generate, seed];
      final data = (await run(args, 0))['data'];
      final fixture = data['fixture'];
      expect(fixture['count'], allOf(isA<int>(), isIn([3, 6])));
      expect(fixture['ratio'], isIn([-0.25, 1.5]));
      expect(fixture['available'], isFalse);
      expect(data['source']['sha256'], sha256.convert(bytes).toString());
      expect((await run(args, 0))['data'], data);
      for (final (property, bound, endpoint) in [
        ('count', 'minimum', 3),
        ('count', 'maximum', 6),
        ('ratio', 'minimum', -0.25),
        ('ratio', 'maximum', 1.5),
      ]) {
        final boundary = (await run([
          ...args,
          '--scenario',
          'boundary',
          '--bound',
          bound,
          '--property',
          property,
        ], 0))['data'];
        expect(boundary['fixture'], {...fixture as Map, property: endpoint});
      }
    }
    expect(source.readAsBytesSync(), bytes);

    for (final declaration in [
      {'type': 'integer', 'enum': []},
      {'type': 'integer', 'enum': List.generate(65, (index) => index)},
      {
        'type': 'integer',
        'enum': [2, 2],
      },
      {
        'type': 'integer',
        'minimum': 5,
        'enum': [2, 5.5, true],
      },
      {
        'type': 'boolean',
        'enum': [null, 1, 'true'],
      },
      {
        'type': 'string',
        'pattern': '^withheld',
        'enum': ['withheld_enum_literal'],
      },
    ]) {
      source.writeAsStringSync(
        jsonEncode({
          'type': 'object',
          'required': ['choice'],
          'properties': {'choice': declaration},
        }),
      );
      final rejected = await run([...generate, '27'], 2);
      expect(jsonEncode(rejected), isNot(contains('withheld_enum_literal')));
    }
  });

  test('generates safe string enums using declared rune lengths', () async {
    final credential = 'ghp_${'x' * 40}';
    final source = File(p.join(root.path, 'strings.json'));
    void save(List<String> choices) => source.writeAsStringSync(
      jsonEncode({
        'type': 'object',
        'required': ['label', 'count'],
        'properties': {
          'label': {
            'type': 'string',
            'minLength': 2,
            'maxLength': 64,
            'enum': choices,
          },
          'count': {'type': 'integer', 'minimum': 1, 'maximum': 100},
        },
      }),
    );

    save(['🚀', '界abc', '🚀a', credential, 'z' * 65]);
    final bytes = source.readAsBytesSync();
    const generate = ['generate', 'strings.json', '--seed'];
    for (final seed in ['4', '17', '27']) {
      final args = [...generate, seed];
      final report = await run(args, 0);
      final data = report['data'];
      final fixture = data['fixture'] as Map;
      expect(fixture['label'], isIn(['界abc', '🚀a']));
      expect(jsonEncode(report), isNot(contains(credential)));
      expect(data['source']['sha256'], sha256.convert(bytes).toString());
      expect((await run(args, 0))['data'], data);
      for (final (bound, endpoint) in [
        ('minimum', '🚀a'),
        ('maximum', '界abc'),
      ]) {
        final boundary = (await run([
          ...args,
          '--scenario',
          'boundary',
          '--bound',
          bound,
          '--property',
          'label',
        ], 0))['data'];
        expect(boundary['fixture'], {...fixture, 'label': endpoint});
      }
    }
    expect(source.readAsBytesSync(), bytes);
    save(['🚀', credential]);
    expect(
      jsonEncode(await run([...generate, '27'], 2)),
      isNot(contains(credential)),
    );
  });

  test('generates bounded short and long synthetic string values', () async {
    final file = File(p.join(root.path, 'text.yaml'));
    void writeSchema(String limits) => file.writeAsStringSync('''
type: object
required: [body, count]
properties:
  body: {type: string, $limits}
  count: {type: integer, minimum: 3, maximum: 3}
''');
    writeSchema('minLength: 0, maxLength: 1024, example: withheld_sample');
    final bytes = file.readAsBytesSync();
    const command = [
      'generate',
      'text.yaml',
      '--scenario',
      'boundary',
      '--property',
      'body',
      '--seed',
      '12',
      '--bound',
    ];
    final minimum = (await run([...command, 'minimum'], 0))['data'];
    expect(minimum['fixture'], {'body': '', 'count': 3});
    final maximum = (await run([...command, 'maximum'], 0))['data'];
    expect(maximum['fixture']['body'], hasLength(1024));
    expect(maximum['fixture']['count'], 3);
    expect(maximum['boundary'], {'bound': 'maximum', 'property': 'body'});
    expect(maximum['source']['sha256'], sha256.convert(bytes).toString());
    expect(jsonEncode(maximum), isNot(contains('withheld_sample')));
    expect((await run([...command, 'maximum'], 0))['data'], maximum);
    expect(file.readAsBytesSync(), bytes);
    for (final limits in [
      'minLength: 0',
      'maxLength: 1025',
      'minLength: 3, maxLength: 2',
    ]) {
      writeSchema(limits);
      await run([...command, 'maximum'], 2);
    }
  });

  test(
    'generates declared root array boundaries within fixture limits',
    () async {
      final source = File(p.join(root.path, 'array.yaml'));
      void writeSchema(String bounds) => source.writeAsStringSync('''
type: array
$bounds
items:
  type: object
  required: [label]
  properties:
    label: {type: string, minLength: 12, maxLength: 12}
''');
      writeSchema('minItems: 0\nmaxItems: 2');
      final bytes = source.readAsBytesSync();
      const generate = ['generate', 'array.yaml', '--seed', '27'];
      const boundary = [...generate, '--scenario', 'boundary', '--bound'];
      final success = (await run(generate, 0))['data']['fixture'] as List;
      final minimum = (await run([...boundary, 'minimum'], 0))['data'];
      expect(minimum['fixture'], isEmpty);
      expect(minimum['boundary'], {'bound': 'minimum'});
      final maximum = (await run([...boundary, 'maximum'], 0))['data'];
      final rows = maximum['fixture'] as List;
      expect(rows, hasLength(2));
      expect(rows.first, success.single);
      expect(maximum['boundary'], {'bound': 'maximum'});
      expect(maximum['source']['sha256'], sha256.convert(bytes).toString());
      await run([...boundary, 'maximum', '--property', 'label'], 2);
      expect(source.readAsBytesSync(), bytes);

      writeSchema('maxItems: 0');
      await run([...boundary, 'minimum'], 2);
      expect(
        (await run([...boundary, 'maximum'], 0))['data']['fixture'],
        isEmpty,
      );
      writeSchema('minItems: 3\nmaxItems: 2');
      await run([...boundary, 'maximum'], 2);
      writeSchema('minItems: 0\nmaxItems: 33');
      await run([...boundary, 'maximum'], 2);
    },
  );

  test(
    'generates a scoped error fixture from the exact stored OpenAPI record',
    () async {
      final file = File(p.join(root.path, 'contract.yaml'))
        ..writeAsStringSync(r'''
openapi: 3.1.0
paths:
  /items:
    get:
      operationId: readItems
      responses:
        '200': {}
        '422': {$ref: '#/components/responses/Invalid'}
        '429':
          content:
            application/problem+json: {schema: {$ref: '#/components/schemas/Problem'}}
            'application/problem+json; profile=hidden_profile': {schema: {$ref: '#/components/schemas/Problem'}}
        '451':
          content:
            application/problem+json: {schema: {$ref: '#/components/schemas/Recursive'}}
        '500':
          content:
            application/problem+json: {schema: {$ref: '#/components/schemas/External'}}
        '503':
          content:
            application/problem+json: {schema: {$ref: '#/components/schemas/Unknown'}}
components:
  responses:
    Invalid:
      content:
        application/problem+json:
          schema: {$ref: '#/components/schemas/Problem'}
  schemas:
    Problem:
      type: object
      required: [code, detail, errors]
      properties:
        code: {$ref: '#/components/schemas/Code'}
        detail: {type: string, example: withheld_error_literal}
        errors:
          type: array
          minItems: 2
          maxItems: 2
          items: {$ref: '#/components/schemas/Entry'}
    Code: {type: integer, minimum: 7, maximum: 7}
    Entry:
      type: object
      required: [code]
      properties:
        code: {$ref: '#/components/schemas/Code'}
    Recursive:
      type: object
      required: [child]
      properties:
        child: {$ref: '#/components/schemas/Recursive'}
    External:
      type: object
      required: [child]
      properties:
        child: {$ref: 'https://example.invalid/withheld_external'}
    Unknown:
      type: object
      required: [child]
      properties:
        child: {$ref: '#/components/schemas/WithheldMissing'}
''');
      final original = sha256.convert(file.readAsBytesSync()).toString();
      await run(['init'], 0, mock: false);
      await run(['api', 'import', 'contract.yaml'], 0, mock: false);
      file.renameSync(p.join(root.path, 'moved.yaml'));
      final record = File(
        p.join(root.path, '.devkit', 'contracts', 'contract.json'),
      );
      final bytes = record.readAsBytesSync();
      const command = [
        'generate',
        'contract',
        '--stored',
        '--scenario',
        'error',
        '--operation',
        'readItems',
        '--media',
        'application/problem+json',
      ];
      final result = await run([...command, '--status', '422'], 0);
      expect(result['data']['fixture']['code'], 7);
      expect(result['data']['fixture']['errors'], [
        {'code': 7},
        {'code': 7},
      ]);
      final repeated = await run([...command, '--status', '422'], 0);
      expect(repeated['data'], result['data']);
      expect(result['data']['synthetic'], true);
      expect(result['data']['source'], {
        'format': 'openapi',
        'path': '.devkit/contracts/contract.json',
        'sha256': sha256.convert(bytes).toString(),
        'original_source': {
          'format': 'openapi',
          'version': '3.1.0',
          'path': 'contract.yaml',
          'sha256': original,
        },
        'operation': 'readItems',
        'response_status': '422',
        'media_type': 'application/problem+json',
      });
      expect(jsonEncode(result), isNot(contains('withheld_error_literal')));
      for (final status in ['200', '429', '451', '499', '500', '503']) {
        final rejected = await run([...command, '--status', status], 2);
        expect(
          jsonEncode(rejected),
          isNot(matches('hidden_profile|withheld_external|WithheldMissing')),
        );
      }
      File(p.join(root.path, 'standalone.yaml')).writeAsStringSync(r'''
type: object
required: [code]
properties:
  code: {$ref: '#/components/schemas/Code'}
''');
      await run(['generate', 'standalone.yaml', '--scenario', 'error'], 2);
      expect(record.readAsBytesSync(), bytes);
    },
  );

  test(
    'generates a fixture from the exact recorded feature API binding',
    () async {
      final contract = File(p.join(root.path, 'inventory_api.yaml'))
        ..writeAsStringSync('''
openapi: 3.1.0
paths:
  /items:
    get:
      operationId: listInventory
      responses:
        '200':
          content:
            application/json:
              schema:
                type: object
                required: [label]
                properties:
                  label: {type: string, minLength: 14, maxLength: 14}
''');
      final draft = File(p.join(root.path, 'feature.yaml'))
        ..writeAsStringSync('''
schema_version: 4
scope: catalog
name: inventory
type: read
profile: null
profile_version: null
requirements: [Show inventory.]
acceptance: [Show seeded inventory.]
navigation: null
permissions: null
apis:
  - {id: list_items, contract: inventory_api, operation: listInventory}
  - {id: incomplete, contract: inventory_api, operation: null}
  - {id: missing_contract, contract: null, operation: listInventory}
  - {id: invalid_operation, contract: inventory_api, operation: anotherOperation}
''');
      final originalBytes = contract.readAsBytesSync();
      await run(['init'], 0, mock: false);
      await run(['api', 'import', 'inventory_api.yaml'], 0, mock: false);
      await run(['feature', 'import', 'feature.yaml'], 0, mock: false);
      contract.renameSync(p.join(root.path, 'inventory_api.archive'));
      draft.renameSync(p.join(root.path, 'feature.archive'));
      const featurePath = '.devkit/features/catalog/inventory.yaml';
      final active = File(p.joinAll([root.path, ...featurePath.split('/')]))
        ..writeAsStringSync('\n', mode: FileMode.append);
      final stored = File(
        p.join(root.path, '.devkit', 'contracts', 'inventory_api.json'),
      );
      Map<String, String> snapshot() => {
        for (final file in root.listSync(recursive: true).whereType<File>())
          file.path: base64Encode(file.readAsBytesSync()),
      };
      final before = snapshot();
      const response = [
        '--status',
        '200',
        '--media',
        'application/json',
        '--seed',
        '27',
      ];
      final direct =
          (await run([
                'generate',
                'inventory_api',
                '--stored',
                '--operation',
                'listInventory',
                ...response,
              ], 0))['data']
              as Map;
      const chosen = [
        'generate',
        'catalog/inventory',
        '--api-binding',
        'list_items',
        ...response,
      ];
      final linked = (await run(chosen, 0))['data'];
      expect(linked, {
        ...direct,
        'feature': {
          'scope': 'catalog',
          'name': 'inventory',
          'path': featurePath,
          'sha256': sha256.convert(active.readAsBytesSync()).toString(),
        },
        'selection': 'recorded_api_binding',
        'api_binding': 'list_items',
      });
      expect(linked['fixture']['label'], matches(r'^synthetic_[0-9a-f]{4}$'));
      expect(linked['source']['path'], '.devkit/contracts/inventory_api.json');
      expect(
        linked['source']['sha256'],
        sha256.convert(stored.readAsBytesSync()).toString(),
      );
      expect(
        linked['source']['original_source']['sha256'],
        sha256.convert(originalBytes).toString(),
      );
      expect((await run(chosen, 0))['data'], linked);

      for (final id in [
        'missing',
        'incomplete',
        'missing_contract',
        'invalid_operation',
      ]) {
        await run([
          'generate',
          'catalog/inventory',
          '--api-binding',
          id,
          ...response,
        ], 2);
      }
      await run([...chosen, '--feature', 'catalog/inventory'], 2);
      await run([...chosen, '--operation', 'listInventory'], 2);
      await run([
        'generate',
        'catalog/not_found',
        '--api-binding',
        'list_items',
        ...response,
      ], 2);
      expect(snapshot(), before);
    },
  );

  test('generates success, empty and boundary fixtures from stored response schemas', () async {
    final input = File(p.join(root.path, 'listing.yaml'))
      ..writeAsStringSync(r'''
openapi: 3.1.0
paths:
  /items:
    get:
      operationId: listItems
      responses:
        '200':
          content:
            application/json:
              schema:
                type: array
                minItems: 2
                maxItems: 2
                items: {$ref: '#/components/schemas/Item'}
        '201':
          content:
            application/json:
              schema:
                type: array
                maxItems: 0
                items: {$ref: '#/components/schemas/OptionalItem'}
        '202':
          content:
            application/json: {schema: {$ref: '#/components/schemas/OptionalItem'}}
        '203':
          content:
            application/json: {schema: {$ref: '#/components/schemas/Item'}}
        '204': {}
        '206': {$ref: '#/components/responses/BoundaryList'}
        '207':
          content:
            application/json: {schema: {$ref: '#/components/schemas/BoundaryItem'}}
        '208':
          content:
            application/json:
              schema:
                type: array
                minItems: 1
                items: {$ref: '#/components/schemas/BoundaryItem'}
        '2XX':
          content:
            application/json: {schema: {$ref: '#/components/schemas/OptionalItem'}}
        '400':
          content:
            application/json: {schema: {$ref: '#/components/schemas/OptionalItem'}}
        '409': {$ref: '#/components/responses/BoundaryList'}
components:
  responses:
    BoundaryList:
      content:
        application/json:
          schema:
            type: array
            minItems: 0
            maxItems: 2
            items: {$ref: '#/components/schemas/BoundaryItem'}
  schemas:
    Item:
      type: object
      required: [quantity]
      properties:
        quantity: {type: integer, minimum: 3, maximum: 3}
    OptionalItem:
      type: object
      properties:
        label: {type: string, example: withheld_empty_label}
    BoundaryItem:
      type: object
      required: [quantity, label]
      properties:
        quantity: {$ref: '#/components/schemas/Quantity'}
        label: {type: string, minLength: 10}
        optional: {$ref: '#/components/schemas/Quantity'}
    Quantity: {type: integer, minimum: 2.5, maximum: 6.1}
''');
    final sourceHash = sha256.convert(input.readAsBytesSync()).toString();
    await run(['init'], 0, mock: false);
    await run(['api', 'import', 'listing.yaml'], 0, mock: false);
    input.renameSync(p.join(root.path, 'listing.archive'));
    final featureDraft = File(p.join(root.path, 'feature.yaml'))
      ..writeAsStringSync('''
schema_version: 1
scope: catalog
name: inventory
type: read
requirements: [Withheld feature requirement.]
acceptance: [Show seeded inventory.]
''');
    await run(['feature', 'import', 'feature.yaml'], 0, mock: false);
    featureDraft.renameSync(p.join(root.path, 'feature.archive'));
    const featurePath = '.devkit/features/catalog/inventory.yaml';
    final feature = File(p.joinAll([root.path, ...featurePath.split('/')]))
      ..writeAsStringSync('\n', mode: FileMode.append);
    final featureBytes = feature.readAsBytesSync();
    File(p.join(root.path, 'local.yaml')).writeAsStringSync('type: object\n');
    Map<String, String> snapshot() => {
      for (final file in root.listSync(recursive: true).whereType<File>())
        file.path: base64Encode(file.readAsBytesSync()),
    };
    final before = snapshot();
    final record = File(
      p.join(root.path, '.devkit', 'contracts', 'listing.json'),
    );
    final recordBytes = record.readAsBytesSync();
    const args = [
      'generate',
      'listing',
      '--stored',
      '--operation',
      'listItems',
      '--media',
      'application/json',
    ];
    final result = await run([
      ...args,
      '--scenario',
      'success',
      '--status',
      '200',
    ], 0);
    final data = result['data'];
    expect(data['fixture'], [
      {'quantity': 3},
      {'quantity': 3},
    ]);
    expect(data['scenario'], 'success');
    expect(data['source']['response_status'], '200');
    expect(data['source']['sha256'], sha256.convert(recordBytes).toString());
    expect(data['source']['original_source']['sha256'], sourceHash);
    const linkedArgs = [
      ...args,
      '--scenario',
      'success',
      '--status',
      '200',
      '--feature',
      'catalog/inventory',
    ];
    final linked = await run(linkedArgs, 0);
    expect(linked['data'], {
      ...data as Map,
      'feature': {
        'scope': 'catalog',
        'name': 'inventory',
        'path': featurePath,
        'sha256': sha256.convert(featureBytes).toString(),
      },
      'selection': 'caller_selected',
    });
    expect(
      jsonEncode(linked),
      isNot(contains('Withheld feature requirement.')),
    );
    for (final (status, fixture) in [
      ('201', <Object>[]),
      ('202', <String, Object>{}),
    ]) {
      final result = await run([
        ...args,
        '--scenario',
        'empty',
        '--status',
        status,
        '--feature',
        'catalog/inventory',
      ], 0);
      final empty = result['data'];
      expect(empty['scenario'], 'empty');
      expect(empty['synthetic'], isTrue);
      expect(empty['fixture'], fixture);
      expect(empty['feature'], linked['data']['feature']);
      expect(empty['selection'], 'caller_selected');
      expect(empty['source'], {
        ...data['source'] as Map,
        'response_status': status,
      });
      expect(jsonEncode(result), isNot(contains('withheld_empty_label')));
    }
    for (final status in ['200', '203', '204', '2XX', '400']) {
      await run([...args, '--scenario', 'empty', '--status', status], 2);
    }
    const seeded = [...args, '--seed', '27'];
    const boundary = [
      ...seeded,
      '--scenario',
      'boundary',
      '--feature',
      'catalog/inventory',
    ];
    final baseline =
        (await run([...seeded, '--status', '207'], 0))['data']['fixture']
            as Map;
    final baselineRows =
        (await run([...seeded, '--status', '206'], 0))['data']['fixture']
            as List;
    for (final (bound, quantity) in [('minimum', 3), ('maximum', 6)]) {
      final object = (await run([
        ...boundary,
        '--status',
        '207',
        '--bound',
        bound,
        '--property',
        'quantity',
      ], 0))['data'];
      expect(object['boundary'], {'bound': bound, 'property': 'quantity'});
      expect(object['fixture'], {...baseline, 'quantity': quantity});
      expect(object['source'], {
        ...data['source'] as Map,
        'response_status': '207',
      });
      expect(object['feature'], linked['data']['feature']);
      expect(object['selection'], 'caller_selected');

      final array = (await run([
        ...boundary,
        '--status',
        '206',
        '--bound',
        bound,
      ], 0))['data'];
      final rows = array['fixture'] as List;
      expect(rows, hasLength(bound == 'minimum' ? 0 : 2));
      if (rows.isNotEmpty) expect(rows.first, baselineRows.single);
      expect(array['boundary'], {'bound': bound});
      expect(array['source'], {
        ...data['source'] as Map,
        'response_status': '206',
      });
      expect(array['feature'], linked['data']['feature']);
    }
    await run([...boundary, '--status', '206'], 2);
    for (final status in ['208', '409']) {
      await run([...boundary, '--status', status, '--bound', 'maximum'], 2);
    }
    for (final property in ['optional', 'label', 'missing']) {
      await run([
        ...boundary,
        '--status',
        '207',
        '--bound',
        'maximum',
        '--property',
        property,
      ], 2);
    }
    for (final invalid in [
      'catalog/missing',
      'catalog',
      'catalog/inventory/extra',
      '../inventory',
    ]) {
      await run([...args, '--status', '200', '--feature', invalid], 2);
    }
    await run(['generate', 'local.yaml', '--feature', 'catalog/inventory'], 2);
    for (final status in ['204', '400']) {
      await run([...args, '--scenario', 'success', '--status', status], 2);
    }
    await run([...args, '--scenario', 'error', '--status', '200'], 2);
    expect(record.readAsBytesSync(), recordBytes);
    expect(snapshot(), before);
  });

  test(
    'omits a selected optional property in a stored object response',
    () async {
      final input = File(p.join(root.path, 'omission.yaml'))
        ..writeAsStringSync(r'''
openapi: 3.1.0
paths:
  /items:
    get:
      operationId: readItem
      responses:
        '200': {$ref: '#/components/responses/Item'}
        '206':
          content:
            application/json:
              schema:
                type: array
                items: {$ref: '#/components/schemas/Item'}
        '422': {$ref: '#/components/responses/Item'}
components:
  responses:
    Item:
      content:
        application/json: {schema: {$ref: '#/components/schemas/Item'}}
  schemas:
    Item:
      type: object
      required: [label]
      properties:
        label: {type: string, minLength: 14, maxLength: 14}
        note: {$ref: '#/components/schemas/Note'}
    Note: {type: string, default: withheld_stored_default, example: withheld_stored_example}
''');
      final originalBytes = input.readAsBytesSync();
      await run(['init'], 0, mock: false);
      await run(['api', 'import', 'omission.yaml'], 0, mock: false);
      final archive = input.renameSync(p.join(root.path, 'omission.archive'));
      final record = File(
        p.join(root.path, '.devkit', 'contracts', 'omission.json'),
      );
      final recordBytes = record.readAsBytesSync();
      const stored = [
        'generate',
        'omission',
        '--stored',
        '--operation',
        'readItem',
        '--media',
        'application/json',
        '--seed',
        '27',
      ];
      const omit = [...stored, '--scenario', 'missing_optional'];
      const command = [...omit, '--status', '200', '--omit-property', 'note'];
      final success =
          (await run([...stored, '--status', '200'], 0))['data'] as Map;
      final result = await run(command, 0);
      final data = result['data'];
      expect(data, {
        ...success,
        'scenario': 'missing_optional',
        'omitted_property': 'note',
      });
      expect((data['fixture'] as Map).keys, ['label']);
      expect(data['fixture']['label'], matches(r'^synthetic_[0-9a-f]{4}$'));
      expect(data['source']['sha256'], sha256.convert(recordBytes).toString());
      expect(
        data['source']['original_source']['sha256'],
        sha256.convert(originalBytes).toString(),
      );
      expect(jsonEncode(result), isNot(contains('withheld_stored_')));
      expect((await run(command, 0))['data'], data);

      await run([...omit, '--status', '200'], 2);
      for (final property in ['label', 'unknown']) {
        await run([...omit, '--status', '200', '--omit-property', property], 2);
      }
      for (final status in ['206', '422']) {
        await run([...omit, '--status', status, '--omit-property', 'note'], 2);
      }
      expect(record.readAsBytesSync(), recordBytes);
      expect(archive.readAsBytesSync(), originalBytes);
    },
  );

  test('generates seeded pagination rows from explicitly declared stored responses', () async {
    final input = File(p.join(root.path, 'pagination.yaml'))
      ..writeAsStringSync(r'''
openapi: 3.1.0
paths:
  /page:
    parameters:
      - {in: query, name: page, schema: {type: integer}}
    get:
      operationId: byPage
      parameters:
        - {in: query, name: size, schema: {type: integer}}
      x-devkit-pagination: {mode: page, position_parameter: page, size_parameter: size}
      responses:
        '200': {$ref: '#/components/responses/Listing'}
        '201':
          content:
            application/json: {schema: {$ref: '#/components/schemas/Item'}}
        '203':
          content:
            application/json: {schema: {$ref: '#/components/schemas/Listing'}}
            'application/json; charset=utf-8': {schema: {$ref: '#/components/schemas/Listing'}}
        '206':
          content:
            application/json:
              schema:
                type: array
                minItems: 1
                items: {$ref: '#/components/schemas/Item'}
  /offset:
    get:
      operationId: byOffset
      parameters:
        - {in: query, name: offset, schema: {type: integer}}
      x-devkit-pagination: {mode: offset, position_parameter: offset}
      responses:
        '200': {$ref: '#/components/responses/Listing'}
  /cursor:
    get:
      operationId: byCursor
      parameters:
        - {in: query, name: cursor, schema: {type: string}}
      x-devkit-pagination: {mode: cursor, position_parameter: cursor}
      responses:
        '200': {$ref: '#/components/responses/Listing'}
  /ambiguous:
    get:
      operationId: byDuplicate
      parameters:
        - {in: query, name: page, schema: {type: integer}}
        - {in: query, name: page, schema: {type: integer}}
      x-devkit-pagination: {mode: page, position_parameter: page}
      responses:
        '200': {$ref: '#/components/responses/Listing'}
  /undeclared:
    get:
      operationId: noDeclaration
      parameters:
        - {in: query, name: page, schema: {type: integer}}
      responses:
        '200': {$ref: '#/components/responses/Listing'}
components:
  responses:
    Listing:
      content:
        application/json: {schema: {$ref: '#/components/schemas/Listing'}}
  schemas:
    Listing:
      type: array
      maxItems: 3
      items: {$ref: '#/components/schemas/Item'}
    Item:
      type: object
      required: [label, quantity]
      properties:
        label: {type: string, minLength: 12, maxLength: 12, example: withheld_label}
        quantity: {type: integer, minimum: 3, maximum: 3}
''');
    final original = sha256.convert(input.readAsBytesSync()).toString();
    await run(['init'], 0, mock: false);
    await run(['api', 'import', 'pagination.yaml'], 0, mock: false);
    input.renameSync(p.join(root.path, 'pagination.archive'));
    final record = File(
      p.join(root.path, '.devkit', 'contracts', 'pagination.json'),
    );
    final storedBytes = record.readAsBytesSync();
    const stored = [
      'generate',
      'pagination',
      '--stored',
      '--media',
      'application/json',
      '--seed',
      '27',
    ];
    List<String> args(String operation, {String status = '200'}) => [
      ...stored,
      '--scenario',
      'pagination',
      '--operation',
      operation,
      '--status',
      status,
    ];

    final page = (await run([...args('byPage'), '--rows', '3'], 0))['data'];
    final pageRows = page['fixture'] as List;
    expect(page['synthetic'], isTrue);
    expect(page['scenario'], 'pagination');
    expect(page['pagination'], {
      'status': 'observed',
      'mode': 'page',
      'position_parameter': 'page',
      'size_parameter': 'size',
      'runtime': 'unverified',
      'diagnostics': [],
      'rows': 3,
    });
    expect(pageRows, hasLength(3));
    for (final row in pageRows.cast<Map>()) {
      expect(row['quantity'], 3);
      expect(row['label'], matches(r'^synthetic_[0-9a-f]{2}$'));
    }
    expect(page['source'], {
      'format': 'openapi',
      'path': '.devkit/contracts/pagination.json',
      'sha256': sha256.convert(storedBytes).toString(),
      'original_source': {
        'format': 'openapi',
        'version': '3.1.0',
        'path': 'pagination.yaml',
        'sha256': original,
      },
      'operation': 'byPage',
      'response_status': '200',
      'media_type': 'application/json',
    });
    expect((await run([...args('byPage'), '--rows', '3'], 0))['data'], page);

    final offset = (await run([...args('byOffset'), '--rows', '2'], 0))['data'];
    expect(offset['fixture'], pageRows.take(2).toList());
    expect(offset['pagination'], {
      'status': 'observed',
      'mode': 'offset',
      'position_parameter': 'offset',
      'runtime': 'unverified',
      'diagnostics': [],
      'rows': 2,
    });
    final empty = (await run([...args('byPage'), '--rows', '0'], 0))['data'];
    expect(empty['fixture'], isEmpty);
    expect(empty['pagination']['rows'], 0);

    for (final operation in ['byCursor', 'byDuplicate', 'noDeclaration']) {
      await run([...args(operation), '--rows', '1'], 2);
    }
    for (final status in ['201', '203']) {
      await run([...args('byPage', status: status), '--rows', '1'], 2);
    }
    for (final rows in ['-1', '4', '1.5']) {
      await run([...args('byPage'), '--rows', rows], 2);
    }
    await run(args('byPage'), 2);
    for (final rows in ['0', '33']) {
      await run([...args('byPage', status: '206'), '--rows', rows], 2);
    }
    await run([
      ...args('byPage'),
      '--rows',
      '1',
      '--items-property',
      'items',
    ], 2);
    await run([...args('byPage'), '--rows', '1', '--null-continuation'], 2);
    expect(record.readAsBytesSync(), storedBytes);
  });

  test(
    'generates a bounded cursor envelope from its exact stored response',
    () async {
      Map<String, String> schemaRef(String name) => {
        r'$ref': '#/components/schemas/$name',
      };
      Map<String, Object> envelope({
        bool requireContinuation = true,
        Map<String, Object>? continuation,
      }) => {
        'type': 'object',
        'required': ['items', 'indices', if (requireContinuation) 'next'],
        'properties': {
          'items': schemaRef('Rows'),
          'optionalItems': schemaRef('Rows'),
          'indices': {
            'type': 'array',
            'items': {'type': 'integer'},
          },
          'next': continuation ?? schemaRef('Next'),
        },
      };
      Map<String, Object> path(
        String operation,
        String schema, {
        String? continuation = 'next',
      }) => {
        'get': {
          'operationId': operation,
          'parameters': [
            {r'$ref': '#/components/parameters/Cursor'},
          ],
          'x-devkit-pagination': {
            'mode': 'cursor',
            'position_parameter': 'cursor',
            if (continuation != null)
              'continuation': {
                'response_status': '200',
                'media_type': 'Application/JSON',
                'property': continuation,
              },
          },
          'responses': {
            for (final status in ['200', '206'])
              status: {
                'description': 'Response envelope',
                'content': {
                  for (final media in [
                    'application/json',
                    'application/vnd.test+json',
                  ])
                    media: {'schema': schemaRef(schema)},
                },
              },
          },
        },
      };
      final source = File(p.join(root.path, 'cursor.json'))
        ..writeAsStringSync(
          jsonEncode({
            'openapi': '3.0.3',
            'paths': {
              '/items': path('listItems', 'Envelope'),
              '/missing-binding': path(
                'missingBinding',
                'Envelope',
                continuation: null,
              ),
              '/missing-continuation': path(
                'missingContinuation',
                'Envelope',
                continuation: 'missing',
              ),
              '/optional-continuation': path(
                'optionalContinuation',
                'OptionalContinuation',
              ),
              '/wrong-continuation': path(
                'wrongContinuation',
                'NumericContinuation',
              ),
              '/nonnullable-continuation': path(
                'nonnullableContinuation',
                'NonnullableContinuation',
              ),
              '/enum-continuation': path(
                'enumContinuation',
                'EnumContinuation',
              ),
            },
            'components': {
              'parameters': {
                'Cursor': {
                  'name': 'cursor',
                  'in': 'query',
                  'schema': {'type': 'string'},
                },
              },
              'schemas': {
                'Envelope': envelope(),
                'OptionalContinuation': envelope(requireContinuation: false),
                'NumericContinuation': envelope(
                  continuation: {'type': 'number'},
                ),
                'NonnullableContinuation': envelope(
                  continuation: {'type': 'string', 'nullable': false},
                ),
                'EnumContinuation': envelope(
                  continuation: {
                    'type': 'string',
                    'nullable': true,
                    'enum': ['declared-cursor'],
                  },
                ),
                'Rows': {
                  'type': 'array',
                  'minItems': 0,
                  'maxItems': 3,
                  'items': schemaRef('Item'),
                },
                'Item': {
                  'type': 'object',
                  'required': ['label'],
                  'properties': {
                    'label': {
                      'type': 'string',
                      'minLength': 12,
                      'maxLength': 12,
                    },
                  },
                },
                'Next': {
                  'type': 'string',
                  'nullable': true,
                  'minLength': 16,
                  'maxLength': 16,
                  'example': 'withheld_cursor_literal',
                },
              },
            },
          }),
        );
      final original = sha256.convert(source.readAsBytesSync()).toString();
      await run(['init'], 0, mock: false);
      await run(['api', 'import', 'cursor.json'], 0, mock: false);
      final archived = source.renameSync(p.join(root.path, 'cursor.archive'));
      final record = File(
        p.join(root.path, '.devkit', 'contracts', 'cursor.json'),
      );
      final bytes = record.readAsBytesSync();

      List<String> args({
        String contract = 'cursor',
        String operation = 'listItems',
        String status = '200',
        String media = 'application/json',
        String rows = '2',
        String? items = 'items',
        bool nullContinuation = false,
      }) => [
        'generate',
        contract,
        '--stored',
        '--scenario',
        'pagination',
        '--operation',
        operation,
        '--status',
        status,
        '--media',
        media,
        '--rows',
        rows,
        '--seed',
        '27',
        if (items != null) ...['--items-property', items],
        if (nullContinuation) '--null-continuation',
      ];

      final result = (await run(args(), 0))['data'];
      expect(result['synthetic'], isTrue);
      expect(result['pagination'], {
        'status': 'observed',
        'mode': 'cursor',
        'position_parameter': 'cursor',
        'continuation': {
          'response_status': '200',
          'media_type': 'application/json',
          'property': 'next',
        },
        'runtime': 'unverified',
        'diagnostics': [],
        'continuation_evidence': {
          'status': 'observed',
          'types': ['string'],
          'nullable_by_type': true,
          'declared_required': true,
        },
        'continuation_value': 'synthetic',
        'items_property': 'items',
        'rows': 2,
      });
      expect(result['source'], {
        'format': 'openapi',
        'path': '.devkit/contracts/cursor.json',
        'sha256': sha256.convert(bytes).toString(),
        'original_source': {
          'format': 'openapi',
          'version': '3.0.3',
          'path': 'cursor.json',
          'sha256': original,
        },
        'operation': 'listItems',
        'response_status': '200',
        'media_type': 'application/json',
      });
      final fixture = result['fixture'] as Map;
      final rows = fixture['items'] as List;
      expect(rows, hasLength(2));
      for (final row in rows.cast<Map>()) {
        expect(row['label'], matches(r'^synthetic_[0-9a-f]{2}$'));
      }
      expect(fixture['next'], matches(r'^synthetic_[0-9a-f]{6}$'));
      expect(jsonEncode(result), isNot(contains('withheld_cursor_literal')));
      expect((await run(args(), 0))['data'], result);
      for (final count in [0, 1]) {
        final shortened = (await run(args(rows: '$count'), 0))['data'];
        expect(shortened['pagination']['rows'], count);
        expect(shortened['fixture'], {
          ...fixture,
          'items': rows.take(count).toList(),
        });
        final nulled = (await run(
          args(rows: '$count', nullContinuation: true),
          0,
        ))['data'];
        expect(nulled, {
          ...shortened as Map,
          'fixture': {...shortened['fixture'] as Map, 'next': null},
          'pagination': {
            ...shortened['pagination'] as Map,
            'continuation_value': 'null',
          },
        });
        expect(nulled['pagination']['runtime'], 'unverified');
        expect(nulled['source'], result['source']);
      }

      final nonnullable = (await run(
        args(operation: 'nonnullableContinuation'),
        0,
      ))['data'];
      expect(
        nonnullable['pagination']['continuation_evidence']['nullable_by_type'],
        isFalse,
      );
      expect(nonnullable['fixture']['next'], isA<String>());
      final enumContinuation = (await run(
        args(operation: 'enumContinuation'),
        0,
      ))['data'];
      expect(enumContinuation['fixture']['next'], 'declared-cursor');
      for (final invalid in [
        args(items: null),
        args(items: null, nullContinuation: true),
        args(items: 'missing'),
        args(items: 'optionalItems'),
        args(items: 'indices'),
        args(items: 'next'),
        args(operation: 'missingBinding'),
        args(operation: 'missingContinuation'),
        args(operation: 'optionalContinuation'),
        args(operation: 'wrongContinuation'),
        args(operation: 'nonnullableContinuation', nullContinuation: true),
        args(operation: 'enumContinuation', nullContinuation: true),
        args(status: '206'),
        args(media: 'application/vnd.test+json'),
        args(rows: '4'),
      ]) {
        await run(invalid, 2);
      }
      expect(record.readAsBytesSync(), bytes);

      final document = jsonDecode(archived.readAsStringSync()) as Map;
      final next = document['components']['schemas']['Next'] as Map;
      next.remove('nullable');
      next['type'] = ['null', 'string'];
      next['enum'] = ['declared-cursor-value', null];
      next['minLength'] = 1;
      next['maxLength'] = 64;
      for (final (id, version) in [('modern', '3.1.0'), ('legacy', '3.0.3')]) {
        document['openapi'] = version;
        final input = File(p.join(root.path, '$id.json'))
          ..writeAsStringSync(jsonEncode(document));
        final originalHash = sha256.convert(input.readAsBytesSync()).toString();
        await run(['api', 'import', '$id.json'], 0, mock: false);
        input.renameSync(p.join(root.path, '$id.archive'));
        if (id == 'legacy') {
          await run(args(contract: id), 2);
          await run(args(contract: id, nullContinuation: true), 2);
          continue;
        }
        final stored = File(
          p.join(root.path, '.devkit', 'contracts', '$id.json'),
        );
        final storedBytes = stored.readAsBytesSync();
        final ordinary = (await run(args(contract: id), 0))['data'];
        expect(ordinary['fixture'], {
          ...fixture,
          'next': 'declared-cursor-value',
        });
        expect(ordinary['pagination']['continuation_evidence'], {
          'status': 'observed',
          'types': ['null', 'string'],
          'nullable_by_type': true,
          'declared_required': true,
        });
        final nulled = (await run(
          args(contract: id, nullContinuation: true),
          0,
        ))['data'];
        expect(nulled['fixture'], {...fixture, 'next': null});
        expect(nulled['pagination']['continuation_value'], 'null');
        expect(nulled['pagination']['runtime'], 'unverified');
        expect(nulled['source'], ordinary['source']);
        expect(
          ordinary['source']['sha256'],
          sha256.convert(storedBytes).toString(),
        );
        expect(ordinary['source']['original_source']['sha256'], originalHash);
        expect(stored.readAsBytesSync(), storedBytes);
      }

      document['openapi'] = '3.1.0';
      next['enum'] = [null];
      final nullOnly = File(p.join(root.path, 'null_only.json'))
        ..writeAsStringSync(jsonEncode(document));
      final originalHash = sha256
          .convert(nullOnly.readAsBytesSync())
          .toString();
      await run(['api', 'import', 'null_only.json'], 0, mock: false);
      nullOnly.renameSync(p.join(root.path, 'null_only.archive'));
      final nullOnlyRecord = File(
        p.join(root.path, '.devkit', 'contracts', 'null_only.json'),
      );
      final nullOnlyBytes = nullOnlyRecord.readAsBytesSync();
      for (final count in [0, 2]) {
        await run(args(contract: 'null_only', rows: '$count'), 2);
        final data = (await run(
          args(contract: 'null_only', rows: '$count', nullContinuation: true),
          0,
        ))['data'];
        expect(data['fixture'], {
          ...fixture,
          'items': rows.take(count).toList(),
          'next': null,
        });
        expect(data['pagination']['rows'], count);
        expect(data['pagination']['continuation_value'], 'null');
        expect(data['pagination']['runtime'], 'unverified');
        expect(
          data['source']['sha256'],
          sha256.convert(nullOnlyBytes).toString(),
        );
        expect(data['source']['original_source']['sha256'], originalHash);
      }
      expect(nullOnlyRecord.readAsBytesSync(), nullOnlyBytes);
    },
  );

  test(
    'generates an explicit error fixture with exact schema provenance',
    () async {
      final file = File(p.join(root.path, 'error.yaml'))
        ..writeAsStringSync('''
type: object
required: [detail, code]
properties:
  detail: {type: string, example: withheld_error_detail}
  code: {type: integer, minimum: 12, maximum: 12}
''');
      final before = file.readAsBytesSync();
      const command = [
        'generate',
        'error.yaml',
        '--seed',
        '17',
        '--scenario',
        'error',
      ];
      final result = await run(command, 0);
      final data = result['data'];
      expect(data['scenario'], 'error');
      expect(data['synthetic'], isTrue);
      expect(data['fixture']['code'], 12);
      expect(data['source'], {
        'format': 'standalone_schema',
        'path': 'error.yaml',
        'sha256': sha256.convert(before).toString(),
      });
      expect((await run(command, 0))['data'], data);
      expect(jsonEncode(result), isNot(contains('withheld_error_detail')));
      expect(file.readAsBytesSync(), before);
      file.writeAsStringSync('type: array\nitems: {type: object}\n');
      await run(command, 2);
    },
  );

  test(
    'generates stored nullable fixtures using each OpenAPI dialect',
    () async {
      await run(['init'], 0, mock: false);
      for (final (id, version) in [('modern', '3.1.0'), ('legacy', '3.0.3')]) {
        final modern = id == 'modern';
        final file = File(p.join(root.path, '$id.yaml'))
          ..writeAsStringSync('''
openapi: '$version'
paths:
  /items:
    get:
      operationId: listItems
      responses:
        '200': {\$ref: '#/components/responses/ItemList'}
components:
  responses:
    ItemList:
      content:
        application/json:
          schema:
            type: array
            items: {\$ref: '#/components/schemas/Item'}
  schemas:
    Item:
      type: object
      required: [details, count]
      properties:
        details: {\$ref: '#/components/schemas/Details'}
        count: {type: integer, minimum: 7, maximum: 7}
    Details:
      type: object
      required: [dialect, annotation, choice]
      properties:
        dialect: {\$ref: '#/components/schemas/Nullable'}
        annotation: {\$ref: '#/components/schemas/Annotation'}
        choice: {${modern ? 'type: [string, "null"]' : 'type: string, nullable: true'}, enum: [eligible]}
    Nullable: {${modern ? 'type: ["null", number], enum: [null]' : 'type: number, nullable: true, enum: [1.5, null]'}}
    Annotation: {type: integer, minimum: 4, maximum: 4, nullable: true}
''');
        final sourceBytes = file.readAsBytesSync();
        await run(['api', 'import', '$id.yaml'], 0, mock: false);
        final archive = file.renameSync(p.join(root.path, '$id.archive'));
        final record = File(
          p.join(root.path, '.devkit', 'contracts', '$id.json'),
        );
        final recordBytes = record.readAsBytesSync();
        final command = [
          'generate',
          id,
          '--stored',
          '--scenario',
          'nullables',
          '--operation',
          'listItems',
          '--status',
          '200',
          '--media',
          'application/json',
          '--seed',
          '27',
        ];
        final result = (await run(command, 0))['data'];
        expect(result['fixture'], [
          {
            'count': 7,
            'details': {
              'dialect': null,
              'annotation': modern ? 4 : null,
              'choice': 'eligible',
            },
          },
        ]);
        expect(result['scenario'], 'nullables');
        expect(result['synthetic'], isTrue);
        expect(result['source'], {
          'format': 'openapi',
          'path': '.devkit/contracts/$id.json',
          'sha256': sha256.convert(recordBytes).toString(),
          'original_source': {
            'format': 'openapi',
            'version': version,
            'path': '$id.yaml',
            'sha256': sha256.convert(sourceBytes).toString(),
          },
          'operation': 'listItems',
          'response_status': '200',
          'media_type': 'application/json',
        });
        expect((await run(command, 0))['data'], result);
        expect(record.readAsBytesSync(), recordBytes);
        expect(archive.readAsBytesSync(), sourceBytes);
      }
    },
  );

  test(
    'emits null only for required fields with a nullable declaration',
    () async {
      final file = File(p.join(root.path, 'schema.yaml'))
        ..writeAsStringSync('''
type: object
required: [rows, metadata, label]
properties:
  label: {type: string, example: withheld_example}
  metadata: {type: object, nullable: true}
  rows:
    type: array
    minItems: 2
    maxItems: 2
    items:
      type: object
      required: [score, count]
      properties:
        score: {type: number, nullable: true}
        count: {type: integer, nullable: false, minimum: 3, maximum: 3}
        optional: {type: string, nullable: true}
''');
      const command = ['generate', 'schema.yaml', '--seed', '17'];
      final original = file.readAsBytesSync();
      final success = (await run(command, 0))['data']['fixture'];
      final response = await run([...command, '--scenario', 'nullables'], 0);
      final data = response['data'];
      final fixture = data['fixture'];
      expect(data['scenario'], 'nullables');
      expect(data['synthetic'], isTrue);
      expect(fixture['label'], success['label']);
      expect(fixture['metadata'], isNull);
      expect(success['metadata'], isEmpty);
      for (final row in (fixture['rows'] as List)) {
        expect(row, {'score': null, 'count': 3});
      }
      expect(jsonEncode(response), isNot(contains('withheld_example')));
      expect(file.readAsBytesSync(), original);
    },
  );
}
