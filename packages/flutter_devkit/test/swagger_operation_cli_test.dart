import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;
  const source = 'swagger source.yaml';

  setUp(() => root = Directory.systemTemp.createTempSync('devkit-swagger-'));
  tearDown(() => root.deleteSync(recursive: true));

  File write(String contents) =>
      File(p.join(root.path, source))..writeAsStringSync(contents);

  Future<Map<String, dynamic>> run(List<String> args, int expected) async {
    final output = StringBuffer();
    final errors = StringBuffer();
    final status = await DevKitCli(
      stdout: output,
      stderr: errors,
    ).run(['--project', root.path, '--json', '--offline', ...args]);
    expect(errors.toString(), isEmpty);
    expect(status, expected, reason: output.toString());
    return jsonDecode(output.toString()) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> inspect(String file, int expected) =>
      run(['api', 'inspect', file], expected);

  test(
    'normalizes ordered Swagger operations from exact selected YAML bytes',
    () async {
      final file = write(r'''
swagger: '2.0'
info: {title: Synthetic inventory, version: '1'}
host: hidden_host.invalid
parameters:
  shared/limit: {in: query, name: limit, type: integer, required: true}
paths:
  /items/{id}:
    parameters:
      - {name: id, in: path, required: true, type: integer}
      - {$ref: '#/parameters/shared~1limit'}
    post:
      operationId: updateItem
      parameters:
        - {name: limit, in: query, type: integer}
        - {name: payload, in: body, schema: {type: object}}
      responses:
        201: {description: internal_response_text}
        default: {description: fallback_details}
    get:
      operationId: readItem
      responses: {'200': {description: Found}}
''');
      final bytes = file.readAsBytesSync();
      final report = await inspect(source, 0);
      final data = report['data'] as Map;
      expect(data['status'], 'observed');
      expect(data['api_version'], {'status': 'declared', 'value': '1'});
      expect(data['source'], {
        'format': 'swagger',
        'version': '2.0',
        'path': source,
        'sha256': sha256.convert(bytes).toString(),
      });
      final operations = (data['operations'] as List).cast<Map>();
      expect(operations.map((op) => op['method']), ['GET', 'POST']);
      expect(operations.first, {
        'id': 'readItem',
        'method': 'GET',
        'path': '/items/{id}',
        'responses': ['200'],
        'response_diagnostics': [],
        'parameters': [
          {'name': 'id', 'in': 'path', 'required': true},
          {'name': 'limit', 'in': 'query', 'required': true},
        ],
        'parameter_diagnostics': [],
        'requestBody': false,
        'security_evidence': {
          'source': 'undeclared',
          'status': 'undeclared',
          'enforcement': 'unverified',
        },
        'media_type_evidence': {
          for (final field in ['consumes', 'produces'])
            field: {
              'source': 'undeclared',
              'status': 'none',
              'types': [],
              'parameterized_entries': 0,
              'diagnostics': [],
            },
        },
      });
      expect(operations.last['parameters'], [
        {'name': 'payload', 'in': 'body', 'required': false},
        {'name': 'id', 'in': 'path', 'required': true},
        {'name': 'limit', 'in': 'query', 'required': false},
      ]);
      expect(operations.last['responses'], ['201', 'default']);
      expect(operations.last['requestBody'], isTrue);
      expect(jsonEncode(report), isNot(contains('hidden_host')));
      expect(jsonEncode(report), isNot(contains('internal_response_text')));
      expect(file.readAsBytesSync(), bytes);
      expect(root.listSync().map((entry) => entry.path), [file.path]);
    },
  );

  test(
    'keeps unresolved refs and conflicting body declarations partial',
    () async {
      write(r'''
swagger: '2.0'
parameters:
  a: {$ref: '#/parameters/b'}
  b: {$ref: '#/parameters/a'}
paths:
  /items:
    get:
      parameters:
        - {$ref: '#/parameters/a'}
        - {$ref: 'https://example.invalid/unpublished_reference'}
      responses:
        '200': {$ref: '#/responses/Unreviewed'}
    post:
      parameters:
        - {name: document, in: body}
        - {name: attachment, in: formData}
      responses: {'201': {description: Created}}
''');
      final report = await inspect(source, 4);
      final operations = (report['data']['operations'] as List).cast<Map>();
      expect(operations.first['parameter_diagnostics'], [
        {'code': 'unresolved_reference', 'scope': 'operation', 'index': 0},
        {'code': 'unresolved_reference', 'scope': 'operation', 'index': 1},
      ]);
      expect(operations.first['response_diagnostics'], [
        {'code': 'unresolved_response_reference', 'status': '200'},
      ]);
      expect(operations.last['parameter_diagnostics'], [
        {'code': 'conflicting_request_body_parameters', 'scope': 'effective'},
      ]);
      for (final operation in operations) {
        expect(operation['requestBody'], isNull);
      }
      expect(jsonEncode(report), isNot(contains('unpublished_reference')));
      expect(jsonEncode(report), isNot(contains('Unreviewed')));
    },
  );

  test('rejects malformed, unsupported and oversized operation inventories', () async {
    const validVersion = "swagger: '2.0'\n";
    final inputs = [
      'openapi: 3.1.0\npaths: {}\n',
      '${validVersion}paths: {private_route: {get: {responses: {200: {description: OK}}}}}\n',
      '${validVersion}paths: {/items: {trace: {}}}\n',
      "${validVersion}paths: {/items: {\$ref: 'hidden.yaml'}}\n",
      '${validVersion}paths: {/items: {get: {responses: {200: false}}}}\n',
      '''
${validVersion}paths:
  /items:
    get:
      responses:
        200: {description: first}
        '200': {description: second}
''',
      jsonEncode({
        'swagger': '2.0',
        'paths': {for (var i = 0; i <= 256; i++) '/entry$i': {}},
      }),
    ];
    for (final input in inputs) {
      final file = write(input);
      final before = file.readAsBytesSync();
      final rejected = await inspect(source, 2);
      expect(jsonEncode(rejected), isNot(contains('private_route')));
      expect(jsonEncode(rejected), isNot(contains('hidden.yaml')));
      expect(file.readAsBytesSync(), before);
    }
    await inspect('../outside.yaml', 2);
    expect(root.listSync(), hasLength(1));
  });

  test(
    'imports and replays minimized Swagger evidence after the source changes',
    () async {
      await run(['init'], 0);
      final file = write(r'''
swagger: '2.0'
info: {title: Private_title_marker, version: '1'}
paths:
  /items:
    get:
      operationId: listItems
      parameters:
        - name: limit
          in: query
          description: Private_parameter_marker
      responses:
        200: {description: Private_response_marker}
''');
      final bytes = file.readAsBytesSync();
      final inspected = (await inspect(source, 0))['data'];
      const command = ['api', 'import', source, '--name', 'inventory'];
      final stored = File(
        p.join(root.path, '.devkit', 'contracts', 'inventory.json'),
      );
      final preview = (await run([...command, '--dry-run'], 0))['data'];
      expect(stored.existsSync(), isFalse);
      final imported = (await run(command, 0))['data'];
      expect(imported['sha256'], preview['sha256']);
      expect(imported['operations'], inspected['operations']);
      expect(imported['source'], inspected['source']);
      expect(file.readAsBytesSync(), bytes);
      expect(stored.readAsStringSync(), isNot(contains('Private_')));
      expect((await run(['api', 'list'], 0))['data']['contracts'], [
        'inventory',
      ]);
      await run(command, 2);
      final comparison = await run([
        'api',
        'diff',
        'inventory',
        'inventory',
      ], 4);
      expect(comparison['data']['unchanged'], 1);
      expect(comparison['data']['schema_compatibility'], 'unverified');
      await run(['api', 'model', 'inventory', 'Item', 'item'], 2);

      file.writeAsStringSync('# modified after import\n');
      final replayed = (await run([
        'api',
        'operations',
        'inventory',
      ], 0))['data'];
      expect(replayed, {
        'contract': 'inventory',
        'source': inspected['source'],
        'api_version': inspected['api_version'],
        'operations': inspected['operations'],
      });
    },
  );

  test(
    'compares stored Swagger operation evidence with schema review pending',
    () async {
      await run(['init'], 0);
      Map<String, Object?> get(
        String id, {
        List<String> statuses = const ['200'],
        List<Map<String, Object?>> parameters = const [],
      }) => {
        'get': {
          'operationId': id,
          'parameters': parameters,
          'responses': {
            for (final status in statuses) status: {'description': 'Observed'},
          },
        },
      };
      Map<String, Object?> query(bool required) => {
        'name': 'limit',
        'in': 'query',
        'required': required,
      };
      final baseline = write(
        jsonEncode({
          'swagger': '2.0',
          'paths': {
            '/same': get('same'),
            '/retired': get('retired'),
            '/items': get(
              'items',
              statuses: ['200', '404'],
              parameters: [query(false)],
            ),
            '/search': get('search'),
          },
        }),
      );
      final baselineDigest = sha256
          .convert(baseline.readAsBytesSync())
          .toString();
      await run(['api', 'import', source, '--name', 'baseline'], 0);
      final candidate = write(
        jsonEncode({
          'swagger': '2.0',
          'paths': {
            '/same': get('same'),
            '/introduced': get('introduced'),
            '/items': get(
              'items',
              statuses: ['200', '202'],
              parameters: [query(true)],
            ),
            '/search': get(
              'search',
              parameters: [
                {r'$ref': 'https://example.invalid/unpublished_parameter'},
                query(true),
              ],
            ),
          },
        }),
      );
      final candidateDigest = sha256
          .convert(candidate.readAsBytesSync())
          .toString();
      await run(['api', 'import', source, '--name', 'candidate'], 4);
      final result = await run(['api', 'diff', 'baseline', 'candidate'], 4);
      final data = result['data'] as Map;
      expect(data['comparison_scope'], 'swagger_operation_inventory');
      expect(data['schema_compatibility'], 'unverified');
      expect(data['before_source']['sha256'], baselineDigest);
      expect(data['after_source']['sha256'], candidateDigest);
      for (final (side, id) in [
        ('before', 'baseline'),
        ('after', 'candidate'),
      ]) {
        final stored = File(
          p.join(root.path, '.devkit', 'contracts', '$id.json'),
        );
        expect(data['${side}_record'], {
          'path': '.devkit/contracts/$id.json',
          'sha256': sha256.convert(stored.readAsBytesSync()).toString(),
        });
      }
      expect(data['unchanged'], 1);
      expect(data['potential_breaking'], isTrue);
      expect((data['added'] as List).single['path'], '/introduced');
      expect((data['removed'] as List).single['path'], '/retired');
      final changes = (data['changed'] as List).cast<Map>();
      expect(changes.map((row) => row['path']), ['/items', '/search']);
      expect(changes.first['changed_fields'], ['parameters', 'responses']);
      expect(changes.first['removed_statuses'], ['404']);
      expect(changes.first['added_statuses'], ['202']);
      expect(changes.first['parameter_evidence'], 'observed');
      expect(changes.first['potential_breaking'], isTrue);
      expect(changes.last['parameter_evidence'], 'partial');
      expect(changes.last['potential_breaking'], isFalse);
      expect(data['unresolved_operations'], [
        {
          'method': 'GET',
          'path': '/search',
          'before': {},
          'after': {
            'parameter_diagnostics': [
              {
                'code': 'unresolved_reference',
                'scope': 'operation',
                'index': 0,
              },
            ],
          },
        },
      ]);
      expect(jsonEncode(result), isNot(contains('unpublished_parameter')));

      write('openapi: 3.1.0\npaths: {}\n');
      await run(['api', 'import', source, '--name', 'openapi'], 0);
      await run(['api', 'diff', 'baseline', 'openapi'], 2);
    },
  );

  test(
    'resolves bounded local reusable responses through stored replay',
    () async {
      await run(['init'], 0);
      final refs = {
        'read': {r'$ref': '#/responses/Good~1Result'},
        'Good/Result': {'description': 'private_response_details'},
        'circle': {r'$ref': '#/responses/circle'},
        'malformed': {'description': 123},
        'external': {r'$ref': 'https://example.invalid/withheld_response'},
        for (var i = 0; i < 32; i++)
          'depth$i': {r'$ref': '#/responses/depth${i + 1}'},
        'depth32': {'description': 'Chain target'},
      };
      final file = write(
        jsonEncode({
          'swagger': '2.0',
          'responses': refs,
          'paths': {
            '/items': {
              'get': {
                'responses': {
                  '200': {r'$ref': '#/responses/read'},
                  '201': {r'$ref': '#/responses/depth1'},
                  '400': {r'$ref': '#/responses/depth0'},
                  '401': {r'$ref': '#/responses/circle'},
                  '402': {r'$ref': '#/responses/malformed'},
                  '403': {r'$ref': '#/responses/external'},
                  '404': {r'$ref': '#/responses/absent'},
                },
              },
            },
          },
        }),
      );
      final report = (await inspect(source, 4))['data'];
      final operation = (report['operations'] as List).single;
      expect(operation['resolved_response_references'], ['200', '201']);
      expect(operation['response_diagnostics'], [
        for (final status in ['400', '401', '402', '403', '404'])
          {'code': 'unresolved_response_reference', 'status': status},
      ]);
      await run(['api', 'import', source, '--name', 'response_fixture'], 4);
      final stored = File(
        p.join(root.path, '.devkit', 'contracts', 'response_fixture.json'),
      );
      expect(
        stored.readAsStringSync(),
        isNot(contains('private_response_details')),
      );
      expect(stored.readAsStringSync(), isNot(contains('withheld_response')));
      file.deleteSync();
      final replayed = (await run([
        'api',
        'operations',
        'response_fixture',
      ], 4))['data'];
      expect(replayed['operations'], report['operations']);
      expect(replayed['source'], report['source']);
    },
  );

  test(
    'retains unresolved evidence and refuses protected catalog destinations',
    () async {
      await run(['init', '--protect', '.devkit/contracts/sealed.json'], 0);
      write(r'''
swagger: '2.0'
paths:
  /items:
    get:
      parameters:
        - {$ref: 'https://example.invalid/hidden_parameter'}
      responses:
        200: {$ref: '#/responses/hidden_response'}
''');
      await run(['api', 'import', source, '--name', 'sealed'], 2);
      expect(
        File(p.join(root.path, '.devkit', 'contracts', 'sealed.json'))
            .existsSync(),
        isFalse,
      );
      final imported = (await run([
        'api',
        'import',
        source,
        '--name',
        'items',
      ], 4))['data'];
      final stored = File(
        p.join(root.path, '.devkit', 'contracts', 'items.json'),
      );
      expect(stored.readAsStringSync(), isNot(contains('hidden_')));
      final replayed = (await run(['api', 'operations', 'items'], 4))['data'];
      expect(replayed['operations'], imported['operations']);
      expect(replayed['source'], imported['source']);
    },
  );

  test('replays Swagger media inheritance, overrides and explicit empty declarations', () async {
    await run(['init'], 0);
    final file = write(r'''
swagger: '2.0'
consumes: [application/json]
produces: [application/json]
paths:
  /items:
    get:
      produces: []
      responses: {200: {description: OK}}
    post:
      consumes: ['Multipart/Form-Data; boundary=withheld_marker']
      responses: {201: {description: Created}}
  /other:
    get:
      produces: invalid
      responses: {200: {description: OK}}
''');
    final report = (await inspect(source, 4))['data'] as Map;
    final rows = (report['operations'] as List).cast<Map>();
    final first = rows[0]['media_type_evidence'] as Map;
    expect(first['consumes']['source'], 'document');
    expect(first['consumes']['types'], ['application/json']);
    expect(first['produces']['source'], 'operation');
    expect(first['produces']['status'], 'none');
    final second = rows[1]['media_type_evidence'] as Map;
    expect(second['consumes']['source'], 'operation');
    expect(second['consumes']['types'], ['multipart/form-data']);
    expect(second['consumes']['parameterized_entries'], 1);
    expect(second['produces']['source'], 'document');
    final third = rows[2]['media_type_evidence'] as Map;
    expect(third['produces']['types'], isEmpty);
    expect(third['produces']['diagnostics'], ['invalid_media_declaration']);
    await run(['api', 'import', source, '--name', 'media'], 4);
    final stored = File(
      p.join(root.path, '.devkit', 'contracts', 'media.json'),
    );
    expect(stored.readAsStringSync(), isNot(contains('withheld_marker')));
    file.deleteSync();
    final replay =
        (await run(['api', 'operations', 'media'], 4))['data'] as Map;
    expect(replay['operations'], report['operations']);
    final validated =
        (await run(['api', 'validate', 'media', '--stored'], 4))['data'] as Map;
    expect(validated['operations'], report['operations']);
  });

  test('preserves legacy inventory shape and leaves mixed-version media comparison unavailable', () async {
    await run(['init'], 0);
    write(r'''
swagger: '2.0'
produces: [application/json]
paths:
  /items:
    get:
      responses: {200: {description: OK}}
''');
    await run(['api', 'import', source, '--name', 'new_record'], 0);
    final directory = p.join(root.path, '.devkit', 'contracts');
    final current = jsonDecode(
      File(p.join(directory, 'new_record.json')).readAsStringSync(),
    ) as Map;
    expect(current['schema_version'], 4);
    current['schema_version'] = 1;
    current.remove('api_version');
    (current['document'] as Map).remove('produces');
    File(p.join(directory, 'legacy.json'))
        .writeAsStringSync(jsonEncode(current));
    final old = (await run(['api', 'operations', 'legacy'], 0))['data'] as Map;
    expect(old, isNot(contains('api_version')));
    expect(
      (old['operations'] as List).single,
      isNot(contains('media_type_evidence')),
    );
    final compared =
        (await run(['api', 'diff', 'legacy', 'new_record'], 4))['data'] as Map;
    expect(compared['media_type_comparison'], 'unavailable');
    expect(compared['api_version_comparison'], {
      'before': {'status': 'unavailable'},
      'after': {'status': 'not_declared'},
      'changed': null,
    });
    expect(compared['changed'], isEmpty);
    expect(compared['unchanged'], 1);
  });

  test(
    'compares captured Swagger API version labels after removing the source',
    () async {
      await run(['init'], 0);
      for (final (name, version) in [
        ('before', 'Winter 2026'),
        ('after', 'Winter 2026+2'),
      ]) {
        final file = write(
          jsonEncode({
            'swagger': '2.0',
            'info': {'version': version, 'title': 'Fixture'},
            'paths': {},
          }),
        );
        await run(['api', 'import', source, '--name', name], 0);
        file.deleteSync();
        final data = (await run([
          'api',
          'validate',
          name,
          '--stored',
        ], 0))['data'];
        expect(data['api_version'], {'status': 'declared', 'value': version});
        expect(data['source']['version'], '2.0');
      }
      final diff = (await run(['api', 'diff', 'before', 'after'], 4))['data'];
      expect(diff['api_version_comparison']['changed'], true);
      expect(diff['potential_breaking'], false);
      final record = File(
        p.join(root.path, '.devkit', 'contracts', 'after.json'),
      );
      final data = jsonDecode(record.readAsStringSync()) as Map;
      data['api_version']['value'] = 'withheld_bad\nlabel';
      record.writeAsStringSync(jsonEncode(data));
      final rejected = await run(['api', 'operations', 'after'], 2);
      expect(jsonEncode(rejected), isNot(contains('withheld_bad')));
    },
  );

  test(
    'replays bounded Swagger security overrides with minimized definitions',
    () async {
      await run(['init'], 0);
      final file = write(r'''
swagger: '2.0'
security:
  - Basic: []
  - CatalogOAuth: [withheld_oauth_scope]
securityDefinitions:
  Basic: {type: basic}
  CatalogOAuth:
    type: oauth2
    flow: application
    tokenUrl: https://example.invalid/withheld_token_url
    scopes: {withheld_oauth_scope: withheld_description}
  Key:
    type: apiKey
    in: header
    name: withheld_header_name
paths:
  /items:
    get:
      responses: {200: {description: OK}}
    post:
      security: []
      responses: {201: {description: Created}}
  /pending:
    get:
      security:
        - Key: []
        - Missing: []
      responses: {200: {description: OK}}
''');
      final draft = (await inspect(source, 4))['data'] as Map;
      final rows = (draft['operations'] as List).cast<Map>();
      final inherited = rows[0]['security_evidence'] as Map;
      expect(inherited['source'], 'document');
      expect(inherited['enforcement'], 'unverified');
      expect(inherited['alternatives'][0]['requirements'][0]['type'], 'basic');
      expect(
        inherited['alternatives'][1]['requirements'][0]['requirement_count'],
        1,
      );
      expect(
        rows[1]['security_evidence']['declares_anonymous_alternative'],
        isTrue,
      );
      final pending = rows[2]['security_evidence'] as Map;
      expect(pending['source'], 'operation');
      expect(
        pending['alternatives'][0]['requirements'][0]['location'],
        'header',
      );
      expect(
        pending['alternatives'][1]['requirements'][0]['status'],
        'unresolved_scheme',
      );
      expect(jsonEncode(draft), isNot(contains('withheld_')));
      await run(['api', 'import', source, '--name', 'secured'], 4);
      final directory = p.join(root.path, '.devkit', 'contracts');
      final fileRecord = File(p.join(directory, 'secured.json'));
      expect(fileRecord.readAsStringSync(), isNot(contains('withheld_')));
      file.deleteSync();
      final replay =
          (await run(['api', 'operations', 'secured'], 4))['data'] as Map;
      expect(replay['operations'], draft['operations']);

      final previous = jsonDecode(fileRecord.readAsStringSync()) as Map;
      previous['schema_version'] = 2;
      File(p.join(directory, 'version_two.json'))
          .writeAsStringSync(jsonEncode(previous));
      final legacy =
          (await run(['api', 'operations', 'version_two'], 0))['data'] as Map;
      expect(
        legacy['operations'],
        everyElement(isNot(contains('security_evidence'))),
      );
      final comparison =
          (await run(['api', 'diff', 'version_two', 'secured'], 4))['data']
              as Map;
      expect(comparison['security_comparison'], 'unavailable');
      expect(comparison, isNot(contains('media_type_comparison')));
      expect(comparison['changed'], isEmpty);
    },
  );
}
