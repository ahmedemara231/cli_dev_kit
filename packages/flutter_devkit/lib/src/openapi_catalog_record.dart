part of 'contract_catalog.dart';

final _openApiMetadataControl = RegExp(
  r'[\x00-\x1f\x7f-\x9f\u2028-\u202e\u2066-\u2069]',
);

/// Reports the author's API version label as opaque metadata.
Map<String, Object?> describeDeclaredApiVersion(Map document) {
  final info = document['info'];
  if (!document.containsKey('info') ||
      (info is Map && !info.containsKey('version'))) {
    return {'status': 'not_declared'};
  }
  return _apiVersionLabel(info is Map ? info['version'] : null);
}

Map<String, Object?> _apiVersionLabel(Object? value) {
  if (value is! String ||
      value.length > 128 ||
      value.trim().isEmpty ||
      _openApiMetadataControl.hasMatch(value) ||
      containsRecognizedCredential(value)) {
    return {'status': 'partial', 'diagnostic': 'invalid_api_version_label'};
  }
  return {'status': 'declared', 'value': value};
}

Map<String, Object?> _compareApiVersions(
  Map<String, Object?> before,
  Map<String, Object?> after,
) => {
  'before': before,
  'after': after,
  'changed': before['status'] == 'declared' && after['status'] == 'declared'
      ? before['value'] != after['value']
      : null,
};

/// Binds a normalized OpenAPI document to the exact input capture.
abstract final class OpenApiCatalogRecord {
  static const storageKind = 'openapi_contract';
  static const _invalid = FormatException('Invalid stored OpenAPI provenance.');
  static final _digest = RegExp(r'^[a-f0-9]{64}(?![\s\S])');

  static ({Map<String, Object?> record, Map<String, Object?> source}) capture(
    Map<String, dynamic> document,
    String path,
    String digest,
  ) {
    final source = _source(path, digest, document['openapi']);
    return (
      source: source,
      record: {
        'devkit_kind': storageKind,
        'schema_version': 1,
        'source': source,
        'document': document,
      },
    );
  }

  static ({Map<String, dynamic> document, Map<String, Object?> source}) replay(
    Map<String, dynamic> record,
  ) {
    final source = record['source'];
    final document = record['document'];
    if (record.length != 4 ||
        record['devkit_kind'] != storageKind ||
        record['schema_version'] is! int ||
        record['schema_version'] != 1 ||
        source is! Map ||
        source.length != 4 ||
        source['format'] != 'openapi' ||
        document is! Map<String, dynamic> ||
        source['version'] != document['openapi']) {
      throw _invalid;
    }
    return (
      document: document,
      source: _source(source['path'], source['sha256'], source['version']),
    );
  }

  static Map<String, Object?> _source(
    Object? path,
    Object? digest,
    Object? version,
  ) {
    if (path is! String ||
        path.length > 2048 ||
        _openApiMetadataControl.hasMatch(path) ||
        containsRecognizedCredential(path) ||
        digest is! String ||
        !_digest.hasMatch(digest) ||
        version is! String) {
      throw _invalid;
    }
    try {
      validateRelativePath(path);
    } on FormatException {
      throw _invalid;
    }
    return {
      'format': 'openapi',
      'version': version,
      'path': path,
      'sha256': digest,
    };
  }
}
