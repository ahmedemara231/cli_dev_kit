import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/cli.dart';
import 'package:test/test.dart';

void main() {
  test(
    'MCP stdio uses the shared project service and emits JSON-RPC only',
    () async {
      final project = Directory.systemTemp.createTempSync('devkit-mcp-cli-');
      addTearDown(() => project.deleteSync(recursive: true));
      final messages = [
        {
          'jsonrpc': '2.0',
          'id': 1,
          'method': 'initialize',
          'params': {
            'protocolVersion': '2025-11-25',
            'capabilities': {},
            'clientInfo': {'name': 'fixture', 'version': '1'},
          },
        },
        {'jsonrpc': '2.0', 'method': 'notifications/initialized'},
        {'jsonrpc': '2.0', 'id': 2, 'method': 'tools/list'},
        {
          'jsonrpc': '2.0',
          'id': 3,
          'method': 'tools/call',
          'params': {'name': 'inspect_project', 'arguments': {}},
        },
      ];
      final input = Stream<List<int>>.fromIterable([
        for (final message in messages) utf8.encode('${jsonEncode(message)}\n'),
      ]);
      final output = StringBuffer();
      final errors = StringBuffer();
      final status = await DevKitCli(
        stdout: output,
        stderr: errors,
        input: input,
      ).run(['--project', project.path, 'mcp', 'serve']);
      expect(status, 0);
      expect(errors.toString(), isEmpty);
      final replies = const LineSplitter()
          .convert(output.toString())
          .map((line) => jsonDecode(line) as Map<String, dynamic>)
          .toList();
      expect(replies.map((reply) => reply['id']), [1, 2, 3]);
      expect((replies[1]['result'] as Map)['tools'], hasLength(3));
      final payload = (replies[2]['result'] as Map)['structuredContent'] as Map;
      expect(payload['initialized'], isFalse);
      expect(project.listSync(), isEmpty);
    },
  );
}
