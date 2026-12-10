import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const _schema =
    'https://schema.getpostman.com/json/collection/v2.1.0/collection.json';

void main() {
  late Directory root;
  const path = 'selected collection.json';

  setUp(() => root = Directory.systemTemp.createTempSync('devkit-postman-'));
  tearDown(() => root.deleteSync(recursive: true));

  Map<String, Object?> collection(Object? items, {String schema = _schema}) => {
    'info': {'name': 'Fixture', 'schema': schema},
    'item': items,
  };

  Future<Map> run(List<String> args, int expected) async {
    final output = StringBuffer();
    final errors = StringBuffer();
    final result = await DevKitCli(
      stdout: output,
      stderr: errors,
    ).run(['--project', root.path, '--json', '--offline', ...args]);
    expect(errors.toString(), isEmpty);
    expect(result, expected, reason: output.toString());
    final report = jsonDecode(output.toString()) as Map;
    return report['data'] as Map;
  }

  Future<Map> inspect(Map data, int expected) async {
    final bytes = utf8.encode(jsonEncode(data));
    final file = File(p.join(root.path, path))..writeAsBytesSync(bytes);
    final report = await run(['api', 'inspect', path], expected);
    expect(file.readAsBytesSync(), bytes);
    expect(root.listSync().map((entry) => entry.path), [file.path]);
    if (expected != 2) {
      expect(report['source'], {
        'format': 'postman',
        'version': '2.1.0',
        'path': path,
        'sha256': sha256.convert(bytes).toString(),
      });
    }
    return report;
  }

  test(
    'reads explicit request methods and selected paths without opening URLs',
    () async {
      final result = await inspect(
        collection([
          {
            'name': 'Read inventory',
            'request': {
              'method': 'GET',
              'url':
                  'https://unused_origin.invalid/inventory?token=hidden_query',
              'header': [
                {'key': 'Authorization', 'value': 'secret_header'},
              ],
            },
          },
          {
            'name': 'Folder name is omitted',
            'item': [
              {
                'name': 'Write item',
                'request': {
                  'method': 'POST',
                  'url': {
                    'path': ['inventory', 'entries'],
                    'host': ['another_origin.invalid'],
                  },
                  'body': {'mode': 'raw', 'raw': 'private_request_body'},
                },
                'event': [
                  {
                    'script': {
                      'exec': ['unused_script'],
                    },
                  },
                ],
              },
            ],
          },
        ]),
        0,
      );
      expect(result['status'], 'observed');
      expect(result['requests'], [
        {
          'item_path': [0],
          'name': 'Read inventory',
          'method': 'GET',
          'path': '/inventory',
          'diagnostics': [],
        },
        {
          'item_path': [1, 0],
          'name': 'Write item',
          'method': 'POST',
          'path': '/inventory/entries',
          'diagnostics': [],
        },
      ]);
      for (final omitted in [
        'unused_origin',
        'another_origin',
        'hidden_query',
        'secret_header',
        'private_request_body',
        'unused_script',
        'Folder name',
      ]) {
        expect(jsonEncode(result), isNot(contains(omitted)));
      }
    },
  );

  test(
    'keeps templated, malformed and shorthand request evidence partial',
    () async {
      final result = await inspect(
        collection([
          {
            'request': {
              'method': 'GET',
              'url': '{{hidden_base}}/items/{{hidden_id}}?k=hidden_value',
            },
          },
          {
            'request': {
              'method': 'DELETE',
              'url': {
                'path': ['records', ':id'],
              },
            },
          },
          {'request': 'https://hidden_origin.invalid/items'},
          {
            'request': {'method': 'GET', 'url': 'file:///hidden_path'},
          },
        ]),
        4,
      );
      expect(result['status'], 'partial');
      final rows = result['requests'] as List;
      expect(rows.map((row) => row['path']), [
        '/items/{variable}',
        '/records/:id',
        '/items',
        null,
      ]);
      expect(rows.map((row) => row['diagnostics']), [
        ['unresolved_url_variables'],
        ['unresolved_url_variables'],
        ['method_unavailable'],
        ['path_unavailable'],
      ]);
      expect(rows[2]['method'], isNull);
      expect(jsonEncode(result), isNot(contains('hidden_')));
    },
  );

  test('rejects malformed or unbounded selected collections', () async {
    final request = {'request': '/items'};
    await inspect(
      collection([request], schema: _schema.replaceFirst('2.1.0', '2.0.0')),
      2,
    );
    await inspect(
      collection([
        {'item': [], 'request': '/items'},
      ]),
      2,
    );
    await inspect(collection(List.filled(1025, request)), 2);
    Object items = [request];
    for (var i = 0; i < 24; i++) {
      items = [
        {'item': items},
      ];
    }
    await inspect(collection(items), 2);
  });

  test(
    'imports and replays a projected Postman record without the original',
    () async {
      final document = collection([
        {
          'name': 'Read item',
          'request': {
            'method': 'GET',
            'url': 'https://fixture.invalid/%C3%A9?id=withheld_query',
            'auth': {
              'type': 'bearer',
              'bearer': [
                {'value': 'withheld_auth'},
              ],
            },
          },
        },
        {
          'item': [
            {
              'request': {
                'method': 'POST',
                'url': '{{unresolved_host}}/items/{{item}}',
              },
              'event': [
                {
                  'script': {
                    'exec': ['withheld_script'],
                  },
                },
              ],
            },
          ],
        },
      ]);
      final report = await inspect(document, 4);
      await run(['init'], 0);
      const command = ['api', 'import', path, '--name', 'requests'];
      final input = File(p.join(root.path, path));
      final destination = File(
        p.join(root.path, '.devkit', 'contracts', 'requests.json'),
      );
      final planned = await run([...command, '--dry-run'], 4);
      expect(destination.existsSync(), isFalse);
      final imported = await run(command, 4);
      expect(imported['source'], report['source']);
      expect(imported['requests'], report['requests']);
      expect(imported['sha256'], planned['sha256']);
      await run(command, 2);
      expect((await run(['api', 'list'], 0))['contracts'], ['requests']);
      expect(destination.readAsStringSync(), isNot(contains('withheld_')));
      expect(
        destination.readAsStringSync(),
        isNot(contains('fixture.invalid')),
      );
      expect(input.readAsStringSync(), jsonEncode(document));
      input.deleteSync();
      final replay = await run(['api', 'operations', 'requests'], 4);
      expect(replay['source'], report['source']);
      expect(replay['operations'], report['requests']);
      await run(['api', 'model', 'requests', 'Item', 'item'], 2);
      final comparison = await run(['api', 'diff', 'requests', 'requests'], 4);
      expect(comparison['schema_compatibility'], 'unverified');
      expect(comparison['matched'], hasLength(1));
    },
  );

  test(
    'checks effective protections and validates stored request evidence',
    () async {
      final document = collection([
        {
          'request': {'method': 'GET', 'url': '/items'},
        },
      ]);
      await inspect(document, 0);
      await run(['init', '--protect', '.devkit/contracts/sealed.json'], 0);
      await run(['api', 'import', path, '--name', 'sealed'], 2);
      expect(
        File(p.join(root.path, '.devkit', 'contracts', 'sealed.json'))
            .existsSync(),
        isFalse,
      );
      await run(['api', 'import', path, '--name', 'stored'], 0);
      final destination = File(
        p.join(root.path, '.devkit', 'contracts', 'stored.json'),
      );
      final data = jsonDecode(destination.readAsStringSync()) as Map;
      data['requests'][0]['path'] = '/private?token=withheld';
      destination.writeAsStringSync(jsonEncode(data));
      expect(await run(['api', 'operations', 'stored'], 2), isEmpty);
    },
  );

  test('compares observed request patterns and preserves ambiguous and partial rows', () async {
    await run(['init'], 0);
    final file = File(p.join(root.path, path));
    Map<String, Object?> get(String url, {String? name}) => {
      if (name != null) 'name': name,
      'request': {'method': 'GET', 'url': url},
    };
    file.writeAsStringSync(
      jsonEncode(
        collection([
          get('https://private_before.invalid/same', name: 'Before'),
          get('/retired'),
          get('/duplicate'),
          get('/duplicate'),
          {'request': '/unconfirmed'},
        ]),
      ),
    );
    final beforeSha = sha256.convert(file.readAsBytesSync()).toString();
    await run(['api', 'import', path, '--name', 'baseline'], 4);
    file.writeAsStringSync(
      jsonEncode(
        collection([
          get('/introduced'),
          get('https://private_after.invalid/same', name: 'After'),
          get('/duplicate'),
          get('/draft/:id'),
        ]),
      ),
    );
    final afterSha = sha256.convert(file.readAsBytesSync()).toString();
    await run(['api', 'import', path, '--name', 'candidate'], 4);
    file.deleteSync();

    Map<String, String> digests() => {
      for (final entry in root.listSync(recursive: true).whereType<File>())
        p.relative(entry.path, from: root.path): sha256
            .convert(entry.readAsBytesSync())
            .toString(),
    };
    final before = digests();
    final report = await run(['api', 'diff', 'baseline', 'candidate'], 4);
    expect(report['comparison_scope'], 'postman_request_inventory');
    expect(report['comparison_key'], ['method', 'relative_path']);
    expect(report['schema_compatibility'], 'unverified');
    expect(report['before_source']['sha256'], beforeSha);
    expect(report['after_source']['sha256'], afterSha);
    for (final (side, id) in [('before', 'baseline'), ('after', 'candidate')]) {
      final relative = p.join('.devkit', 'contracts', '$id.json');
      expect(report['${side}_record'], {
        'path': '.devkit/contracts/$id.json',
        'sha256': before[relative],
      });
    }
    expect(report['matched'], [
      {
        'method': 'GET',
        'path': '/same',
        'before_position': [0],
        'after_position': [1],
        'name_changed': true,
      },
    ]);
    expect(report['before_only'].single['path'], '/retired');
    expect(report['after_only'].single['path'], '/introduced');
    expect(report['ambiguous_matches'], [
      {
        'method': 'GET',
        'path': '/duplicate',
        'before_positions': [
          [2],
          [3],
        ],
        'after_positions': [
          [2],
        ],
      },
    ]);
    expect(
      report['incomplete_requests']['before'].single['path'],
      '/unconfirmed',
    );
    expect(report['incomplete_requests']['after'].single['path'], '/draft/:id');
    expect(jsonEncode(report), isNot(contains('private_')));
    expect(digests(), before);
  });
}
