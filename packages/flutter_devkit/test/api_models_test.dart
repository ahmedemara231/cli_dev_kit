import 'dart:io';

import 'package:flutter_devkit/src/api_models.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

Map<String, dynamic> _document(
  Map<String, Object?> schema, {
  String version = '3.1.0',
}) => {
  'openapi': version,
  'components': {
    'schemas': {'Inventory': schema},
  },
};

Map<String, Object?> _object(
  Map<String, Object?> properties, {
  List<String>? required,
  bool? additional,
}) => {
  'type': 'object',
  'properties': properties,
  if (required != null) 'required': required,
  if (additional != null) 'additionalProperties': additional,
};

Matcher _formatError(String message) => isA<FormatException>().having(
  (error) => error.message,
  'message',
  contains(message),
);

void main() {
  test(
    'generates and executes a Dart codec with typed nullable fields',
    () async {
      final root = await Directory.systemTemp.createTemp(
        'devkit_model_fixture_',
      );
      addTearDown(() => root.delete(recursive: true));
      final closed = ApiModelService(
        _document(
          _object(
            {
              'item-id': {'type': 'integer'},
              'title': {'type': 'string'},
              'required_alias': {
                'type': ['null', 'string'],
              },
              'optional.note': {
                'type': ['string', 'null'],
              },
              r'weird"$key': {'type': 'boolean'},
              'price': {'type': 'number'},
              'json': {'type': 'string'},
              'optional': {
                'type': ['object', 'null'],
                'additionalProperties': false,
                'properties': {
                  'values': {
                    'type': ['array', 'null'],
                    'items': {
                      'type': 'array',
                      'items': {
                        'type': ['number', 'null'],
                      },
                    },
                  },
                },
              },
            },
            required: ['item-id', 'title', 'required_alias'],
            additional: false,
          ),
        ),
      ).render('Inventory', 'inventory_dto');
      expect(
        closed.keys.single,
        'lib/devkit_generated/inventory_dto_model.dart',
      );

      final open = ApiModelService(
        _document(
          _object({
            'legacy-value': {'type': 'boolean', 'nullable': true},
          }),
          version: '3.0.3',
        ),
      ).render('Inventory', 'legacy_dto');

      for (final output in {...closed, ...open}.entries) {
        final file = File(p.join(root.path, output.key));
        await file.create(recursive: true);
        await file.writeAsString(output.value);
      }
      final script = File(p.join(root.path, 'codec.dart'));
      await script.writeAsString(r'''
import 'dart:convert';

import 'lib/devkit_generated/inventory_dto_model.dart';
import 'lib/devkit_generated/legacy_dto_model.dart';

void check(bool result, String condition) {
  if (!result) throw StateError(condition);
}

void rejects(Object? Function() action) {
  try {
    action();
  } on FormatException {
    return;
  }
  throw StateError('Expected FormatException');
}

void main() {
  final payload = jsonDecode(
    r'{"item-id":7,"title":"Book","required_alias":null,"optional.note":null,'
    r'"weird\"$key":false,"price":1.25,"json":"payload value"}',
  ) as Map<String, Object?>;
  final item = InventoryDto.fromJson(payload);
  final int id = item.itemId;
  final String title = item.title;
  final String? alias = item.requiredAlias;
  final bool? weirdKey = item.weirdKey;
  final num? price = item.price;
  check(id == 7 && title == 'Book' && alias == null, 'typed required values');
  check(weirdKey == false && price == 1.25, 'typed escaped key and number');
  check(item.json == 'payload value', 'field named json');
  check(item.optionalNote.isPresent && item.optionalNote.value == null, 'explicit nullable field');
  check(jsonEncode(item.toJson()) == jsonEncode(payload), 'round trip raw keys and explicit null');

  final withoutNote = {...payload}..remove('optional.note');
  final absent = InventoryDto.fromJson(withoutNote);
  check(!absent.optionalNote.isPresent, 'optional nullable absence');
  check(!absent.toJson().containsKey('optional.note'), 'omit null-free absence');
  final present = InventoryDto.fromJson({...withoutNote, 'optional.note': 'set'});
  check(present.optionalNote.value == 'set', 'retains non-null optional value');

  final constructor = InventoryDto(
    itemId: 1, title: 'manual', requiredAlias: null,
    optionalNote: const InventoryDtoOptional<String?>.present(null),
  );
  final constructed = constructor.toJson();
  check(constructed.containsKey('required_alias'), 'required null is serialized');
  check(constructed.containsKey('optional.note'), 'explicit constructor null');
  check(!constructed.containsKey('price'), 'optional number omitted');

  rejects(() => InventoryDto.fromJson({...payload}..remove('required_alias')));
  rejects(() => InventoryDto.fromJson({...payload, r'weird"$key': null}));
  rejects(() => InventoryDto.fromJson({...payload, 'item-id': '7'}));
  rejects(() => InventoryDto.fromJson({...payload, 'item-id': 7.0}));
  rejects(() => InventoryDto.fromJson({...payload, 'price': double.infinity}));
  rejects(() => InventoryDto.fromJson({...payload, 'unknown': true}));
  rejects(() => const InventoryDto(
    itemId: 1, title: 'invalid', requiredAlias: null, price: double.nan,
  ).toJson());

  final nested = InventoryDto.fromJson({...payload, 'optional': {
    'values': [[1.25, null], []],
  }});
  final InventoryDtoOptional2? optional = nested.optional.value;
  final List<List<num?>>? values = optional?.values.value;
  check(values?.first.last == null && values?.first.first == 1.25, 'typed nested dimensions');
  check(
    jsonEncode(nested.toJson()['optional']) == '{"values":[[1.25,null],[]]}',
    'nested typed values round trip',
  );
  final nullObject = InventoryDto.fromJson({...payload, 'optional': null});
  check(nullObject.optional.isPresent && nullObject.optional.value == null, 'explicit null object');
  check(nullObject.toJson().containsKey('optional'), 'emit explicit null object');
  final nullArray = InventoryDto.fromJson({...payload, 'optional': {'values': null}});
  check(jsonEncode(nullArray.toJson()['optional']) == '{"values":null}', 'null array');
  rejects(() => InventoryDto.fromJson({...payload, 'optional': {'unknown': true}}));
  rejects(() => InventoryDto.fromJson({...payload, 'optional': {'values': [[false]]}}));
  rejects(() => InventoryDto.fromJson({...payload, 'optional': {'values': [[double.infinity]]}}));
  rejects(() => InventoryDto.fromJson({...payload, 'optional': {'values': [null]}}));

  final old = LegacyDto.fromJson({'legacy-value': null, 'extra': 42});
  check(old.legacyValue.isPresent && old.legacyValue.value == null, 'OpenAPI 3.0 nullable');
  check(jsonEncode(old.toJson()) == '{"legacy-value":null}', 'open schema projects known fields');
  check(!LegacyDto.fromJson({}).legacyValue.isPresent, 'legacy absent distinct');
}
''');
      final result = await Process.run(Platform.resolvedExecutable, [
        script.path,
      ], workingDirectory: root.path);
      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    },
  );

  test('rejects unsupported constraints and reference schemas', () {
    final unsupported = <Map<String, Object?>>[
      {'type': 'string', 'minLength': 3},
      {'type': 'string', 'format': 'date'},
      {'type': 'integer', 'minimum': 0},
      {'type': 'boolean', 'default': false},
      {
        'type': 'array',
        'items': {'type': 'string'},
        'minItems': 1,
      },
      {'type': 'object'},
      {r'$ref': '#/components/schemas/Other'},
      {r'$ref': 'https://example.invalid/models/Other'},
      {'oneOf': []},
    ];
    for (final property in unsupported) {
      final service = ApiModelService(_document(_object({'value': property})));
      expect(
        () => service.render('Inventory', 'inventory'),
        throwsFormatException,
        reason: '$property',
      );
    }
  });

  test('resolves encoded aliases and rejects unsafe reference graphs', () {
    final schema = _object({
      'enabled': {'type': 'boolean'},
    });
    Map<String, dynamic> contract(Map<String, Object?> schemas) => {
      'openapi': '3.1.0',
      'components': {'schemas': schemas},
    };
    final model = ApiModelService(
      contract({
        'Inventory': {r'$ref': '#/components/schemas/Enc%6fded'},
        'Encoded': schema,
      }),
    ).render('Inventory', 'inventory');
    expect(model.values.single, contains('final bool? enabled;'));

    for (final invalid in [
      {r'$ref': '#/components/schemas/Inventory'},
      {r'$ref': '#/components/schemas/Inventory%', 'type': 'object'},
      {r'$ref': '#/components/schemas/Inventory%'},
      {r'$ref': '#/components/schemas/Inventory~2'},
      {r'$ref': '#/components/schemas/Encoded/properties/enabled'},
      {r'$ref': 'file:///tmp/model.yaml'},
      {r'$ref': '#/components/schemas/Encoded', 'minProperties': 1},
      {r'$ref': '#/components/schemas/Scoped'},
    ]) {
      final service = ApiModelService(
        contract({
          'Inventory': _object({'value': invalid}),
          'Encoded': schema,
          'Scoped': {...schema, r'$id': 'https://example.invalid/nested'},
        }),
      );
      expect(
        () => service.render('Inventory', 'inventory'),
        throwsFormatException,
      );
    }
    Object deep = {'type': 'string'};
    for (var level = 0; level < 50; level++) {
      deep = {'type': 'array', 'items': deep};
    }
    final deepModel = ApiModelService(
      contract({
        'Inventory': _object({'value': deep}),
      }),
    );
    expect(
      () => deepModel.render('Inventory', 'inventory'),
      throwsA(_formatError('generation limits')),
    );
  });

  test('rejects ambiguous fields, collisions, and reserved identifiers', () {
    final scalar = {'type': 'boolean'};
    const reserved = ['class', 'from_json', 'hash_code', 'runtimeType'];
    for (final field in reserved) {
      final service = ApiModelService(_document(_object({field: scalar})));
      expect(
        () => service.render('Inventory', 'inventory'),
        throwsA(_formatError('reserved Dart member')),
        reason: field,
      );
    }
    final collisions = ApiModelService(
      _document(_object({'field-name': scalar, 'field_name': scalar})),
    );
    expect(
      () => collisions.render('Inventory', 'inventory'),
      throwsA(_formatError('collide')),
    );
    final unnamed = ApiModelService(_document(_object({'123': scalar})));
    expect(
      () => unnamed.render('Inventory', 'inventory'),
      throwsA(_formatError('Cannot map')),
    );
    final valid = ApiModelService(_document(_object({'enabled': scalar})));
    expect(
      () => valid.render('Inventory', 'map'),
      throwsA(_formatError('shadow')),
    );
    expect(
      () => valid.render('Inventory', '../escape'),
      throwsA(_formatError('snake_case')),
    );
    expect(
      () => valid.render('Missing', 'inventory'),
      throwsA(_formatError('Unknown schema component')),
    );
  });

  test('validates required fields and dialect-specific nullability', () {
    final invalid = [
      _document(
        _object(
          {
            'value': {'type': 'string'},
          },
          required: ['other'],
        ),
      ),
      _document(
        _object(
          {
            'value': {'type': 'string'},
          },
          required: ['value', 'value'],
        ),
      ),
      _document(
        _object({
          'value': {
            'type': ['string', 'number'],
          },
        }),
      ),
      _document(
        _object({
          'value': {'type': 'string', 'nullable': true},
        }),
      ),
      _document(
        _object({
          'value': {'type': 'string', 'nullable': 'yes'},
        }),
        version: '3.0.0',
      ),
      _document(
        _object({
          'value': {
            'type': ['string', 'null'],
          },
        }),
        version: '3.0.0',
      ),
      _document({
        'type': 'object',
        'properties': {
          'value': {'type': 'string'},
        },
        'additionalProperties': {'type': 'string'},
      }),
    ];
    for (final document in invalid) {
      final service = ApiModelService(document);
      expect(
        () => service.render('Inventory', 'inventory'),
        throwsFormatException,
        reason: '$document',
      );
    }
    expect(() => ApiModelService({'openapi': '3.2.0'}), throwsFormatException);
  });
}
