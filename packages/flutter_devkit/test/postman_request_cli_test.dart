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

  Future<Map> inspect(Map data, int expected) async {
    final bytes = utf8.encode(jsonEncode(data));
    final file = File(p.join(root.path, path))..writeAsBytesSync(bytes);
    final output = StringBuffer();
    final errors = StringBuffer();
    final result = await DevKitCli(stdout: output, stderr: errors).run([
      '--project',
      root.path,
      '--json',
      '--offline',
      'api',
      'inspect',
      path,
    ]);
    expect(errors.toString(), isEmpty);
    expect(result, expected, reason: output.toString());
    expect(file.readAsBytesSync(), bytes);
    expect(root.listSync().map((entry) => entry.path), [file.path]);
    final report = jsonDecode(output.toString()) as Map;
    if (expected != 2) {
      expect(report['data']['source'], {
        'format': 'postman',
        'version': '2.1.0',
        'path': path,
        'sha256': sha256.convert(bytes).toString(),
      });
    }
    return report['data'] as Map;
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
}
