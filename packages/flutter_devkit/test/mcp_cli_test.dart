import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  Future<List<Map<String, dynamic>>> runMcp(
    Directory project,
    List<Map<String, Object?>> requests,
  ) async {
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
      for (final request in requests) {'jsonrpc': '2.0', ...request},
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
    return const LineSplitter()
        .convert(output.toString())
        .map((line) => jsonDecode(line) as Map<String, dynamic>)
        .toList();
  }

  test(
    'MCP stdio uses the shared project service and emits JSON-RPC only',
    () async {
      final project = Directory.systemTemp.createTempSync('devkit-mcp-cli-');
      addTearDown(() => project.deleteSync(recursive: true));
      final replies = await runMcp(project, [
        {'id': 2, 'method': 'tools/list'},
        {
          'id': 3,
          'method': 'tools/call',
          'params': {'name': 'inspect_project', 'arguments': {}},
        },
      ]);
      expect(replies.map((reply) => reply['id']), [1, 2, 3]);
      expect((replies[1]['result'] as Map)['tools'], hasLength(3));
      final payload = (replies[2]['result'] as Map)['structuredContent'] as Map;
      expect(payload['initialized'], isFalse);
      expect(project.listSync(), isEmpty);
    },
  );

  test('MCP returns only portable recorded v2 feature metadata', () async {
    final project = Directory.systemTemp.createTempSync('devkit-mcp-feature-');
    addTearDown(() => project.deleteSync(recursive: true));
    File(p.join(project.path, 'devkit.yaml')).writeAsStringSync('''
schema_version: 1
profile: local_override
''');
    final source = File(
      p.join(project.path, '.devkit', 'features', 'catalog', 'items.yaml'),
    );
    source.parent.createSync(recursive: true);
    const specification = '''
schema_version: 2
scope: catalog
name: items
type: read
profile: recorded_profile
profile_version: 1.2.3
requirements: [Display a list.]
acceptance: [Show an empty state.]
unknowns: [Choose default sorting.]
design_refs:
  - url: https://www.figma.com/design/a1b2c3/Items?node-id=1-2
    role: empty_state
''';
    source.writeAsStringSync(specification);

    final replies = await runMcp(project, [
      {'id': 2, 'method': 'tools/list'},
      {
        'id': 3,
        'method': 'tools/call',
        'params': {
          'name': 'get_feature_spec',
          'arguments': {'scope': 'catalog', 'name': 'items'},
        },
      },
    ]);
    final tools = (replies[1]['result'] as Map)['tools'] as List;
    expect(
      tools.map((tool) => tool['name']),
      unorderedEquals([
        'inspect_project',
        'get_feature_spec',
        'get_pending_tasks',
      ]),
    );
    final payload = (replies[2]['result'] as Map)['structuredContent'] as Map;
    expect(payload, {
      'feature': {
        'schema_version': 2,
        'scope': 'catalog',
        'name': 'items',
        'type': 'read',
        'profile': 'recorded_profile',
        'profile_version': '1.2.3',
        'status': 'verification_pending',
        'requirements': ['Display a list.'],
        'acceptance': ['Show an empty state.'],
        'unknowns': ['Choose default sorting.'],
        'pending_enhancements': [],
      },
    });
    expect(source.readAsStringSync(), specification);
  });
}
