import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_devkit/src/mcp.dart';
import 'package:test/test.dart';

const _tool = <String, Object?>{
  'name': 'inspect_symbol',
  'description': 'Inspect a public symbol.',
  'inputSchema': {
    'type': 'object',
    'properties': {
      'name': {'type': 'string'},
    },
    'required': ['name'],
    'additionalProperties': false,
  },
};

const _initializeParams = {
  'protocolVersion': '2025-11-25',
  'capabilities': <String, Object?>{},
  'clientInfo': {'name': 'اختبار', 'version': '1.0'},
};

Map<String, Object?> _request(Object? id, String method, [Object? params]) => {
  'jsonrpc': '2.0',
  'id': id,
  'method': method,
  if (params != null) 'params': params,
};

const _initialized = {'jsonrpc': '2.0', 'method': 'notifications/initialized'};

Map<String, Object?> _call(Object id, String name, Object arguments) =>
    _request(id, 'tools/call', {'name': name, 'arguments': arguments});

Future<List<Map<String, dynamic>>> _serve(
  McpServer server,
  List<Object> input,
) async {
  final bytes = [
    for (final message in input)
      if (message is List<int>)
        message
      else
        utf8.encode('${jsonEncode(message)}\n'),
  ];
  final output = StringBuffer();
  await server.serve(Stream.fromIterable(bytes), output);
  return [
    for (final line in const LineSplitter().convert(output.toString()))
      jsonDecode(line) as Map<String, dynamic>,
  ];
}

List<Object> _session(List<Object> requests) => [
  _request(1, 'initialize', _initializeParams),
  _initialized,
  ...requests,
];

void main() {
  var calls = <Map<String, dynamic>>[];
  late McpServer server;

  setUp(() {
    calls = [];
    server = McpServer(
      tools: [_tool],
      call: (name, arguments) async {
        calls.add(arguments);
        return {'tool': name, 'symbol': arguments['name']};
      },
    );
  });

  test(
    'negotiates, lists, and calls a tool across split UTF-8 chunks',
    () async {
      final initial = utf8.encode(
        '${jsonEncode(_request(1, 'initialize', _initializeParams))}\r\n',
      );
      final split = initial.indexOf(0xd8) + 1;
      expect(split, greaterThan(1));
      final responses = await _serve(server, [
        initial.sublist(0, split),
        initial.sublist(split),
        _initialized,
        _request(2, 'tools/list'),
        _call('inspect', 'inspect_symbol', {'name': 'LocalStore'}),
      ]);
      expect(responses.map((item) => item['id']), [1, 2, 'inspect']);
      final negotiation = responses[0]['result'] as Map;
      expect(negotiation['protocolVersion'], McpServer.protocolVersion);
      expect(negotiation['capabilities'], {
        'tools': {'listChanged': false},
      });
      expect(responses[1]['result'], {
        'tools': [_tool],
      });
      final result = responses[2]['result'] as Map;
      expect(result['isError'], isFalse);
      expect(result['structuredContent'], {
        'tool': 'inspect_symbol',
        'symbol': 'LocalStore',
      });
      final text =
          ((result['content'] as List).single as Map)['text'] as String;
      expect(jsonDecode(text), result['structuredContent']);
      expect(calls, [
        {'name': 'LocalStore'},
      ]);
    },
  );

  test('gates discovery until initialization acknowledgement', () async {
    final responses = await _serve(server, [
      _initialized,
      _request(1, 'ping'),
      _request(2, 'tools/list'),
      _request(3, 'initialize', {..._initializeParams, 'capabilities': []}),
      _request(4, 'initialize', {
        ..._initializeParams,
        'protocolVersion': 'old',
      }),
      _request(5, 'tools/list'),
      _initialized,
      _request(6, 'tools/list', {'cursor': 'invalid'}),
      _request(7, 'initialize', _initializeParams),
      _request(8, 'tools/list'),
    ]);
    expect(responses[0]['result'], isEmpty);
    expect(responses[1]['error']['code'], -32002);
    expect(responses[2]['error']['code'], -32602);
    expect(
      responses[3]['result']['protocolVersion'],
      McpServer.protocolVersion,
    );
    expect(responses[4]['error']['code'], -32002);
    expect(responses[5]['error']['code'], -32602);
    expect(responses[6]['error']['code'], -32600);
    expect(responses[7]['result']['tools'], [_tool]);
  });

  test('rejects malformed and unadvertised calls before dispatch', () async {
    final responses = await _serve(
      server,
      _session([
        _call(2, 'other', {'name': 'Good'}),
        _call(3, 'inspect_symbol', ['bad']),
        _call(4, 'inspect_symbol', {}),
        _call(5, 'inspect_symbol', {'name': 7}),
        _call(6, 'inspect_symbol', {'name': 'Good', 'path': '../secret'}),
        _request(7, 'bad/method'),
        _request(null, 'ping'),
        {'jsonrpc': '2.0', 'method': 'notifications/custom'},
      ]),
    );
    expect(responses[1]['error']['code'], -32602);
    expect(responses[2]['error']['code'], -32602);
    expect(responses[3]['result']['isError'], isTrue);
    expect(responses[4]['result']['isError'], isTrue);
    expect(responses[5]['result']['isError'], isTrue);
    expect(responses[6]['error']['code'], -32601);
    expect(responses[7]['error']['code'], -32600);
    expect(responses[7].containsKey('id'), isFalse);
    expect(responses, hasLength(8));
    expect(calls, isEmpty);
  });

  test('sanitizes execution failures and leaves the session usable', () async {
    final failing = McpServer(
      tools: [_tool],
      call: (_, _) async => throw StateError('PRIVATE_KEY=secret'),
    );
    final responses = await _serve(
      failing,
      _session([
        _call(2, 'inspect_symbol', {'name': 'LocalStore'}),
        _request(3, 'ping'),
      ]),
    );
    expect(responses[1]['result']['isError'], isTrue);
    expect(jsonEncode(responses), isNot(contains('PRIVATE_KEY')));
    expect(responses[2]['result'], isEmpty);
  });

  test(
    'enforces frame limit, recovers, and reports incomplete frame',
    () async {
      final oversized = Uint8List(McpServer.maximumMessageBytes + 2);
      oversized.fillRange(0, oversized.length, 0x61);
      oversized.last = 0x0a;
      final responses = await _serve(server, [
        oversized,
        [0xff, 0x0a],
        _request(1, 'ping'),
        utf8.encode('{"jsonrpc":'),
      ]);
      expect(responses.map((item) => item['error']?['code']), [
        -32700,
        -32700,
        null,
        -32700,
      ]);
      expect(responses[2]['id'], 1);
    },
  );

  test('returns a protocol error for an oversized result', () async {
    final expansive = McpServer(
      tools: [_tool],
      call: (_, _) async => {'large': 'x' * McpServer.maximumMessageBytes},
    );
    final responses = await _serve(
      expansive,
      _session([
        _call(2, 'inspect_symbol', {'name': 'LocalStore'}),
        _request(3, 'ping'),
      ]),
    );
    expect(responses[1]['id'], 2);
    expect(responses[1]['error']['code'], -32000);
    expect(responses[2]['result'], isEmpty);
  });

  test('rejects duplicate tools and unverifiable schema keywords', () {
    Future<Map<String, Object?>> call(String _, Map<String, dynamic> _) async =>
        {};
    expect(
      () => McpServer(tools: [_tool, _tool], call: call),
      throwsArgumentError,
    );
    expect(
      () => McpServer(
        tools: [
          {
            'name': 'bad',
            'inputSchema': {'type': 'object', r'$ref': 'other.json'},
          },
        ],
        call: call,
      ),
      throwsArgumentError,
    );
  });
}
