import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/mock_data.dart';
import 'package:flutter_devkit/src/project.dart';
import 'package:test/test.dart';

Map<String, Object?> _object(
  Map<String, Object?> properties, {
  List<String>? required,
}) => {
  'type': 'object',
  'properties': properties,
  if (required != null) 'required': required,
  'additionalProperties': false,
};

void main() {
  late Directory root;
  late MockDataGenerator generator;

  void save(Object schema, {String name = 'schema.json'}) {
    File('${root.path}/$name').writeAsStringSync(jsonEncode(schema));
  }

  Object generate({
    String file = 'schema.json',
    String scenario = 'success',
    int seed = 17,
  }) => generator.generate(file, scenario: scenario, seed: seed);

  setUp(() {
    root = Directory.systemTemp.createTempSync('devkit_mock_data_');
    generator = MockDataGenerator(Project.find(path: root.path));
  });

  tearDown(() => root.deleteSync(recursive: true));

  test(
    'generates bounded nested object and array values deterministically',
    () {
      save(
        _object(
          {
            'metadata': _object(
              {
                'enabled': {'type': 'boolean'},
              },
              required: ['enabled'],
            ),
            'rows': {
              'type': 'array',
              'minItems': 2,
              'maxItems': 2,
              'items': _object(
                {
                  'label': {
                    'type': 'string',
                    'minLength': 14,
                    'example': 'withheld_example',
                  },
                  'count': {'type': 'integer', 'minimum': 3, 'maximum': 3},
                  'tags': {
                    'type': 'array',
                    'items': {'type': 'string'},
                    'maxItems': 0,
                  },
                },
                required: ['label', 'count', 'tags'],
              ),
            },
          },
          required: ['metadata', 'rows'],
        ),
      );
      final result = generate() as Map;
      expect(result, generate());
      final rows = result['rows'] as List;
      expect(rows, hasLength(2));
      expect(rows.map((row) => row['count']), everyElement(3));
      expect(rows.map((row) => row['tags']), everyElement(isEmpty));
      expect(rows.first['label'], isNot(rows.last['label']));
      expect(jsonEncode(result), isNot(contains('withheld_example')));
    },
  );

  test('refuses unsafe nested properties and limits generated values', () {
    save(
      _object(
        {
          'child': _object(
            {
              'password': {'type': 'string'},
            },
            required: ['password'],
          ),
        },
        required: ['child'],
      ),
    );
    expect(() => generate(), throwsFormatException);
    Map<String, Object?> deep = {'type': 'string'};
    for (var depth = 0; depth < 14; depth++) {
      deep = _object({'child': deep}, required: ['child']);
    }
    save(deep);
    expect(() => generate(), throwsFormatException);
    Map<String, Object?> wide = {'type': 'integer'};
    for (var i = 0; i < 3; i++) {
      wide = {'type': 'array', 'minItems': 32, 'items': wide};
    }
    save(_object({'values': wide}, required: ['values']));
    expect(() => generate(), throwsFormatException);
  });

  test('nullable enum fixtures preserve declarations that exclude null', () {
    save(
      _object(
        {
          'label': {
            'type': 'string',
            'nullable': true,
            'enum': ['allowed'],
          },
          'note': {
            'type': 'string',
            'nullable': true,
            'enum': ['sample', null],
          },
          'count': {
            'type': 'integer',
            'nullable': true,
            'enum': [2, null],
          },
          'available': {
            'type': 'boolean',
            'nullable': true,
            'enum': [true],
          },
          'active': {
            'type': 'boolean',
            'nullable': false,
            'enum': [false, null],
          },
        },
        required: ['label', 'note', 'count', 'available', 'active'],
      ),
    );
    expect(generate(), {
      'label': 'allowed',
      'note': 'sample',
      'count': 2,
      'available': true,
      'active': false,
    });
    expect(generate(scenario: 'nullables'), {
      'label': 'allowed',
      'note': null,
      'count': null,
      'available': true,
      'active': false,
    });
  });

  test('generates supported nullable scalar unions in either order', () {
    save(
      _object(
        {
          'label': {
            'type': ['string', 'null'],
            'enum': ['sample', null],
          },
          'quantity': {
            'type': ['null', 'integer'],
            'enum': [3],
          },
          'ratio': {
            'type': ['number', 'null'],
            'minimum': 0.5,
            'maximum': 0.5,
          },
          'active': {
            'type': ['null', 'boolean'],
            'enum': [true, null],
          },
        },
        required: ['label', 'quantity', 'ratio', 'active'],
      ),
    );
    expect(generate(), {
      'label': 'sample',
      'quantity': 3,
      'ratio': 0.5,
      'active': true,
    });
    expect(generate(scenario: 'nullables'), {
      'label': null,
      'quantity': 3,
      'ratio': null,
      'active': null,
    });
    for (final type in [
      ['string', 'boolean'],
      ['string', 'string'],
      ['null'],
      ['integer', 'number', 'null'],
      ['object', 'null'],
      ['null', 'array'],
    ]) {
      save(
        _object(
          {
            'field': {'type': type},
          },
          required: ['field'],
        ),
      );
      expect(generate, throwsFormatException, reason: '$type');
    }
  });

  test(
    'generates null-only enum values in required nested fields and items',
    () {
      save(
        _object(
          {
            'details': _object(
              {
                'label': {
                  'type': 'string',
                  'nullable': true,
                  'enum': ['too short', null],
                  'minLength': 20,
                },
                'count': {
                  'type': ['null', 'integer'],
                  'minimum': 5,
                  'enum': [4, null],
                },
                'score': {
                  'type': ['number', 'null'],
                  'maximum': 2,
                  'enum': [2.5, null],
                },
                'visible': {
                  'type': 'boolean',
                  'nullable': true,
                  'enum': [true, null],
                },
              },
              required: ['label', 'count', 'score', 'visible'],
            ),
            'flags': {
              'type': 'array',
              'minItems': 2,
              'maxItems': 2,
              'items': {
                'type': ['boolean', 'null'],
                'enum': [null],
              },
            },
          },
          required: ['details', 'flags'],
        ),
      );
      final result = generate(scenario: 'nullables');
      expect(result, {
        'details': {
          'label': null,
          'count': null,
          'score': null,
          'visible': null,
        },
        'flags': [null, null],
      });
      expect(generate(scenario: 'nullables'), result);
      expect(generate, throwsFormatException);
      expect(() => generate(scenario: 'error'), throwsFormatException);
    },
  );

  test('validates nullable schemas before producing null', () {
    for (final declaration in [
      {
        'type': 'boolean',
        'nullable': false,
        'enum': [null],
      },
      {
        'type': 'boolean',
        'nullable': true,
        'enum': [null, null],
      },
      {
        'type': 'boolean',
        'nullable': true,
        'enum': [null, ...List.generate(64, (i) => i)],
      },
      {'type': 'boolean', 'nullable': true, 'enum': 'null'},
      {
        'type': 'string',
        'nullable': true,
        'enum': [null],
        'minLength': 20,
        'maxLength': 10,
      },
      {
        'type': 'string',
        'nullable': true,
        'enum': [null],
        'pattern': '^custom',
      },
    ]) {
      save(_object({'field': declaration}, required: ['field']));
      expect(() => generate(scenario: 'nullables'), throwsFormatException);
    }
  });

  test('generates seeded flat rows satisfying scalar bounds from YAML', () {
    File('${root.path}/response.yaml').writeAsStringSync('''
type: array
minItems: 2
maxItems: 2
items:
  type: object
  additionalProperties: false
  required: [note, count, score, enabled, size]
  properties:
    note:
      type: string
      default: unpublished-default
      example: unpublished-example
    count:
      type: integer
      minimum: 1.25
      maximum: 4.75
    score:
      type: number
      minimum: -0.2
      maximum: 0.3
    enabled:
      type: boolean
      nullable: true
    size:
      type: string
      minLength: 33
      maxLength: 34
    authorization:
      type: string
      default: unpublished-secret
''');

    final rows = generate(file: 'response.yaml') as List<Map<String, Object>>;
    expect(rows, hasLength(2));
    expect(rows, generate(file: 'response.yaml'));
    expect(rows, isNot(generate(file: 'response.yaml', seed: 18)));
    expect(rows.first['note'], isNot(rows.last['note']));
    for (final row in rows) {
      expect(row.keys.toList(), ['count', 'enabled', 'note', 'score', 'size']);
      expect(row['count'], isA<int>());
      expect(row['count'], inInclusiveRange(2, 4));
      expect(row['enabled'], isA<bool>());
      expect(row['note'], startsWith('synthetic_'));
      expect(row['score'], inInclusiveRange(-0.2, 0.3));
      expect((row['size'] as String).length, inInclusiveRange(33, 34));
    }
    expect(jsonEncode(rows), isNot(contains('unpublished')));
  });

  test('derives the same values from equivalent property orderings', () {
    const name = {'type': 'string'};
    const visible = {'type': 'boolean'};
    save(
      _object(
        {'name': name, 'visible': visible},
        required: ['visible', 'name'],
      ),
    );
    save(
      _object(
        {'visible': visible, 'name': name},
        required: ['name', 'visible'],
      ),
      name: 'reordered.json',
    );

    final fixture = generate();
    expect(fixture, {'name': 'synthetic_19bd1448e5588c', 'visible': true});
    expect(jsonEncode(fixture), jsonEncode(generate(file: 'reordered.json')));
  });

  test('creates empty fixtures only when the schema permits them', () {
    const string = {'type': 'string'};
    save(_object({'apiKey': string}));
    expect(generate(scenario: 'empty'), isEmpty);

    final item = _object({'label': string}, required: ['label']);
    save(item);
    expect(() => generate(scenario: 'empty'), throwsFormatException);

    save({'type': 'array', 'items': item});
    expect(generate(scenario: 'empty'), isEmpty);
    expect(generate(), hasLength(1));

    save({'type': 'array', 'items': item, 'minItems': 1});
    expect(() => generate(scenario: 'empty'), throwsFormatException);

    save({'type': 'array', 'items': item, 'maxItems': 0});
    expect(generate(scenario: 'empty'), isEmpty);
    expect(() => generate(), throwsFormatException);
    expect(() => generate(scenario: 'error'), throwsFormatException);
  });

  test('rejects unsupported, inconsistent, or excessive required schemas', () {
    const requiredSchemas = [
      {'type': 'string', 'pattern': '^custom'},
      {'type': 'string', 'enum': []},
      {
        'type': 'object',
        'additionalProperties': {'type': 'string'},
      },
      {'type': 'number', 'exclusiveMinimum': 2},
      {'type': 'integer', 'minimum': 2.1, 'maximum': 2.5},
      {'type': 'integer', 'minimum': -9223372036854775808},
      {'type': 'string', 'minLength': 5, 'maxLength': 4},
      {'type': 'string', 'minLength': 1025},
      {'type': 'boolean', 'nullable': 'true'},
    ];
    for (final field in requiredSchemas) {
      save(_object({'field': field}, required: ['field']));
      expect(generate, throwsFormatException, reason: field.keys.join(', '));
    }
    save(_object({}, required: ['undeclared']));
    expect(generate, throwsFormatException);
    save({'type': 'array', 'items': _object({}), 'minItems': 33});
    expect(generate, throwsFormatException);
    save({
      'type': 'object',
      'allOf': [_object({})],
    });
    expect(generate, throwsFormatException);
    save({'openapi': '3.1.0', 'paths': <String, Object>{}});
    expect(generate, throwsFormatException);
  });

  test(
    'declines marked, password, and credential-shaped required properties',
    () {
      final credential = 'ghp_${List.filled(36, 'a').join()}';
      final sensitive = {
        'api-key': {'type': 'integer'},
        'privateField': {'type': 'string', 'x-sensitive': true},
        'passField': {'type': 'string', 'format': 'password'},
        credential: {'type': 'string'},
      };
      for (final item in sensitive.entries) {
        save(_object({item.key: item.value}, required: [item.key]));
        expect(
          generate,
          throwsA(
            isA<FormatException>().having(
              (error) => error.message,
              'message',
              'Required sensitive fixture properties need review.',
            ),
          ),
        );
      }
    },
  );

  test('refuses references and keeps input contents out of errors', () {
    for (final ref in [
      'https://example.invalid/schema?secret=unpublished-value',
      'file:///unpublished-local-file',
      '#/unpublished-pointer',
    ]) {
      save(
        _object(
          {
            'field': {'type': 'string', r'$ref': ref},
          },
          required: ['field'],
        ),
      );
      expect(
        generate,
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            'Unsupported fixture schema keyword.',
          ),
        ),
      );
    }

    File('${root.path}/schema.json').writeAsStringSync('{unpublished-key: [}');
    expect(
      generate,
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          'Fixture schema contains invalid YAML or JSON.',
        ),
      ),
    );
  });

  test('requires regular project-relative schema files', () {
    expect(() => generate(file: '../schema.json'), throwsFormatException);
    expect(
      () => generate(file: '${root.path}/schema.json'),
      throwsFormatException,
    );
    expect(generate, throwsFormatException);
    Directory('${root.path}/schema.json').createSync();
    expect(generate, throwsFormatException);
  });

  test('refuses symbolic link schema paths', () {
    save(_object({}), name: 'data.json');
    Link('${root.path}/schema.json').createSync('${root.path}/data.json');
    expect(generate, throwsFormatException);
  }, skip: Platform.isWindows);
}
