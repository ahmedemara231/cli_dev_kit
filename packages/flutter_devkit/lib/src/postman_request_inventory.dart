import 'project.dart';
import 'security.dart';

/// Reads declarations from a selected Postman collection.
abstract final class PostmanRequestInventory {
  static const _schemas = {
    'https://schema.getpostman.com/json/collection/v2.1.0/collection.json',
    'https://schema.postman.com/json/collection/v2.1.0/collection.json',
  };
  static final _httpMethod = RegExp(r'^[A-Z][A-Z0-9-]{0,31}(?![\s\S])');
  static final _variable = RegExp(r'\{\{[A-Za-z0-9_.-]{1,128}\}\}');
  static final _pathVariable = RegExp(r'^:[a-zA-Z][A-Za-z0-9_.-]{0,127}$');
  static final _unsafe = RegExp(
    r'[\x00-\x1f\x7f-\x9f\u2028-\u202e\u2066-\u2069]',
  );
  static final _unsafeSegment = RegExp(r'[\s\\/?#={}]');

  static bool recognizes(Object? input) =>
      input is Map &&
      input['info'] is Map &&
      _schemas.contains((input['info'] as Map)['schema']);

  static Map<String, Object?> inspect(
    Object? input,
    String path,
    String digest,
  ) {
    if (!recognizes(input)) {
      throw const FormatException(
        'Expected an explicit Postman v2.1 collection.',
      );
    }
    if (path.length > 2048 ||
        _unsafe.hasMatch(path) ||
        containsRecognizedCredential(path)) {
      throw const FormatException(
        'Select a safe project-relative Postman collection.',
      );
    }
    validateRelativePath(path);
    final requests = <Map<String, Object?>>[];
    var remaining = 1024;
    void visit(Object? items, List<int> parents) {
      if (items is! List || parents.length >= 24) {
        throw const FormatException('Expected a bounded Postman item list.');
      }
      for (final (index, item) in items.indexed) {
        if (remaining-- == 0) {
          throw const FormatException(
            'Postman collection exceeds the item limit.',
          );
        }
        if (item is! Map ||
            item.containsKey('item') == item.containsKey('request')) {
          throw const FormatException(
            'Expected a Postman folder or an explicit request declaration.',
          );
        }
        final position = [...parents, index];
        if (item.containsKey('item')) {
          visit(item['item'], position);
        } else {
          requests.add(_request(item, position));
        }
      }
    }

    visit((input as Map)['item'], const []);
    final partial = requests.any(
      (request) => (request['diagnostics'] as List).isNotEmpty,
    );
    return {
      'status': partial ? 'partial' : 'observed',
      'source': {
        'format': 'postman',
        'version': '2.1.0',
        'path': path,
        'sha256': digest,
      },
      'requests': requests,
    };
  }

  static Map<String, Object?> _request(Map item, List<int> position) {
    final request = item['request'];
    if (request is! Map && request is! String) {
      throw const FormatException('Expected a Postman request object or URL.');
    }
    final name = item['name'];
    final observed = request is Map ? request['method'] : null;
    final method =
        observed is String &&
            _httpMethod.hasMatch(observed) &&
            !containsRecognizedCredential(observed)
        ? observed
        : null;
    final url = _url(request is Map ? request['url'] : request);
    return {
      'item_path': position,
      if (name is String &&
          name.length <= 128 &&
          name.trim().isNotEmpty &&
          !_unsafe.hasMatch(name) &&
          !containsRecognizedCredential(name))
        'name': name,
      'method': method,
      'path': url?.path,
      'diagnostics': [
        if (method == null) 'method_unavailable',
        if (url == null) 'path_unavailable',
        if (url?.templated == true) 'unresolved_url_variables',
      ],
    };
  }

  static ({String path, bool templated})? _url(Object? value) {
    if (value is Map && value['path'] is List) {
      final segments = value['path'] as List;
      final host = value['host'];
      final raw = value['raw'];
      if ((host is List && host.length > 64) ||
          (host is String && host.length > 4096) ||
          (raw is String && raw.length > 4096)) {
        return null;
      }
      final templated =
          (raw is String && _variable.hasMatch(raw)) ||
          (host is String && _variable.hasMatch(host)) ||
          (host is List &&
              host.whereType<String>().any(
                (label) => label.length <= 256 && _variable.hasMatch(label),
              ));
      return _path(segments, templated: templated);
    }
    final raw = value is Map ? value['raw'] : value;
    if (raw is! String || raw.length > 4096 || _unsafe.hasMatch(raw)) {
      return null;
    }
    final base = _variable.matchAsPrefix(raw);
    final suffix = base == null ? raw : raw.substring(base.end);
    if (base != null && suffix.isNotEmpty && !suffix.startsWith('/')) {
      return null;
    }
    final uri = Uri.tryParse(suffix);
    if (uri == null ||
        (uri.hasScheme &&
            (!const {'http', 'https'}.contains(uri.scheme) ||
                uri.host.isEmpty)) ||
        (!uri.hasScheme && uri.hasAuthority) ||
        (!uri.hasScheme && base == null && !suffix.startsWith('/'))) {
      return null;
    }
    return _path(
      uri.pathSegments,
      templated: base != null || _variable.hasMatch(raw),
    );
  }

  static ({String path, bool templated})? _path(
    List segments, {
    required bool templated,
  }) {
    if (segments.length > 64) return null;
    final parts = <String>[];
    for (final (index, value) in segments.indexed) {
      if (value is! String || value.length > 256) return null;
      if (value.isEmpty && index != segments.length - 1) return null;
      if (value == '.' ||
          value == '..' ||
          containsRecognizedCredential(value)) {
        return null;
      }
      final sanitized = value.replaceAll(_variable, 'variable');
      if (_unsafe.hasMatch(sanitized) || _unsafeSegment.hasMatch(sanitized)) {
        return null;
      }
      if (_pathVariable.hasMatch(value) || sanitized != value) {
        parts.add(value.replaceAll(_variable, '{variable}'));
        templated = true;
      } else {
        parts.add(Uri.encodeComponent(value));
      }
    }
    return (path: '/${parts.join('/')}', templated: templated);
  }
}
