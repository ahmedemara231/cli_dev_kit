import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;
  const path = 'manual api.yaml';

  setUp(() => root = Directory.systemTemp.createTempSync('devkit-manual-api-'));
  tearDown(() => root.deleteSync(recursive: true));

  Future<Map> run(List<String> command, int expected) async {
    final stdout = StringBuffer();
    final stderr = StringBuffer();
    final code = await DevKitCli(
      stdout: stdout,
      stderr: stderr,
    ).run(['--project', root.path, '--json', '--offline', ...command]);
    expect(code, expected, reason: stdout.toString());
    expect(stderr.toString(), isEmpty);
    expect(stdout.toString(), isNot(contains('withheld_')));
    return (jsonDecode(stdout.toString()) as Map)['data'] as Map;
  }

  Future<Map> inspect(String input, int expected) async {
    final file = File(p.join(root.path, path))..writeAsStringSync(input);
    final bytes = file.readAsBytesSync();
    final data = await run(['api', 'inspect', path], expected);
    expect(file.readAsBytesSync(), bytes);
    expect(root.listSync().map((file) => file.path), [file.path]);
    if (expected != 2) {
      expect(data['source'], {
        'format': 'manual_api',
        'schema_version': 1,
        'path': path,
        'sha256': sha256.convert(bytes).toString(),
      });
    }
    return data;
  }

  test(
    'reports literal manual declarations with exact original provenance',
    () async {
      final result = await inspect(r'''
schema_version: 1
kind: manual_api_contract
operations:
  - id: readItem
    method: GET
    path: '/items/{id}'
    parameters:
      - {name: id, in: path, required: true}
      - {name: limit, in: query, required: false}
    request_media_types: []
    responses: [200, default]
  - id: upload
    method: POST
    path: /uploads
    parameters: []
    request_media_types: ['Multipart/Form-Data; boundary=withheld_boundary']
    responses: [201]
''', 0);
      expect(result['authority'], 'manual_declaration');
      expect(result['schema_validation'], 'unverified');
      final operations = (result['operations'] as List).cast<Map>();
      expect(operations.first['responses'], ['200', 'default']);
      expect(operations.first['parameters'], [
        {'name': 'id', 'in': 'path', 'required': true},
        {'name': 'limit', 'in': 'query', 'required': false},
      ]);
      expect(operations.first['request_media_types']['types'], isEmpty);
      expect(operations.last['request_media_types'], {
        'types': ['multipart/form-data'],
        'parameterized_entries': 1,
      });
      expect(operations.map((op) => op['diagnostics']), everyElement(isEmpty));
      expect(jsonEncode(result), isNot(contains('withheld_boundary')));
    },
  );

  test(
    'replays protected manual declarations with original provenance',
    () async {
      final inspected = await inspect(r'''
schema_version: 1
kind: manual_api_contract
operations:
  - id: upload
    method: POST
    path: /uploads
    parameters: []
    request_media_types:
      - 'Multipart/Form-Data; boundary=withheld_boundary'
      - 'multipart/form-data; boundary=withheld_other'
    responses: null
  - id: readItems
    method: GET
    path: /items
    parameters: null
    request_media_types: []
    responses: []
''', 4);
      const catalog = '.devkit/contracts';
      const storedPath = '$catalog/manual.json';
      await run(['init', '--protect', '$catalog/sealed.json'], 0);
      final input = File(p.join(root.path, path));
      final original = input.readAsBytesSync();
      final stored = File(p.join(root.path, storedPath));
      const command = ['api', 'import', path, '--name', 'manual'];
      await run(['api', 'import', path, '--name', 'sealed'], 2);
      expect(
        File(p.join(root.path, '$catalog/sealed.json')).existsSync(),
        isFalse,
      );
      final preview = await run([...command, '--dry-run'], 4);
      expect(stored.existsSync(), isFalse);
      final imported = await run(command, 4);
      expect(imported['sha256'], preview['sha256']);
      expect(imported['source'], inspected['source']);
      expect(imported['operations'], inspected['operations']);
      final storedBytes = stored.readAsBytesSync();
      expect(utf8.decode(storedBytes), isNot(contains('withheld_')));
      expect(utf8.decode(storedBytes), isNot(contains('diagnostics')));
      await run(command, 2);
      expect(stored.readAsBytesSync(), storedBytes);
      expect(input.readAsBytesSync(), original);
      input.renameSync(p.join(root.path, 'moved.yaml'));
      expect((await run(['api', 'list'], 0))['contracts'], ['manual']);
      final replay = await run(['api', 'operations', 'manual'], 4);
      final validated = await run(['api', 'validate', 'manual', '--stored'], 4);
      for (final report in [replay, validated]) {
        for (final key in [
          'source',
          'authority',
          'schema_validation',
          'operations',
        ]) {
          expect(report[key], inspected[key], reason: key);
        }
      }
      expect(validated['validation_scope'], 'manual_operation_declarations');
      expect(validated['stored_record'], {
        'path': storedPath,
        'sha256': sha256.convert(storedBytes).toString(),
        'format': 'manual_api',
        'schema_version': 1,
      });
      await run(['api', 'model', 'manual', 'Item', 'item'], 2);
      await run(['api', 'diff', 'manual', 'manual'], 4);
      expect(stored.readAsBytesSync(), storedBytes);
    },
  );

  test('rejects malformed stored media and source provenance', () async {
    await inspect('''
schema_version: 1
kind: manual_api_contract
operations:
  - id: readItems
    method: GET
    path: /items
    parameters: []
    request_media_types: [application/json]
    responses: [200]
''', 0);
    await run(['init'], 0);
    await run(['api', 'import', path, '--name', 'manual'], 0);
    await run(['api', 'operations', 'manual'], 0);
    await run(['api', 'validate', 'manual', '--stored'], 0);
    final stored = File(p.join(root.path, '.devkit/contracts/manual.json'));
    final content = stored.readAsStringSync();
    for (final media in [
      ['application/json'],
      {'types': [], 'parameterized_entries': 1},
      {
        'types': ['application/json'],
        'parameterized_entries': 65,
      },
      {
        'types': ['application/json', 'application/json'],
        'parameterized_entries': 0,
      },
      {
        'types': ['application/json; boundary=withheld_parameter'],
        'parameterized_entries': 1,
      },
    ]) {
      final record = jsonDecode(content) as Map;
      record['document']['operations'][0]['request_media_types'] = media;
      stored.writeAsStringSync(jsonEncode(record));
      expect(await run(['api', 'operations', 'manual'], 2), isEmpty);
      expect(await run(['api', 'validate', 'manual', '--stored'], 2), isEmpty);
    }
    final record = jsonDecode(content) as Map;
    record['source']['sha256'] = 'withheld_invalid_digest';
    stored.writeAsStringSync(jsonEncode(record));
    expect(await run(['api', 'operations', 'manual'], 2), isEmpty);
  });

  test('retains explicit unknowns and reports known path gaps', () async {
    final result = await inspect(r'''
schema_version: 1
kind: manual_api_contract
operations:
  - id: missingDetails
    method: GET
    path: '/items/{id}'
    parameters: null
    request_media_types: null
    responses: null
  - id: incompletePath
    method: PUT
    path: '/items/{id}'
    parameters:
      - {name: unrelated, in: path, required: false}
      - {name: limit, in: query, required: null}
    request_media_types: []
    responses: []
''', 4);
    final operations = (result['operations'] as List).cast<Map>();
    expect(operations.first['diagnostics'], [
      {'code': 'parameters_unknown'},
      {'code': 'request_media_types_unknown'},
      {'code': 'responses_unknown'},
    ]);
    expect(operations.first['responses'], isNull);
    expect(operations.last['responses'], isEmpty);
    expect(operations.last['diagnostics'], [
      {'code': 'missing_path_parameter', 'name': 'id'},
      {'code': 'unused_path_parameter', 'name': 'unrelated'},
      {'code': 'parameter_requiredness_unknown', 'name': 'limit'},
      {'code': 'path_parameter_requires_review', 'name': 'unrelated'},
    ]);
  });

  test('compares exact manual captures by operation ID', () async {
    await run(['init'], 0);
    Map<String, Object?> operation(String id, String method, String path) => {
      'id': id,
      'method': method,
      'path': path,
      'parameters': [],
      'request_media_types': [],
      'responses': [200],
    };
    Future<String> capture(
      String name,
      List<Map<String, Object?>> operations,
      int exitCode,
    ) async {
      final file = File(p.join(root.path, '$name.json'))
        ..writeAsStringSync(
          jsonEncode({
            'kind': 'manual_api_contract',
            'schema_version': 1,
            'operations': operations,
          }),
        );
      final digest = sha256.convert(file.readAsBytesSync()).toString();
      await run(['api', 'import', '$name.json'], exitCode);
      file.renameSync(p.join(root.path, '$name.original'));
      return digest;
    }

    const query = {'name': 'q', 'in': 'query', 'required': false};
    final stable = operation('search', 'GET', '/search');
    final beforeStable = {
      ...stable,
      'parameters': [
        query,
        {'name': 'X-Client', 'in': 'header', 'required': true},
      ],
      'responses': [200, 'default'],
    };
    final afterStable = {
      ...stable,
      'parameters': [
        {'name': 'x-client', 'in': 'header', 'required': true},
        query,
      ],
      'responses': ['default', '200'],
    };
    final beforeSha = await capture('before', [
      beforeStable,
      {...operation('upload', 'POST', '/attachments'), 'responses': null},
      operation('previous', 'GET', '/retained'),
    ], 4);
    final afterSha = await capture('after', [
      operation('renamed', 'GET', '/retained'),
      {
        ...operation('upload', 'PUT', '/uploads'),
        'request_media_types': ['multipart/form-data; boundary=withheld_value'],
        'responses': [],
      },
      afterStable,
    ], 0);
    Map<String, String> projectDigests() => {
      for (final file in root.listSync(recursive: true).whereType<File>())
        file.path: sha256.convert(file.readAsBytesSync()).toString(),
    };
    final originalFiles = projectDigests();
    final diff = await run(['api', 'diff', 'before', 'after'], 4);
    expect(projectDigests(), originalFiles);
    expect(diff['before_source']['sha256'], beforeSha);
    expect(diff['after_source']['sha256'], afterSha);
    for (final side in ['before', 'after']) {
      final path = p.join(root.path, '.devkit', 'contracts', '$side.json');
      expect(diff['${side}_record'], {
        'path': '.devkit/contracts/$side.json',
        'sha256': originalFiles[path],
      });
    }
    expect(diff['comparison_scope'], 'manual_operation_declarations');
    expect(diff['comparison_key'], ['id']);
    expect(diff['schema_compatibility'], 'unverified');
    expect(diff['added'].single['id'], 'renamed');
    expect(diff['removed'].single['id'], 'previous');
    expect(diff['unchanged'], 1);
    final change = diff['changed'].single;
    expect(change['id'], 'upload');
    expect(change['changed_fields'], [
      'method',
      'path',
      'request_media_types',
      'responses',
    ]);
    expect(change['before']['responses'], isNull);
    expect(change['after']['responses'], isEmpty);
    expect(change['after']['request_media_types'], {
      'types': ['multipart/form-data'],
      'parameterized_entries': 1,
    });
    expect(diff['unresolved_operations'], [
      {
        'id': 'upload',
        'before': [
          {'code': 'responses_unknown'},
        ],
        'after': [],
      },
    ]);
    final equivalent = await run(['api', 'diff', 'after', 'after'], 0);
    expect(equivalent['unchanged'], 3);
    expect(equivalent['before_record'], equivalent['after_record']);
    expect(equivalent['schema_compatibility'], 'unverified');
    final example = File(p.join(root.path, 'sample.json'))
      ..writeAsStringSync('{"count":1}');
    await run(['api', 'import', p.basename(example.path), '--example'], 0);
    await run(['api', 'diff', 'before', 'sample'], 2);
    await run(['api', 'diff', 'sample', 'after'], 2);
  });

  test(
    'rejects malformed and ambiguous declarations without echoing their text',
    () async {
      final operation = {
        'id': 'readItem',
        'method': 'GET',
        'path': '/items',
        'parameters': [],
        'request_media_types': [],
        'responses': [200],
      };
      for (final inputs in [
        [
          operation,
          {...operation, 'id': 'duplicate_route'},
        ],
        [
          {...operation, 'path': '/{withheld_bad_route'},
        ],
        [
          {
            ...operation,
            'responses': [200, '200'],
          },
        ],
        [
          {...operation, 'withheld_extra_field': true},
        ],
      ]) {
        final result = await inspect(
          jsonEncode({
            'schema_version': 1,
            'kind': 'manual_api_contract',
            'operations': inputs,
          }),
          2,
        );
        expect(result, isEmpty);
      }
    },
  );
}
