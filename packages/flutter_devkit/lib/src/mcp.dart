import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'build_info.dart';

typedef McpToolCall = Future<Map<String, Object?>> Function(
  String name,
  Map<String, dynamic> arguments,
);

/// A local MCP stdio server for a fixed catalog of scoped tool handlers.
///
/// Input schemas support object properties with primitive JSON Schema types,
/// required names, and additionalProperties. The caller supplies the handlers
/// and applies project authorization and domain validation inside them.
final class McpServer {
  McpServer({required List<Map<String, Object?>> tools, required this._call})
    : _tools = _toolCatalog(tools);

  static const protocolVersion = '2025-11-25';
  static const maximumMessageBytes = 1024 * 1024;

  final Map<String, _Tool> _tools;
  final McpToolCall _call;

  /// Processes one UTF-8 JSON-RPC message per newline, sequentially.
  Future<void> serve(Stream<List<int>> input, StringSink output) async {
    final session = _Session();
    final buffer = Uint8List(maximumMessageBytes);
    var length = 0;
    var oversized = false;
    await for (final bytes in input) {
      for (final byte in bytes) {
        if (byte == 0x0a) {
          final response = oversized
              ? _error(-32700, 'Message exceeds the stdio byte limit.')
              : await _handle(
                  Uint8List.sublistView(buffer, 0, length),
                  session,
                );
          if (response != null) await _write(response, output);
          length = 0;
          oversized = false;
        } else if (length < buffer.length) {
          buffer[length++] = byte;
        } else {
          oversized = true;
        }
      }
    }
    if (length > 0) {
      await _write(_error(-32700, 'Incomplete stdio message.'), output);
    }
  }

  Future<Map<String, Object?>?> _handle(
    Uint8List line,
    _Session session,
  ) async {
    final Object? message;
    try {
      message = jsonDecode(utf8.decode(line));
    } on FormatException {
      return _error(-32700, 'Invalid UTF-8 or JSON.');
    }
    if (message is! Map<String, dynamic> || message['jsonrpc'] != '2.0') {
      return _error(-32600, 'Invalid JSON-RPC request.');
    }

    final id = message['id'];
    final hasId = message.containsKey('id');
    final method = message['method'];
    final params = message['params'];
    final requestId = id is String || id is int ? id : null;
    if (method is! String || method.isEmpty) {
      // This server does not initiate requests, so no response is outstanding.
      if (!message.containsKey('method') &&
          (message.containsKey('result') || message.containsKey('error'))) {
        return null;
      }
      return _error(-32600, 'Invalid JSON-RPC request.', requestId);
    }
    if (!hasId) {
      if (method == 'notifications/initialized' &&
          (params == null && !message.containsKey('params') ||
              params is Map<String, dynamic>) &&
          session.phase == _Phase.initializing) {
        session.phase = _Phase.ready;
      }
      return null;
    }
    if (requestId == null) {
      return _error(-32600, 'Invalid JSON-RPC request ID.');
    }
    if (message.containsKey('result') || message.containsKey('error')) {
      return _error(-32600, 'Invalid JSON-RPC request.', requestId);
    }
    if (message.containsKey('params') && params is! Map<String, dynamic>) {
      return _error(-32602, 'Expected a params object.', requestId);
    }
    final arguments = params as Map<String, dynamic>? ?? {};
    if (method == 'ping') return _result(requestId, {});
    if (method == 'initialize') {
      return _initialize(session, requestId, arguments);
    }
    if (session.phase != _Phase.ready) {
      return _error(-32002, 'MCP initialization is required.', requestId);
    }

    switch (method) {
      case 'tools/list':
        if (arguments.containsKey('cursor')) {
          return _error(-32602, 'Invalid tools cursor.', requestId);
        }
        return _result(requestId, {
          'tools': [for (final tool in _tools.values) tool.definition],
        });
      case 'tools/call':
        return _callTool(requestId, arguments, session);
      default:
        return _error(-32601, 'Method not found.', requestId);
    }
  }

  Map<String, Object?> _initialize(
    _Session session,
    Object id,
    Map<String, dynamic> params,
  ) {
    if (session.phase != _Phase.waiting) {
      return _error(-32600, 'MCP initialization has already started.', id);
    }
    final clientInfo = params['clientInfo'];
    if (!_nonempty(params['protocolVersion']) ||
        params['capabilities'] is! Map<String, dynamic> ||
        clientInfo is! Map<String, dynamic> ||
        !_nonempty(clientInfo['name']) ||
        !_nonempty(clientInfo['version'])) {
      return _error(-32602, 'Invalid MCP initialize parameters.', id);
    }
    session.phase = _Phase.initializing;
    return _result(id, {
      'protocolVersion': protocolVersion,
      'capabilities': {
        'tools': {'listChanged': false},
      },
      'serverInfo': {'name': 'flutter_devkit', 'version': version},
    });
  }

  Future<Map<String, Object?>> _callTool(
    Object id,
    Map<String, dynamic> params,
    _Session session,
  ) async {
    final name = params['name'];
    final raw = params['arguments'];
    if (!_nonempty(name) ||
        params.containsKey('arguments') && raw is! Map<String, dynamic> ||
        params.containsKey('task')) {
      return _error(-32602, 'Invalid tools/call parameters.', id);
    }
    final tool = _tools[name];
    if (tool == null) return _error(-32602, 'Unknown tool.', id);
    final arguments = raw as Map<String, dynamic>? ?? {};
    if (!tool.matches(arguments)) {
      return _toolError(
        id,
        'Tool arguments do not match the advertised schema.',
      );
    }
    if (!session.allowToolCall()) {
      return _toolError(id, 'Tool call rate limit reached.');
    }
    try {
      final result = await _call(name as String, arguments);
      final text = jsonEncode(result);
      return _result(id, {
        'content': [
          {'type': 'text', 'text': text},
        ],
        'structuredContent': jsonDecode(text),
        'isError': false,
      });
    } on Object {
      return _toolError(id, 'Tool execution failed.');
    }
  }

  Future<void> _write(Map<String, Object?> response, StringSink output) async {
    var line = jsonEncode(response);
    if (utf8.encode(line).length > maximumMessageBytes) {
      line = jsonEncode(
        _error(
          -32000,
          'Response exceeds the stdio byte limit.',
          response['id'],
        ),
      );
    }
    output.writeln(line);
    if (output is IOSink) await output.flush();
  }
}

enum _Phase { waiting, initializing, ready }

final class _Session {
  _Phase phase = _Phase.waiting;
  final _window = Stopwatch()..start();
  int _callsInWindow = 0;

  bool allowToolCall() {
    if (_window.elapsedMilliseconds >= 1000) {
      _window.reset();
      _callsInWindow = 0;
    }
    if (_callsInWindow >= 32) return false;
    _callsInWindow++;
    return true;
  }
}

bool _nonempty(Object? value) => value is String && value.trim().isNotEmpty;

Map<String, Object?> _result(Object id, Map<String, Object?> result) => {
  'jsonrpc': '2.0',
  'id': id,
  'result': result,
};

Map<String, Object?> _error(int code, String message, [Object? id]) => {
  'jsonrpc': '2.0',
  if (id != null) 'id': id,
  'error': {'code': code, 'message': message},
};

Map<String, Object?> _toolError(Object id, String message) => _result(id, {
  'content': [
    {'type': 'text', 'text': message},
  ],
  'isError': true,
});

final _toolName = RegExp(r'^[A-Za-z0-9_.-]{1,128}$');
const _types = {
  'array',
  'boolean',
  'integer',
  'null',
  'number',
  'object',
  'string',
};

Map<String, _Tool> _toolCatalog(List<Map<String, Object?>> definitions) {
  final catalog = <String, _Tool>{};
  for (final definition in definitions) {
    final Object? copy;
    try {
      copy = jsonDecode(jsonEncode(definition));
    } on JsonUnsupportedObjectError {
      throw ArgumentError('Tool definitions must be JSON compatible.');
    }
    if (copy is! Map<String, dynamic>) {
      throw ArgumentError('Expected an MCP tool definition object.');
    }
    final name = copy['name'];
    final schema = copy['inputSchema'];
    if (name is! String ||
        !_toolName.hasMatch(name) ||
        catalog.containsKey(name) ||
        schema is! Map<String, dynamic> ||
        schema['type'] != 'object' ||
        copy.containsKey('outputSchema') ||
        copy.containsKey('execution')) {
      throw ArgumentError('Invalid or unsupported MCP tool definition.');
    }
    final properties = schema['properties'];
    final required = schema['required'];
    final additional = schema['additionalProperties'];
    if (schema.keys.any(
          (key) => !const {
            'type',
            'properties',
            'required',
            'additionalProperties',
            'description',
            'title',
          }.contains(key),
        ) ||
        schema.containsKey('properties') &&
            properties is! Map<String, dynamic> ||
        schema.containsKey('required') && required is! List ||
        schema.containsKey('additionalProperties') && additional is! bool) {
      throw ArgumentError('Invalid or unsupported MCP tool input schema.');
    }

    final types = <String, String>{};
    for (final entry in (properties as Map<String, dynamic>? ?? {}).entries) {
      final property = entry.value;
      if (property is! Map<String, dynamic> ||
          !_types.contains(property['type']) ||
          property.keys.any(
            (key) => !const {'type', 'description', 'title'}.contains(key),
          )) {
        throw ArgumentError('Unsupported MCP tool property schema.');
      }
      types[entry.key] = property['type'] as String;
    }
    final requiredNames = <String>{};
    for (final field in (required as List?) ?? []) {
      if (field is! String ||
          !types.containsKey(field) ||
          !requiredNames.add(field)) {
        throw ArgumentError('Invalid required MCP tool property.');
      }
    }
    catalog[name] = _Tool(copy, types, requiredNames, additional != false);
  }
  return catalog;
}

final class _Tool {
  _Tool(this.definition, this.types, this.required, this.additional);

  final Map<String, dynamic> definition;
  final Map<String, String> types;
  final Set<String> required;
  final bool additional;

  bool matches(Map<String, dynamic> arguments) =>
      required.every(arguments.containsKey) &&
      arguments.entries.every((entry) {
        final value = entry.value;
        return switch (types[entry.key]) {
          'array' => value is List,
          'boolean' => value is bool,
          'integer' => value is int,
          'null' => value == null,
          'number' => value is num && value.isFinite,
          'object' => value is Map<String, dynamic>,
          'string' => value is String,
          _ => additional,
        };
      });
}
