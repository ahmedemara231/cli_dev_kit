import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/contract_catalog.dart';
import 'package:flutter_devkit/src/project.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

Map<String, Object?> _openApi(
  Map<String, Object?> paths, {
  Map<String, Object?> extras = const {},
}) => {
  'openapi': '3.1.0',
  'info': {'title': 'Demo', 'version': '1'},
  'paths': paths,
  ...extras,
};

Map<String, Object?> _operation({
  String? id,
  List<String> statuses = const ['200'],
  Map<String, Object?> extras = const {},
}) => {
  if (id != null) 'operationId': id,
  'responses': {
    for (final code in statuses) code: {'description': 'HTTP $code'},
  },
  ...extras,
};

List<Map<String, Object?>> _operations(Map<String, Object?> diff, String key) =>
    diff[key] as List<Map<String, Object?>>;

void main() {
  late Directory root;
  late ContractCatalog catalog;

  File stored(String id) =>
      File(p.join(root.path, ContractCatalog.pathFor(id)));

  void save(String id, Map<String, Object?> data) {
    stored(id)
      ..createSync(recursive: true)
      ..writeAsStringSync(jsonEncode(data));
  }

  setUp(() {
    root = Directory.systemTemp.createTempSync('devkit_contract_catalog_');
    catalog = ContractCatalog(Project.find(path: root.path));
  });

  tearDown(() => root.deleteSync(recursive: true));

  test('compares a selected pagination response property without an extension change', () {
    Map<String, Object?> input(Object? type) => _openApi({
      '/items': {
        'get': _operation(
          extras: {
            'parameters': [
              {'name': 'cursor', 'in': 'query'},
            ],
            'x-devkit-pagination': {
              'mode': 'cursor',
              'position_parameter': 'cursor',
              'continuation': {
                'response_status': '200',
                'media_type': 'application/json',
                'property': 'next',
              },
            },
            'responses': {
              '200': {
                'content': {
                  'application/json': {
                    'schema': {
                      'type': 'object',
                      'properties': {
                        if (type != null) 'next': {'type': type},
                      },
                    },
                  },
                },
              },
            },
          },
        ),
      },
    });
    save('before', input('string'));
    save('after', input(['string', 'null']));
    save('missing', input(null));
    Map paginatedDiff(String candidate) =>
        _operations(
              catalog.diff('before', candidate),
              'changed',
            ).single['pagination_declaration_changes']
            as Map;
    final changed = paginatedDiff('after');
    expect(changed['status'], 'observed');
    expect(changed['changed_fields'], ['continuation_evidence']);
    expect(
      changed['before']['continuation_evidence']['nullable_by_type'],
      false,
    );
    expect(changed['after']['continuation_evidence']['nullable_by_type'], true);
    expect(changed['runtime'], 'unverified');
    final missing = paginatedDiff('missing');
    expect(missing['status'], 'partial');
    expect(
      missing['after']['continuation_evidence']['diagnostic'],
      'missing_continuation_property',
    );
    expect(missing, isNot(contains('changed_fields')));
  });

  test('compares declared pagination and retains missing query bindings', () {
    Map<String, Object?> operation(
      String? mode,
      String query, {
      bool bind = true,
    }) => _operation(
      extras: {
        'parameters': [
          if (bind) {'name': query, 'in': 'query'},
        ],
        if (mode != null)
          'x-devkit-pagination': {'mode': mode, 'position_parameter': query},
      },
    );
    Map<String, Object?> contract(bool updated) => _openApi({
      '/mode': {
        'get': operation(
          updated ? 'offset' : 'cursor',
          updated ? 'offset' : 'cursor',
        ),
      },
      '/added': {'get': operation(updated ? 'page' : null, 'page')},
      '/removed': {'get': operation(updated ? null : 'page', 'page')},
      '/missing': {'get': operation('cursor', 'cursor', bind: !updated)},
    });
    save('before', contract(false));
    save('after', contract(true));
    final diff = catalog.diff('before', 'after');
    final rows = {
      for (final operation in _operations(diff, 'changed'))
        operation['path']: operation['pagination_declaration_changes'] as Map,
    };
    expect(rows['/mode']!['changed_fields'], ['mode', 'position_parameter']);
    expect(rows['/mode']!['runtime'], 'unverified');
    expect(rows['/added']!['before'], {'status': 'not_declared'});
    expect(rows['/removed']!['after'], {'status': 'not_declared'});
    expect(rows['/missing']!['status'], 'partial');
    expect(rows['/missing']!['after']['missing_query_parameters'], ['cursor']);
    expect(rows['/missing'], isNot(contains('changed_fields')));
  });

  test('compares effective OpenAPI parameter schemas and content media', () {
    Map<String, Object?> input(bool updated) => _openApi({
      '/items': {
        'parameters': [
          {
            'name': 'filter',
            'in': 'query',
            'content': {
              if (updated)
                'text/plain': {
                  'schema': {'type': 'integer'},
                }
              else
                'application/json; profile=withheld_profile': {
                  'schema': {
                    'type': ['string', 'null'],
                  },
                },
            },
          },
          {
            'name': 'sort',
            'in': 'query',
            'schema': updated
                ? {r'$ref': '#/components/schemas/WithheldMissing'}
                : {'type': 'string'},
          },
        ],
        'get': _operation(),
      },
    });
    save('before', input(false));
    save('after', input(true));
    final diff = catalog.diff('before', 'after');
    final changes = _operations(diff, 'changed').single;
    final report = changes['parameter_declaration_changes'] as Map;
    expect(report['changes'], isEmpty);
    expect(report['schema_compatibility'], 'unverified');
    expect(report['schema_declarations'], {
      'status': 'partial',
      'changes': [
        {
          'name': 'filter',
          'in': 'query',
          'changed_fields': ['types', 'nullable_by_type', 'media_type'],
          'before': {
            'types': ['null', 'string'],
            'nullable_by_type': true,
            'media_type': 'application/json',
          },
          'after': {
            'types': ['integer'],
            'nullable_by_type': false,
            'media_type': 'text/plain',
          },
        },
      ],
      'unresolved': [
        {
          'name': 'sort',
          'in': 'query',
          'before_status': 'observed',
          'after_status': 'partial',
        },
      ],
      'review_findings': [
        {
          'name': 'filter',
          'in': 'query',
          'code': 'request_parameter_declared_types_removed',
          'types': ['null', 'string'],
        },
        {
          'name': 'filter',
          'in': 'query',
          'code': 'request_parameter_declared_media_changed',
          'before': 'application/json',
          'after': 'text/plain',
        },
      ],
    });
    expect(jsonEncode(diff), isNot(contains('withheld_profile')));
    expect(jsonEncode(diff), isNot(contains('WithheldMissing')));
  });

  test('flags parameter type narrowing but preserves reverse coverage', () {
    Map<String, Object?> input(String type) => _openApi({
      '/items': {
        'get': _operation(
          extras: {
            'parameters': [
              {
                'name': 'limit',
                'in': 'query',
                'schema': {'type': type},
              },
            ],
          },
        ),
      },
    });
    save('wide', input('number'));
    save('narrow', input('integer'));
    Map review(String before, String after) =>
        (_operations(
                  catalog.diff(before, after),
                  'changed',
                ).single['parameter_declaration_changes']
                as Map)['schema_declarations']
            as Map;
    expect(review('wide', 'narrow')['review_findings'], [
      {
        'name': 'limit',
        'in': 'query',
        'code': 'request_parameter_declared_types_removed',
        'types': ['number'],
      },
    ]);
    expect(review('narrow', 'wide'), isNot(contains('review_findings')));
  });

  test(
    'lists only sorted regular catalog files whose identifiers are valid',
    () {
      expect(catalog.list(), isEmpty);
      save('zeta', _openApi({}));
      save('alpha', _openApi({}));
      final folder = stored('alpha').parent.path;
      File(p.join(folder, 'Upper.json')).createSync();
      File(p.join(folder, 'notes.yaml')).createSync();
      File(p.join(folder, 'bad.name.json')).createSync();
      Directory(p.join(folder, 'nested.json')).createSync();
      File(p.join(folder, 'broken.json')).writeAsStringSync('{');

      expect(catalog.list(), ['alpha', 'broken', 'zeta']);
      expect(() => catalog.load('broken'), throwsFormatException);
    },
  );

  test('validates local JSON structure and loads indexed operations', () {
    save(
      'alpha',
      _openApi({
        '/items': {'get': _operation(id: 'listItems')},
      }),
    );
    expect(catalog.load('alpha').operations().single['id'], 'listItems');
    final unreadable = stored('alpha');
    unreadable.writeAsStringSync('[]');
    expect(() => catalog.load('alpha'), throwsFormatException);
    unreadable.writeAsStringSync(
      '{"openapi":"3.1.0","paths":{},"x-n":1e999999}',
    );
    expect(() => catalog.load('alpha'), throwsFormatException);
    expect(() => catalog.load('missing'), throwsFormatException);
    for (final id in ['../outside', r'a\outside', 'Name', 'nul']) {
      expect(() => catalog.load(id), throwsFormatException, reason: id);
    }
  });

  test('inspects effective parameters from path items and operations', () {
    Map<String, Object?> parameter(
      String name,
      String location, {
      bool? required,
    }) => {
      'name': name,
      'in': location,
      if (required != null) 'required': required,
      'schema': {'type': 'string'},
    };

    save(
      'items',
      _openApi(
        {
          '/items/{id}': {r'$ref': '#/components/pathItems/Items'},
        },
        extras: {
          'components': {
            'pathItems': {
              'Items': {
                'parameters': [
                  {r'$ref': '#/components/parameters/Base~1Limit'},
                  parameter('id', 'path', required: true),
                ],
                'get': _operation(id: 'getItem'),
                'patch': _operation(
                  id: 'updateItem',
                  extras: {
                    'parameters': [
                      {r'$ref': '#/components/parameters/Override'},
                      parameter('limit', 'header'),
                      parameter('session', 'cookie'),
                    ],
                  },
                ),
              },
            },
            'parameters': {
              'Base/Limit': {
                'name': 'limit',
                'in': 'query',
                'schema': {'type': 'integer', 'default': 42},
                'example': 'unpublished-example',
              },
              'Override': {r'$ref': '#/components/parameters/Limit'},
              'Limit': parameter('limit', 'query', required: true),
            },
          },
        },
      ),
    );

    final summaries = catalog.load('items').operations();
    final operations = catalog.operations('items');
    expect(operations, [
      {
        ...summaries[0],
        'parameters': [
          {'name': 'id', 'in': 'path', 'required': true},
          {'name': 'limit', 'in': 'query', 'required': false},
        ],
        'parameter_diagnostics': [],
      },
      {
        ...summaries[1],
        'parameters': [
          {'name': 'session', 'in': 'cookie', 'required': false},
          {'name': 'limit', 'in': 'header', 'required': false},
          {'name': 'id', 'in': 'path', 'required': true},
          {'name': 'limit', 'in': 'query', 'required': true},
        ],
        'parameter_diagnostics': [],
      },
    ]);
  });

  test('reports unsafe or unknown parameters without publishing inputs', () {
    final credentialName = 'ghp_${List.filled(36, 'a').join()}';
    save(
      'items',
      _openApi(
        {
          '/items': {
            'parameters': {'private': 'unpublished-list'},
            'get': _operation(
              extras: {
                'parameters': [
                  {r'$ref': 'https://example.invalid?token=unpublished-url'},
                  {r'$ref': 'file:///unpublished-file.json'},
                  {r'$ref': '#/components/parameters/UnpublishedMissing'},
                  {r'$ref': '#/components/parameters/Cycle'},
                  {r'$dynamicRef': '#unpublished-target'},
                  {r'$ref': 12},
                  {'name': 'private', 'in': 'query', 'required': null},
                  {'name': 'id', 'in': 'path', 'required': false},
                  {'name': credentialName, 'in': 'header'},
                  {'name': 'Bearer unpublished-credential', 'in': 'header'},
                  {'name': 'dup', 'in': 'query'},
                  {'name': 'dup', 'in': 'query', 'required': true},
                  {'name': 'visible', 'in': 'query'},
                ],
              },
            ),
          },
        },
        extras: {
          'components': {
            'parameters': {
              'Cycle': {r'$ref': '#/components/parameters/%43ycle'},
            },
          },
        },
      ),
    );

    final operation = catalog.operations('items').single;
    expect(operation['parameters'], [
      {'name': 'visible', 'in': 'query', 'required': false},
    ]);
    expect(operation['parameter_diagnostics'], [
      {'code': 'malformed_parameters', 'scope': 'path_item'},
      for (var index = 0; index <= 4; index++)
        {'code': 'unresolved_reference', 'scope': 'operation', 'index': index},
      for (var index = 5; index <= 7; index++)
        {'code': 'malformed_parameter', 'scope': 'operation', 'index': index},
      for (var index = 8; index <= 9; index++)
        {'code': 'unsafe_parameter_name', 'scope': 'operation', 'index': index},
      {'code': 'duplicate_parameter', 'scope': 'operation', 'index': 11},
    ]);
    final encoded = jsonEncode(operation);
    expect(encoded, isNot(contains('unpublished')));
    expect(encoded, isNot(contains(credentialName)));
  });

  test('rejects symlinked files and catalog directories', () {
    save('regular', _openApi({}));
    Link(stored('linked').path).createSync(stored('regular').path);
    expect(catalog.list(), ['regular']);
    expect(() => catalog.load('linked'), throwsFormatException);

    final folder = stored('regular').parent;
    final target = folder.renameSync(p.join(root.path, 'target'));
    Link(folder.path).createSync(target.path);
    expect(catalog.list, throwsFormatException);
    expect(() => catalog.load('regular'), throwsFormatException);
  }, skip: Platform.isWindows);

  test('matches operations without operation IDs by exact method and path', () {
    save(
      'before',
      _openApi({
        '/items': {'get': _operation()},
        '/gone': {
          'delete': _operation(statuses: ['204']),
        },
      }),
    );
    save(
      'after',
      _openApi({
        '/items': {
          'get': _operation(),
          'put': _operation(statuses: ['201']),
        },
      }),
    );
    final diff = catalog.diff('before', 'after');
    final added = _operations(diff, 'added').single;
    expect(added['method'], 'PUT');
    expect(added['path'], '/items');
    expect(added['id'], isNull);
    final removed = _operations(diff, 'removed').single;
    expect(removed['method'], 'DELETE');
    expect(removed['path'], '/gone');
    expect(diff['unchanged'], 1);
    expect(diff['potential_breaking'], isTrue);
    expect(diff['review_required'], isTrue);
  });

  test('binds equivalent OpenAPI comparisons to distinct stored bytes', () {
    final document = _openApi({
      '/items': {'get': _operation(id: 'readItems')},
    });
    save('before', document);
    save('after', document);
    stored('after').writeAsStringSync('\r\n  ', mode: FileMode.append);
    final before = stored('before').readAsBytesSync();
    final after = stored('after').readAsBytesSync();
    final diff = catalog.diff('before', 'after');
    expect(diff['unchanged'], 1);
    expect(diff['review_required'], isFalse);
    expect(diff['before_record'], {
      'path': '.devkit/contracts/before.json',
      'sha256': sha256.convert(before).toString(),
    });
    expect(diff['after_record'], {
      'path': '.devkit/contracts/after.json',
      'sha256': sha256.convert(after).toString(),
    });
    expect(diff['before_record'], isNot(diff['after_record']));
    expect(diff, isNot(contains('before_source')));
    expect(diff, isNot(contains('after_source')));
    expect(stored('before').readAsBytesSync(), before);
    expect(stored('after').readAsBytesSync(), after);
  });

  test('compares nested payload property declarations and requiredness', () {
    const scalar = {'type': 'string', 'example': 'withheld_literal'};
    Map<String, Object?> media(Map<String, Object?> schema) => {
      'content': {
        'application/json': {'schema': schema},
      },
    };
    Map<String, Object?> contract({required bool candidate}) => _openApi(
      {
        '/items': {
          'post': _operation(
            extras: {
              'requestBody': media({
                'type': 'object',
                'properties': {
                  'items': {
                    'type': 'array',
                    'items': {r'$ref': '#/components/schemas/Item'},
                  },
                },
              }),
              'responses': {
                '400': media({
                  'type': 'object',
                  'required': candidate ? ['message'] : ['message', 'message'],
                  'properties': {
                    'message': scalar,
                    if (!candidate) 'withheld_name@example.invalid': scalar,
                  },
                }),
              },
            },
          ),
        },
      },
      extras: {
        'components': {
          'schemas': {
            'Item': {
              'type': 'object',
              'required': candidate ? ['label', 'tag'] : ['temporary'],
              'properties': {
                'label': scalar,
                if (candidate) 'tag': scalar else 'temporary': scalar,
              },
            },
          },
        },
      },
    );
    save('before', contract(candidate: false));
    save('after', contract(candidate: true));
    final diff = catalog.diff('before', 'after');
    final operation = _operations(diff, 'changed').single;
    final payload = operation['payload_declaration_changes'] as Map;
    expect(payload['changes'], isEmpty);
    expect(payload['schema_compatibility'], 'unverified');
    final properties = payload['property_declarations'] as Map;
    Map<String, Object?> requestField(String name) => {
      'in': 'request',
      'media_type': 'application/json',
      'path': [
        {'property': 'items'},
        {'array_items': true},
        {'property': name},
      ],
    };
    expect(properties['changes'], [
      {
        ...requestField('label'),
        'change': 'property_requiredness_changed',
        'before': false,
        'after': true,
      },
      {
        ...requestField('tag'),
        'change': 'property_added',
        'declared_required': true,
      },
      {
        ...requestField('temporary'),
        'change': 'property_removed',
        'declared_required': true,
      },
    ]);
    expect(properties['unresolved'], [
      {
        'in': 'response',
        'response_status': '400',
        'media_type': 'application/json',
        'path': [],
        'code': 'partial_property_declarations',
        'before_complete': false,
        'after_complete': true,
      },
      {
        'in': 'response',
        'response_status': '400',
        'media_type': 'application/json',
        'path': [
          {'property': 'message'},
        ],
        'code': 'property_requiredness_unavailable',
        'before': null,
        'after': true,
      },
    ]);
    expect(payload['review_findings'], [
      {...requestField('label'), 'code': 'request_property_requirement_added'},
      {...requestField('tag'), 'code': 'request_property_requirement_added'},
    ]);
    expect(jsonEncode(diff), isNot(contains('withheld_')));
  });

  test('reports directional type and response guarantee review findings', () {
    Map<String, Object?> media(Object type, {bool? nullable}) => {
      'schema': {'type': type, if (nullable != null) 'nullable': nullable},
    };
    Map<String, Object?> content(Map<String, Object?> entries) => {
      'content': entries,
    };
    Map<String, Object?> contract({required bool candidate}) => _openApi(
      {
        '/items': {
          'post': _operation(
            extras: {
              'requestBody': content({
                'application/json': media(
                  candidate ? 'integer' : 'number',
                  nullable: !candidate,
                ),
                'text/plain': media(candidate ? 'number' : 'integer'),
              }),
              'responses': {
                '200': content({
                  'application/json': media(candidate ? 'number' : 'integer'),
                }),
                '201': content({
                  'application/json': media(candidate ? 'integer' : 'number'),
                }),
                '400': content({
                  'application/problem+json': {
                    'schema': {
                      'type': 'object',
                      'required': candidate ? [] : ['message', 'retired'],
                      'properties': {
                        'message': {'type': 'string'},
                        if (!candidate) 'retired': {'type': 'boolean'},
                      },
                    },
                  },
                }),
              },
            },
          ),
        },
      },
      extras: {'openapi': '3.0.3'},
    );
    save('before', contract(candidate: false));
    save('after', contract(candidate: true));
    final diff = catalog.diff('before', 'after');
    final operation = _operations(diff, 'changed').single;
    final payload = operation['payload_declaration_changes'] as Map;
    expect(payload['schema_compatibility'], 'unverified');
    expect(payload['review_findings'], [
      {
        'in': 'request',
        'media_type': 'application/json',
        'code': 'request_declared_types_removed',
        'types': ['null', 'number'],
      },
      {
        'in': 'response',
        'response_status': '200',
        'media_type': 'application/json',
        'code': 'response_declared_types_added',
        'types': ['number'],
      },
      {
        'in': 'response',
        'response_status': '400',
        'media_type': 'application/problem+json',
        'path': [
          {'property': 'message'},
        ],
        'code': 'response_property_guarantee_removed',
      },
      {
        'in': 'response',
        'response_status': '400',
        'media_type': 'application/problem+json',
        'path': [
          {'property': 'retired'},
        ],
        'code': 'response_property_guarantee_removed',
      },
    ]);
  });

  test('compares bounded payload declarations by operation and media', () {
    Map<String, Object?> media(Object? type) => {
      if (type != null) 'schema': {'type': type, 'example': 'withheld_value'},
    };
    Map<String, Object?> content(Map<String, Object?> entries) => {
      'content': entries,
    };
    Map<String, Object?> contract({required bool updated}) => _openApi(
      {
        '/items': {
          'post': _operation(
            extras: {
              'requestBody': content({
                'application/json': media('object'),
                if (!updated)
                  'application/json; charset=withheld_parameter': media(
                    'string',
                  ),
                if (!updated) 'application/xml': media('object'),
                if (updated) 'multipart/form-data': media('object'),
              }),
              'responses': {
                '200': {r'$ref': '#/components/responses/Success'},
                '404': content({
                  'application/problem+json': media(updated ? 'object' : null),
                }),
                '422': updated
                    ? content({'application/problem+json': media('object')})
                    : {r'$ref': 'https://example.invalid/withheld_response'},
              },
            },
          ),
        },
      },
      extras: {
        'components': {
          'responses': {
            'Success': content({
              'application/json': media(
                updated ? ['null', 'number'] : 'number',
              ),
            }),
          },
        },
      },
    );
    save('before', contract(updated: false));
    save('after', contract(updated: true));
    final oldBytes = stored('before').readAsBytesSync();
    final newBytes = stored('after').readAsBytesSync();
    final diff = catalog.diff('before', 'after');
    final operation = _operations(diff, 'changed').single;
    expect(operation['changed_fields'], contains('referenced_definitions'));
    expect(operation['potential_breaking'], isTrue);
    final payload = operation['payload_declaration_changes'] as Map;
    expect(payload['comparison_scope'], 'declared_payload_root_types');
    expect(payload['schema_compatibility'], 'unverified');
    expect(payload['changes'], [
      {
        'in': 'request',
        'media_type': 'application/xml',
        'change': 'media_removed',
      },
      {
        'in': 'request',
        'media_type': 'multipart/form-data',
        'change': 'media_added',
      },
      {
        'in': 'response',
        'response_status': '200',
        'media_type': 'application/json',
        'change': 'root_declaration_changed',
        'changed_fields': ['types', 'nullable_by_type'],
        'before': {
          'types': ['number'],
          'nullable_by_type': false,
        },
        'after': {
          'types': ['null', 'number'],
          'nullable_by_type': true,
        },
      },
    ]);
    expect(payload['unresolved'], [
      {
        'in': 'request',
        'media_type': 'application/json',
        'code': 'root_type_unavailable',
        'before': 'ambiguous',
        'after': 'observed',
      },
      {
        'in': 'response',
        'response_status': '404',
        'media_type': 'application/problem+json',
        'code': 'root_type_unavailable',
        'before': 'not_declared',
        'after': 'observed',
      },
      {
        'in': 'response',
        'response_status': '422',
        'code': 'partial_media_declarations',
        'before': 'partial',
        'after': 'observed',
      },
    ]);
    expect(jsonEncode(diff), isNot(contains('withheld_')));
    expect(stored('before').readAsBytesSync(), oldBytes);
    expect(stored('after').readAsBytesSync(), newBytes);
  });

  test(
    'reports operation ID, request body presence, and response status changes',
    () {
      save(
        'before',
        _openApi({
          '/items': {
            'post': _operation(id: 'create', statuses: ['200', '400']),
          },
        }),
      );
      save(
        'after',
        _openApi({
          '/items': {
            'post': _operation(
              id: 'createItem',
              statuses: ['201', '400'],
              extras: {
                'requestBody': {'description': 'Input'},
              },
            ),
          },
        }),
      );
      final change = _operations(
        catalog.diff('before', 'after'),
        'changed',
      ).single;
      expect(change['changed_fields'], [
        'operation.operationId',
        'operation.requestBody',
        'operation.responses',
      ]);
      expect(change['added_statuses'], ['201']);
      expect(change['removed_statuses'], ['200']);
      expect((change['before'] as Map)['requestBody'], isFalse);
      expect((change['after'] as Map)['requestBody'], isTrue);
      expect(change['potential_breaking'], isTrue);
    },
  );

  test(
    'ignores map key ordering and treats description changes as metadata',
    () {
      save(
        'before',
        _openApi({
          '/items': {
            'get': _operation(
              statuses: ['200', '400'],
              extras: {
                'description': 'Old description',
                'tags': ['one', 'two'],
              },
            ),
          },
        }),
      );
      save(
        'after',
        _openApi(
          {
            '/items': {
              'get': _operation(
                statuses: ['400', '200'],
                extras: {
                  'tags': ['one', 'two'],
                  'description': 'New description',
                },
              ),
            },
          },
          extras: {
            'info': {'title': 'Renamed demo', 'version': '1'},
          },
        ),
      );
      final diff = catalog.diff('before', 'after');
      expect(diff['metadata_changes'], ['info']);
      final change = _operations(diff, 'changed').single;
      expect(change['changed_fields'], ['operation.description']);
      expect(change['added_statuses'], isEmpty);
      expect(change['removed_statuses'], isEmpty);
      expect(diff['potential_breaking'], isFalse);
      expect(diff['review_required'], isFalse);
    },
  );

  test('follows recursive local references and ignores unused components', () {
    Map<String, Object?> spec(String type, String unrelated) => _openApi(
      {
        '/items': {r'$ref': '#/components/pathItems/Items'},
      },
      extras: {
        'components': {
          'pathItems': {
            'Items': {
              'get': _operation(
                extras: {
                  'responses': {
                    '200': {r'$ref': '#/components/responses/Result'},
                  },
                },
              ),
            },
          },
          'responses': {
            'Result': {
              'content': {
                'application/json': {
                  'schema': {r'$ref': '#/components/schemas/Tree~1Node'},
                },
              },
            },
          },
          'schemas': {
            'Tree/Node': {
              'type': 'object',
              'properties': {
                'child': {r'$ref': '#/components/schemas/Tree~1Node'},
                'value': {r'$ref': '#/components/schemas/Value'},
              },
            },
            'Value': {'type': type},
            'Unused': {'type': unrelated},
          },
        },
      },
    );

    save('before', spec('integer', 'number'));
    save('ignored', spec('integer', 'boolean'));
    save('after', spec('string', 'number'));
    expect(catalog.diff('before', 'ignored')['unchanged'], 1);
    final diff = catalog.diff('before', 'after');
    expect(diff['unresolved_references'], isEmpty);
    expect(_operations(diff, 'changed').single['changed_fields'], [
      'referenced_definitions',
    ]);
    expect(diff['potential_breaking'], isTrue);
  });

  test('reports unresolved references without publishing URL values', () {
    Map<String, Object?> spec() => _openApi({
      '/items': {
        'get': _operation(
          extras: {
            'responses': {
              '200': {r'$ref': 'https://example.invalid/spec?private=example'},
              '400': {r'$ref': '#/components/responses/Missing'},
              '401': {r'$ref': '#/components/responses/%'},
            },
          },
        ),
      },
    });
    save('before', spec());
    save('after', spec());
    final diff = catalog.diff('before', 'after');
    expect(diff['unresolved_references'], [
      {'method': 'GET', 'path': '/items', 'before': 3, 'after': 3},
    ]);
    expect(diff['unchanged'], 1);
    expect(diff['review_required'], isTrue);
    expect(jsonEncode(diff), isNot(contains('private=example')));
  });

  test('reports inherited security scheme changes only where in use', () {
    Map<String, Object?> spec(String header) => _openApi(
      {
        '/anonymous': {
          'get': _operation(extras: {'security': []}),
        },
        '/private': {'get': _operation()},
      },
      extras: {
        'security': [
          {'key': []},
        ],
        'components': {
          'securitySchemes': {
            'key': {'type': 'apiKey', 'in': 'header', 'name': header},
          },
        },
      },
    );
    save('before', spec('Origin-Key'));
    save('after', spec('New-Key'));
    final diff = catalog.diff('before', 'after');
    expect(diff['unchanged'], 1);
    final change = _operations(diff, 'changed').single;
    expect(change['path'], '/private');
    expect(change['changed_fields'], ['security_schemes']);
  });

  test('compares bounded inherited and overridden security declarations', () {
    Map<String, Object?> contract({required bool candidate}) => _openApi(
      {
        '/anonymous': {
          'get': _operation(extras: {if (candidate) 'security': []}),
        },
        '/inherited': {'get': _operation()},
        '/partial': {
          'get': _operation(
            extras: {
              if (candidate)
                'security': [
                  {'Missing': []},
                ],
            },
          ),
        },
        '/public': {
          'get': _operation(extras: {'security': []}),
        },
        '/reordered': {
          'get': _operation(
            extras: {
              'security': [
                if (candidate) <String, Object?>{},
                {
                  'OAuth': ['withheld_explicit_scope'],
                },
                if (!candidate) <String, Object?>{},
              ],
            },
          ),
        },
      },
      extras: {
        'security': [
          {
            'OAuth': [
              candidate ? 'withheld_after_scope' : 'withheld_before_scope',
            ],
          },
        ],
        'components': {
          'securitySchemes': {
            'OAuth': {
              'type': 'oauth2',
              'flows': {
                'clientCredentials': {
                  'tokenUrl':
                      'https://example.invalid/withheld_token_destination',
                  'scopes': {
                    'withheld_before_scope': '',
                    'withheld_after_scope': '',
                    'withheld_explicit_scope': '',
                  },
                },
              },
            },
          },
        },
      },
    );
    save('before', contract(candidate: false));
    save('after', contract(candidate: true));
    final diff = catalog.diff('before', 'after');
    final byPath = {
      for (final operation in _operations(diff, 'changed'))
        operation['path']: operation['security_declaration_changes'] as Map,
    };
    expect(byPath.keys, ['/anonymous', '/inherited', '/partial', '/reordered']);
    expect(diff['unchanged'], 1);
    final anonymous = byPath['/anonymous']!;
    expect(anonymous['comparison_scope'], 'declared_security_requirements');
    expect(anonymous['before']['source'], 'document');
    expect(anonymous['after']['source'], 'operation');
    expect(anonymous['after']['declares_anonymous_alternative'], isTrue);
    expect(anonymous['changed_fields'], [
      'source',
      'declares_anonymous_alternative',
      'alternatives',
    ]);
    final inherited = byPath['/inherited']!;
    expect(inherited['changed_fields'], isEmpty);
    expect(inherited['scope_identities'], 'unverified');
    expect(inherited['enforcement'], 'unverified');
    expect(inherited['before']['alternatives'].single['requirements'].single, {
      'name': 'OAuth',
      'status': 'observed',
      'type': 'oauth2',
      'requirement_count': 1,
    });
    final partial = byPath['/partial']!;
    expect(partial['status'], 'partial');
    expect(partial['after']['alternatives'].single['requirements'].single, {
      'name': 'Missing',
      'status': 'unresolved_scheme',
      'requirement_count': 0,
    });
    expect(byPath['/reordered']!['changed_fields'], isEmpty);
    expect(jsonEncode(diff), isNot(contains('withheld_')));
  });

  test('compares inherited parameters only where they apply', () {
    Map<String, Object?> parameter(String location, String type) => {
      'name': 'limit',
      'in': location,
      'schema': {'type': type},
    };
    const shared = {r'$ref': '#/components/parameters/SharedLimit'};
    const override = {r'$ref': '#/components/parameters/OverrideLimit'};
    Map<String, Object?> spec(String type, {required bool includeShadowed}) =>
        _openApi(
          {
            '/items': {
              'parameters': [shared],
              'get': _operation(),
              'put': _operation(
                extras: {
                  'parameters': [parameter('query', 'integer')],
                },
              ),
              'post': _operation(
                extras: {
                  'parameters': [override],
                },
              ),
              'delete': _operation(
                extras: {
                  'parameters': [parameter('header', 'integer')],
                },
              ),
            },
            '/shadowed': {
              if (includeShadowed) 'parameters': [parameter('query', type)],
              'get': _operation(
                extras: {
                  'parameters': [override],
                },
              ),
            },
          },
          extras: {
            'components': {
              'parameters': {
                'SharedLimit': parameter('query', type),
                'OverrideLimit': {r'$ref': '#/components/parameters/Limit'},
                'Limit': parameter('query', 'integer'),
              },
            },
          },
        );

    save('before', spec('integer', includeShadowed: false));
    save('after', spec('string', includeShadowed: true));
    final diff = catalog.diff('before', 'after');
    expect(diff['unchanged'], 3);
    expect(diff['unresolved_references'], isEmpty);
    final changes = _operations(diff, 'changed');
    expect(changes.map((change) => change['method']), ['DELETE', 'GET']);
    for (final change in changes) {
      expect(change['path'], '/items');
      expect(change['changed_fields'], ['referenced_definitions']);
      expect(change['potential_breaking'], isTrue);
    }
  });

  test('compares effective parameter declarations and withholds unresolved identities', () {
    Map<String, Object?> parameter(
      String name,
      String location,
      bool required,
    ) => {'name': name, 'in': location, 'required': required};
    Map<String, Object?> contract(bool updated) => _openApi({
      '/items': {
        'parameters': [parameter('limit', 'query', updated)],
        'get': _operation(
          extras: {
            'parameters': [if (updated) parameter('device', 'header', false)],
          },
        ),
        'post': _operation(
          extras: {
            'parameters': [parameter('limit', 'query', false)],
          },
        ),
        'put': _operation(
          extras: {
            'parameters': [
              if (updated)
                {r'$ref': 'https://example.invalid/withheld_external'},
            ],
          },
        ),
      },
    });
    save('before', contract(false));
    save('after', contract(true));
    final diff = catalog.diff('before', 'after');
    final declarations = {
      for (final operation in _operations(diff, 'changed'))
        operation['method']: operation['parameter_declaration_changes'],
    };
    expect(diff['unchanged'], 1);
    expect(declarations['GET'], {
      'status': 'observed',
      'changes': [
        {
          'name': 'device',
          'in': 'header',
          'before_required': null,
          'after_required': false,
        },
        {
          'name': 'limit',
          'in': 'query',
          'before_required': false,
          'after_required': true,
        },
      ],
      'review_findings': [
        {
          'code': 'request_parameter_requirement_added',
          'name': 'limit',
          'in': 'query',
        },
      ],
      'schema_compatibility': 'unverified',
    });
    expect(declarations['PUT'], {
      'status': 'partial',
      'before_diagnostic_count': 0,
      'after_diagnostic_count': 1,
      'limit_reached': false,
      'schema_compatibility': 'unverified',
    });
    expect(jsonEncode(diff), isNot(contains('withheld_external')));
    final inverse = catalog.diff('after', 'before');
    expect(
      _operations(inverse, 'changed').singleWhere(
        (operation) => operation['method'] == 'GET',
      )['parameter_declaration_changes'],
      isNot(contains('review_findings')),
    );
  });

  test('keeps inherited parameters when overrides cannot be resolved', () {
    Map<String, Object?> spec(String type) => _openApi(
      {
        '/items': {
          'parameters': [
            {
              'name': 'limit',
              'in': 'query',
              'schema': {'type': type},
            },
          ],
          'get': _operation(
            extras: {
              'parameters': [
                {r'$ref': 'https://example.invalid/params?private=example'},
                {r'$ref': '#/components/parameters/Cycle'},
              ],
            },
          ),
        },
      },
      extras: {
        'components': {
          'parameters': {
            'Cycle': {r'$ref': '#/components/parameters/Cycle'},
          },
        },
      },
    );

    save('before', spec('integer'));
    save('after', spec('string'));
    final diff = catalog.diff('before', 'after');
    expect(_operations(diff, 'changed').single['changed_fields'], [
      'path_item.parameters',
    ]);
    expect(diff['unresolved_references'], [
      {'method': 'GET', 'path': '/items', 'before': 1, 'after': 1},
    ]);
    expect(diff['review_required'], isTrue);
    expect(jsonEncode(diff), isNot(contains('private=example')));
  });
}
