import 'dart:convert';

/// Reads local OpenAPI 3.0/3.1 documents and renders a conservative Material
/// fallback. The host application supplies transport and authorization.
final class ContractService {
  ContractService(this._document) {
    final version = _document['openapi'];
    if (version is! String || !RegExp(r'^3\.[01]\.\d+$').hasMatch(version)) {
      throw const FormatException('Expected an OpenAPI 3.0 or 3.1 document.');
    }
  }

  /// Renders an isolated Flutter entrypoint with a synthetic list loader.
  String renderListPreview(
    String operationId, {
    required String status,
    required List<Map<String, Object?>> rows,
    required bool allowsEmpty,
    required bool useMaterialUi,
    ({String title, String? subtitle})? displayFields,
  }) {
    final operation = _operations().singleWhere(
      (operation) => operation.id == operationId,
      orElse: () =>
          throw const FormatException('Select a stored operation ID.'),
    );
    final list = _listSource(
      operation,
      'PreviewItems',
      expectedStatus: status,
      displayFields: displayFields,
    );
    if (rows.any((row) => row[list.title] == null)) {
      throw const FormatException(
        'Synthetic rows require a populated list title.',
      );
    }
    final fields = [
      list.title,
      if (list.subtitle case final String subtitle) subtitle,
    ];
    final visibleRows = [
      for (final row in rows)
        {
          for (final field in fields)
            if (row.containsKey(field)) field: row[field],
        },
    ];
    return _listPreview(
      list.source,
      visibleRows,
      allowsEmpty,
      _materialPackage(useMaterialUi),
    );
  }

  /// Renders a development-only form with a local simulated submit callback.
  String renderFormPreview(String operationId, {required bool useMaterialUi}) {
    final operation = _operations().singleWhere(
      (operation) => operation.id == operationId,
      orElse: () =>
          throw const FormatException('Select a stored operation ID.'),
    );
    final form = _formSource(operation, 'PreviewRequest', preview: true);
    return _formPreview(form, _materialPackage(useMaterialUi));
  }

  final Map<String, dynamic> _document;
  static const _methods = [
    'get',
    'put',
    'post',
    'delete',
    'options',
    'head',
    'patch',
    'trace',
  ];

  List<Map<String, Object?>> operations() => [
    for (final operation in _operations())
      {
        'id': operation.id,
        'method': operation.method.toUpperCase(),
        'path': operation.path,
        'requestBody': operation.data.containsKey('requestBody'),
        'responses': _responseKeys(operation),
      },
  ];

  /// `list` requires a GET with an array of objects in its successful JSON
  /// response and an explicit selection in `x-devkit-presentation`:
  /// `titleField` and an optional `subtitleField`. Only selected scalar values
  /// are included in the generated UI.
  ///
  /// `form` requires a POST, PUT or PATCH JSON object request with primitive
  /// properties. Supports scalar defaults, string enums, string length limits,
  /// and inclusive numeric range limits. Unsupported validation and fields
  /// identified as sensitive require an application-specific form.
  /// Set [useMaterialUi] when the host declares a `material_ui` dependency.
  Map<String, String> render(
    String operationId,
    String name, {
    required String kind,
    bool useMaterialUi = false,
    ({String name, String importUri})? loadingWidget,
    ({String name, String importUri})? emptyWidget,
    ({String name, String importUri})? submittingWidget,
    ({String name, String importUri})? errorWidget,
    ({String name, String importUri})? successWidget,
    ({String name, String importUri})? actionWidget,
  }) {
    if (!RegExp(r'^[a-z][a-z0-9]*(?:_[a-z0-9]+)*$').hasMatch(name)) {
      throw const FormatException('Expected a lowercase snake_case name.');
    }
    if (kind != 'list' && kind != 'form') {
      throw FormatException('Unknown presentation kind: $kind.');
    }
    if (operationId.isEmpty) {
      throw const FormatException('An operationId is required.');
    }
    final operations = _operations().where((op) => op.id == operationId);
    if (operations.isEmpty) {
      throw FormatException('Unknown operationId: $operationId.');
    }
    final operation = operations.single;
    final className = name.split('_').map((part) {
      return part[0].toUpperCase() + part.substring(1);
    }).join();

    final materialPackage = _materialPackage(useMaterialUi);
    final prefixes = <String, String>{};
    String? reference(
      ({String name, String importUri})? component,
      String expectedKind,
      String alias,
    ) {
      if (component == null) return null;
      if (kind != expectedKind ||
          !RegExp(r'^[a-zA-Z$][a-zA-Z0-9_$]*$').hasMatch(component.name) ||
          !component.importUri.startsWith('package:')) {
        throw FormatException('Expected a public $expectedKind widget.');
      }
      final prefix = prefixes.putIfAbsent(component.importUri, () => alias);
      return '$prefix.${component.name}';
    }

    final loading = reference(loadingWidget, 'list', 'devkitLoading');
    final empty = reference(emptyWidget, 'list', 'devkitEmpty');
    final submitting = reference(submittingWidget, 'form', 'devkitSubmitting');
    final error = reference(errorWidget, kind, 'devkitError');
    final success = reference(successWidget, 'form', 'devkitSuccess');
    final action = reference(actionWidget, kind, 'devkitAction');
    final imports = [
      "import '$materialPackage';\n",
      for (final entry in prefixes.entries)
        'import ${_dartString(entry.key)} as ${entry.value};\n',
    ].join();
    final widget = kind == 'list'
        ? _listSource(
            operation,
            className,
            loadingWidget: loading,
            emptyWidget: empty,
            actionWidget: action,
            errorWidget: error,
          ).source
        : _formSource(
            operation,
            className,
            submittingWidget: submitting,
            errorWidget: error,
            successWidget: success,
            actionWidget: action,
          );
    return {'lib/devkit_generated/${name}_$kind.dart': '$imports$widget'};
  }

  List<_Operation> _operations() {
    final paths = _object(_document['paths'], 'paths');
    final ids = <String>{};
    final operations = <_Operation>[];
    for (final path in paths.keys.toList()..sort()) {
      if (path.startsWith('x-')) continue;
      if (!path.startsWith('/')) {
        throw FormatException('Invalid OpenAPI path: $path.');
      }
      final route = _resolve(paths[path], path);
      for (final method in _methods) {
        if (!route.containsKey(method)) continue;
        final data = _object(route[method], '$method $path');
        final id = data['operationId'];
        if (data.containsKey('operationId') &&
            (id is! String || id.trim().isEmpty)) {
          throw FormatException('Invalid operationId on $method $path.');
        }
        if (id is String && !ids.add(id)) {
          throw FormatException('Duplicate operationId: $id.');
        }
        final operation = _Operation(id as String?, method, path, data);
        _responseKeys(operation);
        operations.add(operation);
      }
    }
    return operations;
  }

  List<String> _responseKeys(_Operation operation) {
    final responses = _object(operation.data['responses'], 'responses');
    final keys = responses.keys.where((key) => !key.startsWith('x-')).toList()
      ..sort();
    if (keys.isEmpty ||
        keys.any(
          (key) => !RegExp(r'^(?:[1-5](?:XX|[0-9]{2})|default)$').hasMatch(key),
        )) {
      throw const FormatException('Expected OpenAPI response status codes.');
    }
    return keys;
  }

  ({String source, String title, String? subtitle}) _listSource(
    _Operation operation,
    String className, {
    String? expectedStatus,
    String? loadingWidget,
    String? emptyWidget,
    String? actionWidget,
    String? errorWidget,
    ({String title, String? subtitle})? displayFields,
  }) {
    if (operation.method != 'get') {
      throw const FormatException(
        'A list presentation requires a GET operation.',
      );
    }
    final (title: title, subtitle: subtitle) =
        displayFields ?? _contractListDisplayFields(operation);
    if (title.isEmpty || subtitle == '' || title == subtitle) {
      throw const FormatException(
        'Select distinct titleField and subtitleField names.',
      );
    }

    final responses = _object(operation.data['responses'], 'responses');
    final candidates = <({String status, Map<String, dynamic> schema})>[];
    for (final status in _responseKeys(
      operation,
    ).where((key) => key.startsWith('2'))) {
      final response = _resolve(responses[status], 'response $status');
      if (!response.containsKey('content')) continue;
      final content = _object(response['content'], 'response $status content');
      if (content.containsKey('application/json')) {
        candidates.add((
          status: status,
          schema: _jsonSchema(content, 'response $status'),
        ));
      }
    }
    if (candidates.length != 1) {
      throw const FormatException(
        'Expected one successful application/json response.',
      );
    }
    final candidate = candidates.single;
    if (expectedStatus != null && candidate.status != expectedStatus) {
      throw const FormatException(
        'Select the JSON list response used by the presentation.',
      );
    }
    final array = candidate.schema;
    _rejectComposition(array, 'list response');
    if (array['type'] != 'array') {
      throw const FormatException('Expected a JSON array response.');
    }
    final row = _resolve(array['items'], 'list items');
    _rejectComposition(row, 'list items');
    if (row['type'] != 'object') {
      throw const FormatException(
        'Expected object items in the list response.',
      );
    }
    final properties = _object(row['properties'], 'item properties');
    final required = _requiredFields(row, properties);
    final titleField = _displayField(properties, title);
    final subtitleField = subtitle != null
        ? _displayField(properties, subtitle)
        : null;
    return (
      source: _listWidget(
        className,
        titleField,
        loadingWidget: loadingWidget,
        emptyWidget: emptyWidget,
        actionWidget: actionWidget,
        errorWidget: errorWidget,
        titleRequired: required.contains(title) && !titleField.nullable,
        subtitle: subtitleField,
        subtitleRequired:
            required.contains(subtitle) && !(subtitleField?.nullable ?? false),
      ),
      title: title,
      subtitle: subtitle,
    );
  }

  ({String title, String? subtitle}) _contractListDisplayFields(
    _Operation operation,
  ) {
    final presentation = _object(
      operation.data['x-devkit-presentation'],
      'x-devkit-presentation with titleField and optional subtitleField',
    );
    final title = presentation['titleField'];
    final subtitle = presentation['subtitleField'];
    if (title is! String ||
        (presentation.containsKey('subtitleField') && subtitle is! String)) {
      throw const FormatException(
        'Select distinct titleField and subtitleField names.',
      );
    }
    return (title: title, subtitle: subtitle as String?);
  }

  _DisplayField _displayField(Map<String, dynamic> properties, String name) {
    final field = _resolve(properties[name], 'selected property $name');
    _rejectComposition(field, name);
    _rejectSensitive(name, field);
    if (field['writeOnly'] == true) {
      throw FormatException('Write-only field cannot be displayed: $name.');
    }
    final type = switch (field['type']) {
      'string' => 'String',
      'integer' => 'int',
      'number' => 'num',
      'boolean' => 'bool',
      _ => throw FormatException('Selected field must be a scalar: $name.'),
    };
    return _DisplayField(name, type, field['nullable'] == true);
  }

  String _formSource(
    _Operation operation,
    String className, {
    bool preview = false,
    String? submittingWidget,
    String? actionWidget,
    String? errorWidget,
    String? successWidget,
  }) {
    if (!const ['post', 'put', 'patch'].contains(operation.method)) {
      throw const FormatException(
        'A form requires a POST, PUT or PATCH operation.',
      );
    }
    final body = _resolve(operation.data['requestBody'], 'requestBody');
    final schema = _jsonSchema(
      _object(body['content'], 'request body content'),
      'request body',
    );
    _rejectKeys(schema, 'request body', {
      'type',
      'properties',
      'required',
      'additionalProperties',
      'title',
      'description',
      'example',
      'examples',
    });
    if (schema['type'] != 'object') {
      throw const FormatException('Expected an object request body.');
    }
    if (schema.containsKey('additionalProperties') &&
        schema['additionalProperties'] is! bool) {
      throw const FormatException(
        'A schema for additionalProperties requires a custom form.',
      );
    }
    final properties = _object(schema['properties'], 'request body properties');
    if (properties.isEmpty) {
      throw const FormatException('Expected at least one request property.');
    }
    if (preview && properties.length > 64) {
      throw const FormatException('Form previews support up to 64 properties.');
    }
    final required = _requiredFields(schema, properties);
    final fields = <_RequestProperty>[];
    for (final entry in properties.entries) {
      fields.add(
        _requestProperty(
          entry.key,
          _resolve(entry.value, 'request property ${entry.key}'),
          required: required.contains(entry.key),
          preview: preview,
        ),
      );
    }
    return _formWidget(
      className,
      fields,
      explicitOptions: preview,
      submittingWidget: submittingWidget,
      actionWidget: actionWidget,
      errorWidget: errorWidget,
      successWidget: successWidget,
    );
  }

  _RequestProperty _requestProperty(
    String name,
    Map<String, dynamic> schema, {
    required bool required,
    required bool preview,
  }) {
    _rejectSensitive(name, schema);
    final type = schema['type'];
    if (schema['readOnly'] == true || schema['nullable'] == true) {
      throw FormatException(
        'Read-only and nullable request properties require a custom form: $name.',
      );
    }
    if (!const ['string', 'integer', 'number', 'boolean'].contains(type)) {
      throw FormatException(
        'Unsupported request property type on $name: $type.',
      );
    }

    final isString = type == 'string';
    final isNumeric = type == 'integer' || type == 'number';
    final format = schema['format'];
    if (schema.containsKey('format') && !(isString && format == 'email')) {
      throw FormatException(
        'Unsupported request property format on $name: $format.',
      );
    }
    _rejectKeys(schema, name, {
      'type',
      'title',
      'description',
      'default',
      'nullable',
      'readOnly',
      'writeOnly',
      'example',
      'examples',
      'deprecated',
      if (isString) ...['enum', 'minLength', 'maxLength', 'format'],
      if (isNumeric) ...['minimum', 'maximum'],
    });
    List<String>? choices;
    if (schema.containsKey('enum')) {
      final raw = schema['enum'];
      if (preview && raw is List && raw.length > 64) {
        throw const FormatException('Form previews support up to 64 choices.');
      }
      if (raw is! List ||
          raw.isEmpty ||
          raw.any((value) => value is! String) ||
          raw.toSet().length != raw.length) {
        throw FormatException(
          'Expected a non-empty unique string enum on $name.',
        );
      }
      choices = raw.cast<String>();
    }
    final minLength = _length(schema, 'minLength', name);
    final maxLength = _length(schema, 'maxLength', name);
    final minimum = _bound(schema, 'minimum', name);
    final maximum = _bound(schema, 'maximum', name);
    if ((minLength != null && maxLength != null && minLength > maxLength) ||
        (minimum != null && maximum != null && minimum > maximum)) {
      throw FormatException('Conflicting validation limits on $name.');
    }
    final defaultValue = schema['default'];
    final kind = switch (type) {
      'string' when choices != null => 'choice',
      'string' when format == 'email' => 'email',
      'string' => 'text',
      'integer' => 'integer',
      'number' => 'decimal',
      'boolean' => 'boolean',
      _ => throw StateError('Unsupported property kind'),
    };
    if (schema.containsKey('default')) {
      final matchesType = switch (type) {
        'string' => defaultValue is String,
        'integer' => defaultValue is int,
        'number' => defaultValue is num && defaultValue.isFinite,
        'boolean' => defaultValue is bool,
        _ => false,
      };
      if (!matchesType ||
          (choices != null && !choices.contains(defaultValue)) ||
          (defaultValue is String &&
              ((minLength != null && defaultValue.runes.length < minLength) ||
                  (maxLength != null &&
                      defaultValue.runes.length > maxLength))) ||
          (defaultValue is num &&
              ((minimum != null && defaultValue < minimum) ||
                  (maximum != null && defaultValue > maximum)))) {
        throw FormatException(
          'Default value violates the property schema: $name.',
        );
      }
    }
    final previewChoices = preview && choices != null;
    if (previewChoices) {
      // Apply the declared length limits before assigning synthetic labels.
      final count = choices.where((choice) {
        final length = choice.runes.length;
        return (minLength == null || length >= minLength) &&
            (maxLength == null || length <= maxLength);
      }).length;
      if (count == 0) {
        throw const FormatException(
          'No declared choice satisfies the preview bounds.',
        );
      }
      choices = [for (var index = 1; index <= count; index++) 'Option $index'];
    }
    return _RequestProperty(
      name: name,
      kind: kind,
      required: required,
      choices: choices,
      minLength: previewChoices ? null : minLength,
      maxLength: previewChoices ? null : maxLength,
      minimum: minimum,
      maximum: maximum,
      defaultValue: preview ? null : defaultValue,
    );
  }

  Set<String> _requiredFields(
    Map<String, dynamic> schema,
    Map<String, dynamic> properties,
  ) {
    if (!schema.containsKey('required')) return {};
    final required = schema['required'];
    if (required is! List ||
        required.any((key) => key is! String || !properties.containsKey(key)) ||
        required.toSet().length != required.length) {
      throw const FormatException(
        'Required fields must refer to unique schema properties.',
      );
    }
    return required.cast<String>().toSet();
  }

  int? _length(Map<String, dynamic> schema, String key, String name) {
    if (!schema.containsKey(key)) return null;
    final value = schema[key];
    if (value is! int || value < 0) {
      throw FormatException('Expected a non-negative $key on $name.');
    }
    return value;
  }

  num? _bound(Map<String, dynamic> schema, String key, String name) {
    if (!schema.containsKey(key)) return null;
    final value = schema[key];
    if (value is! num || !value.isFinite) {
      throw FormatException('Expected a finite $key on $name.');
    }
    return value;
  }

  void _rejectSensitive(String name, Map<String, dynamic> field) {
    final normalized = name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    final sensitive = const [
      'password',
      'passwd',
      'secret',
      'token',
      'credential',
      'apikey',
      'authorization',
      'privatekey',
      'creditcard',
      'socialsecurity',
    ].any(normalized.contains);
    if (field['x-sensitive'] == true ||
        field['format'] == 'password' ||
        sensitive) {
      throw FormatException(
        'Sensitive property requires a custom presentation: $name.',
      );
    }
  }

  void _rejectComposition(Map<String, dynamic> object, String context) {
    for (final key in const [
      'allOf',
      'anyOf',
      'oneOf',
      'not',
      'if',
      'then',
      'else',
    ]) {
      if (object.containsKey(key)) {
        throw FormatException('Unsupported schema keyword $key in $context.');
      }
    }
  }

  void _rejectKeys(
    Map<String, dynamic> object,
    String context,
    Set<String> supported,
  ) {
    for (final key in object.keys) {
      if (!supported.contains(key) && !key.startsWith('x-')) {
        throw FormatException('Unsupported schema keyword $key in $context.');
      }
    }
  }

  Map<String, dynamic> _jsonSchema(
    Map<String, dynamic> content,
    String context,
  ) {
    final media = _object(
      content['application/json'],
      'application/json for $context',
    );
    return _resolve(media['schema'], '$context schema');
  }

  Map<String, dynamic> _resolve(Object? value, String context) {
    var object = _object(value, context);
    final seen = <String>{};
    while (object.containsKey(r'$ref')) {
      final reference = object[r'$ref'];
      if (reference is! String || !reference.startsWith('#/')) {
        throw FormatException(
          'Only local JSON pointer references are supported in $context.',
        );
      }
      if (object.length != 1) {
        throw FormatException(
          'Reference siblings are unsupported in $context.',
        );
      }
      if (!seen.add(reference)) {
        throw FormatException('Cyclic schema reference in $context.');
      }
      Object? target = _document;
      final String pointer;
      try {
        pointer = Uri.decodeComponent(reference.substring(1));
      } on ArgumentError {
        throw FormatException('Invalid local JSON pointer in $context.');
      }
      for (final segment in pointer.substring(1).split('/')) {
        if (RegExp(r'~(?:[^01]|$)').hasMatch(segment)) {
          throw FormatException('Invalid local JSON pointer in $context.');
        }
        final token = segment.replaceAll('~1', '/').replaceAll('~0', '~');
        target = _object(target, 'reference target')[token];
      }
      object = _object(target, 'reference target for $context');
    }
    return object;
  }

  Map<String, dynamic> _object(Object? value, String context) {
    if (value is! Map || value.keys.any((key) => key is! String)) {
      throw FormatException('Expected an object for $context.');
    }
    return value.cast<String, dynamic>();
  }
}

final class _Operation {
  const _Operation(this.id, this.method, this.path, this.data);

  final String? id;
  final String method;
  final String path;
  final Map<String, dynamic> data;
}

final class _DisplayField {
  const _DisplayField(this.name, this.type, this.nullable);

  final String name;
  final String type;
  final bool nullable;
}

final class _RequestProperty {
  const _RequestProperty({
    required this.name,
    required this.kind,
    required this.required,
    this.choices,
    this.minLength,
    this.maxLength,
    this.minimum,
    this.maximum,
    this.defaultValue,
  });

  final String name;
  final String kind;
  final bool required;
  final List<String>? choices;
  final int? minLength;
  final int? maxLength;
  final num? minimum;
  final num? maximum;
  final Object? defaultValue;

  String source({required bool explicitOptions}) {
    final args = [
      _dartString(name),
      '_Kind.$kind',
      'required: $required',
      if (choices case final values?)
        'choices: [${values.map(_dartString).join(', ')}]'
      else if (explicitOptions)
        'choices: []',
      if (minLength != null || explicitOptions) 'minLength: $minLength',
      if (maxLength != null || explicitOptions) 'maxLength: $maxLength',
      if (minimum != null || explicitOptions) 'minimum: $minimum',
      if (maximum != null || explicitOptions) 'maximum: $maximum',
      if (defaultValue case final String value)
        'defaultValue: ${_dartString(value)}'
      else if (defaultValue case final value?)
        'defaultValue: $value'
      else if (explicitOptions)
        'defaultValue: null',
    ];
    return '_RequestField(${args.join(', ')})';
  }
}

String _dartString(String input) => jsonEncode(input).replaceAll(r'$', r'\$');

String _materialPackage(bool useMaterialUi) => useMaterialUi
    ? 'package:material_ui/material_ui.dart'
    : 'package:flutter/material.dart';

String _listPreview(
  String list,
  List<Map<String, Object?>> rows,
  bool allowsEmpty,
  String materialPackage,
) =>
    '''
// Development-only entrypoint. All displayed values are synthetic.
import 'dart:async';
import 'dart:convert';

import '$materialPackage';

void main() => runApp(const DevKitListPreview());

class DevKitListPreview extends StatefulWidget {
  const DevKitListPreview({super.key});

  @override
  State<DevKitListPreview> createState() => _DevKitListPreviewState();
}

enum _Scenario {
  success('Success'),
  loading('Loading'),
  ${allowsEmpty ? "empty('Empty')," : ''}
  failure('Error');

  const _Scenario(this.label);
  final String label;
}

enum _Refresh { idle, pending, failure }

class _DevKitListPreviewState extends State<DevKitListPreview> with _PreviewAppearance<DevKitListPreview> {
  final _rows = (jsonDecode(${_dartString(jsonEncode(rows))}) as List)
      .cast<Map<String, Object?>>()
      .map(PreviewItemsListRow.fromJson)
      .toList(growable: false);
  _Scenario _scenario = _Scenario.success;
  Key _listKey = UniqueKey();
  bool _failNext = false;
  _Refresh _refresh = _Refresh.idle;
  bool _failNextRefresh = false;

  Future<List<PreviewItemsListRow>> _load() async {
    switch (_scenario) {
      case _Scenario.loading:
        return Completer<List<PreviewItemsListRow>>().future;
      ${allowsEmpty ? 'case _Scenario.empty:\n        return const [];' : ''}
      case _Scenario.failure:
        if (_failNext) {
          _failNext = false;
          throw StateError('Synthetic load failure.');
        }
        return _rows;
      case _Scenario.success:
        return _rows;
    }
  }

  Future<void> _refreshItems() async {
    if (_scenario != _Scenario.success || _refresh == _Refresh.pending) return;
    final listKey = _listKey;
    final fails = _failNextRefresh;
    setState(() {
      _refresh = _Refresh.pending;
      _failNextRefresh = false;
    });
    await Future<void>.delayed(const Duration(milliseconds: 250));
    if (!mounted || _listKey != listKey) return;
    setState(() => _refresh = fails ? _Refresh.failure : _Refresh.idle);
  }

  @override
  Widget build(BuildContext context) => _previewApp(Scaffold(
      appBar: AppBar(title: const Text('Synthetic list preview')),
      body: Column(
        children: [
          Wrap(
            children: [
              for (final scenario in _Scenario.values)
                TextButton(
                  onPressed: () => setState(() {
                    _scenario = scenario;
                    _failNext = scenario == _Scenario.failure;
                    _refresh = _Refresh.idle;
                    _failNextRefresh = false;
                    _listKey = UniqueKey();
                  }),
                  child: Text(scenario.label),
                ),
            ],
          ),
          _appearanceControls(),
          if (_scenario == _Scenario.success)
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilterChip(
                  label: const Text('Fail next refresh'),
                  selected: _failNextRefresh,
                  onSelected: _refresh == _Refresh.pending
                      ? null
                      : (selected) => setState(() => _failNextRefresh = selected),
                ),
                if (_refresh != _Refresh.failure)
                  TextButton(
                    onPressed: _refresh == _Refresh.pending ? null : _refreshItems,
                    child: const Text('Refresh'),
                  ),
              ],
            ),
          if (_refresh == _Refresh.pending)
            const LinearProgressIndicator(semanticsLabel: 'Refreshing items'),
          if (_refresh == _Refresh.failure)
            Semantics(
              liveRegion: true,
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text('Could not refresh items.'),
                  TextButton(
                    onPressed: _refreshItems,
                    child: const Text('Retry refresh'),
                  ),
                ],
              ),
            ),
          Expanded(child: PreviewItemsList(key: _listKey, loadItems: _load)),
        ],
      ),
    ));
}

$_previewAppearance
$list
''';

const _previewAppearance = '''
mixin _PreviewAppearance<T extends StatefulWidget> on State<T> {
  bool _dark = false;
  TextDirection _direction = TextDirection.ltr;

  Widget _previewApp(Widget home) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData.light(),
    darkTheme: ThemeData.dark(),
    themeMode: _dark ? ThemeMode.dark : ThemeMode.light,
    builder: (context, child) => Directionality(
      textDirection: _direction,
      child: child!,
    ),
    home: home,
  );

  Widget _appearanceControls() => Wrap(
    spacing: 8,
    children: [
      FilterChip(
        label: const Text('Dark mode'),
        selected: _dark,
        onSelected: (selected) => setState(() => _dark = selected),
      ),
      FilterChip(
        label: const Text('Right to left'),
        selected: _direction == TextDirection.rtl,
        onSelected: (selected) => setState(() {
          _direction = selected ? TextDirection.rtl : TextDirection.ltr;
        }),
      ),
    ],
  );
}
''';

String _formPreview(String form, String materialPackage) =>
    '''
// Development-only entrypoint. Submissions are simulated locally.
import '$materialPackage';

void main() => runApp(const DevKitFormPreview());

class DevKitFormPreview extends StatefulWidget {
  const DevKitFormPreview({super.key});

  @override
  State<DevKitFormPreview> createState() => _DevKitFormPreviewState();
}

class _DevKitFormPreviewState extends State<DevKitFormPreview> with _PreviewAppearance<DevKitFormPreview> {
  bool _simulateFailure = false;

  Future<void> _submit(Map<String, Object?> _) async {
    if (_simulateFailure) throw StateError('Synthetic submit failure.');
  }

  @override
  Widget build(BuildContext context) => _previewApp(Scaffold(
      appBar: AppBar(title: const Text('Synthetic form preview')),
      body: Column(
        children: [
          _appearanceControls(),
          SwitchListTile(
            title: const Text('Simulate failure'),
            value: _simulateFailure,
            onChanged: (value) => setState(() => _simulateFailure = value),
          ),
          Expanded(child: PreviewRequestForm(submit: _submit)),
        ],
      ),
    ));
}

$_previewAppearance
$form
''';

String _listWidget(
  String name,
  _DisplayField title, {
  required bool titleRequired,
  String? loadingWidget,
  String? emptyWidget,
  String? actionWidget,
  String? errorWidget,
  _DisplayField? subtitle,
  required bool subtitleRequired,
}) {
  final loading = loadingWidget == null
      ? "const Center(child: CircularProgressIndicator(semanticsLabel: 'Loading items'))"
      : '$loadingWidget()';
  final empty = emptyWidget == null
      ? "const Center(child: Text('No items.'))"
      : '$emptyWidget()';
  final failure = errorWidget == null
      ? "const Text('Could not load items.')"
      : '$errorWidget()';
  final retry = actionWidget == null
      ? "TextButton(onPressed: _retry, child: const Text('Retry'))"
      : "$actionWidget(label: 'Retry', onPressed: _retry)";
  final titleRead =
      "_field<${title.type}>(data, ${_dartString(title.name)}, required: $titleRequired)";
  final subtitleRead = subtitle == null
      ? ''
      : "final subtitle = _field<${subtitle.type}>(data, ${_dartString(subtitle.name)}, required: $subtitleRequired);";
  return '''
/// A display row with only the explicitly selected contract properties.
class ${name}ListRow {
  const ${name}ListRow({required this.title, this.subtitle});

  factory ${name}ListRow.fromJson(Map<String, Object?> data) {
    final title = $titleRead;
    $subtitleRead
    return ${name}ListRow(
      title: title?.toString() ?? '',
      ${subtitle == null ? '' : 'subtitle: subtitle?.toString(),'}
    );
  }

  final String title;
  final String? subtitle;
}

T? _field<T>(Map<String, Object?> data, String key, {required bool required}) {
  final value = data[key];
  if (value == null && !required) return null;
  if (value is T) return value;
  throw FormatException('Unexpected value for selected list property: \$key.');
}

/// Add this widget to an application-owned route or scaffold.
class ${name}List extends StatefulWidget {
  const ${name}List({super.key, required this.loadItems});

  final Future<List<${name}ListRow>> Function() loadItems;

  @override
  State<${name}List> createState() => _${name}ListState();
}

class _${name}ListState extends State<${name}List> {
  late Future<List<${name}ListRow>> _items;

  @override
  void initState() {
    super.initState();
    _items = Future.sync(widget.loadItems);
  }

  void _retry() {
    setState(() {
      _items = Future.sync(widget.loadItems);
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<${name}ListRow>>(
      future: _items,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return $loading;
        }
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                $failure,
                $retry,
              ],
            ),
          );
        }
        final items = snapshot.requireData;
        if (items.isEmpty) return $empty;
        return ListView.builder(
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = items[index];
            return ListTile(
              title: Text(item.title),
              subtitle: item.subtitle == null ? null : Text(item.subtitle!),
            );
          },
        );
      },
    );
  }
}
''';
}

String _formWidget(
  String name,
  List<_RequestProperty> fields, {
  required bool explicitOptions,
  String? submittingWidget,
  String? actionWidget,
  String? errorWidget,
  String? successWidget,
}) {
  final failure = errorWidget == null
      ? "const Text('Could not submit. Please try again.')"
      : '$errorWidget()';
  final success = successWidget == null
      ? "const Text('Submitted.')"
      : '$successWidget()';
  final submit = actionWidget == null
      ? "FilledButton(onPressed: _submitting ? null : _submit, child: const Text('Submit'))"
      : "$actionWidget(label: 'Submit', onPressed: _submitting ? null : _submit)";
  final progress = submittingWidget == null
      ? "const LinearProgressIndicator(semanticsLabel: 'Submitting')"
      : '$submittingWidget()';
  final fieldSource = fields
      .map((field) => field.source(explicitOptions: explicitOptions))
      .join(',\n');
  final option = explicitOptions ? 'required ' : '';
  return '''
/// Collects a validated JSON request body. Transport, authorization, and
/// response handling belong to the application-supplied callback.
class ${name}Form extends StatefulWidget {
  const ${name}Form({super.key, required this.submit});

  final Future<void> Function(Map<String, Object?> body) submit;

  @override
  State<${name}Form> createState() => _${name}FormState();
}

class _${name}FormState extends State<${name}Form> {
  final _form = GlobalKey<FormState>();
  final _inputs = <String, Object?>{};
  bool _submitting = false;
  bool? _submissionSucceeded;

  @override
  void initState() {
    super.initState();
    for (final field in _fields) {
      final value = field.defaultValue;
      if (value != null) {
        _inputs[field.name] = field.isNumber ? value.toString() : value;
      }
    }
  }

  Future<void> _submit() async {
    if (_submitting || !_form.currentState!.validate()) return;
    final body = <String, Object?>{
      for (final field in _fields) field.name: ?field.parse(_inputs[field.name]),
    };
    setState(() {
      _submitting = true;
      _submissionSucceeded = null;
    });
    var succeeded = true;
    try {
      await widget.submit(Map.unmodifiable(body));
    } catch (_) {
      succeeded = false;
    }
    if (!mounted) return;
    setState(() {
      _submitting = false;
      _submissionSucceeded = succeeded;
    });
  }

  Widget _field(_RequestField field) {
    final decoration = InputDecoration(
      labelText: field.name,
      helperText: field.required ? 'Required' : null,
    );
    switch (field.kind) {
      case _Kind.boolean:
        return DropdownButtonFormField<bool>(
          key: ValueKey(field.name),
          initialValue: _inputs[field.name] as bool?,
          decoration: decoration,
          items: [
            if (!field.required)
              const DropdownMenuItem<bool>(child: Text('Unset')),
            const DropdownMenuItem<bool>(value: true, child: Text('Yes')),
            const DropdownMenuItem<bool>(value: false, child: Text('No')),
          ],
          onChanged: _submitting ? null : (value) => _inputs[field.name] = value,
          validator: field.validate,
        );
      case _Kind.choice:
        return DropdownButtonFormField<String>(
          key: ValueKey(field.name),
          initialValue: _inputs[field.name] as String?,
          decoration: decoration,
          isExpanded: true,
          items: [
            if (!field.required)
              const DropdownMenuItem<String>(child: Text('Unset')),
            for (final choice in field.choices)
              DropdownMenuItem<String>(value: choice, child: Text(choice)),
          ],
          onChanged: _submitting ? null : (value) => _inputs[field.name] = value,
          validator: field.validate,
        );
      case _Kind.text:
      case _Kind.email:
      case _Kind.integer:
      case _Kind.decimal:
        return TextFormField(
          key: ValueKey(field.name),
          initialValue: _inputs[field.name] as String?,
          decoration: decoration,
          enabled: !_submitting,
          keyboardType: field.isNumber
              ? TextInputType.numberWithOptions(signed: true, decimal: field.kind == _Kind.decimal)
              : field.kind == _Kind.email
                  ? TextInputType.emailAddress
                  : TextInputType.text,
          onChanged: (value) => _inputs[field.name] = value,
          validator: (_) => field.validate(_inputs[field.name]),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final field in _fields)
            Padding(padding: const EdgeInsets.only(bottom: 12), child: _field(field)),
          $submit,
          if (_submitting)
            $progress,
          if (_submissionSucceeded case final succeeded?)
            Semantics(liveRegion: true, child: succeeded ? $success : $failure),
        ],
      ),
    );
  }
}

const _fields = [
$fieldSource,
];

enum _Kind { text, email, integer, decimal, boolean, choice }

class _RequestField {
  const _RequestField(
    this.name,
    this.kind, {
    required this.required,
    ${explicitOptions ? 'required this.choices' : 'this.choices = const []'},
    ${option}this.minLength,
    ${option}this.maxLength,
    ${option}this.minimum,
    ${option}this.maximum,
    ${option}this.defaultValue,
  });

  final String name;
  final _Kind kind;
  final bool required;
  final List<String> choices;
  final int? minLength;
  final int? maxLength;
  final num? minimum;
  final num? maximum;
  final Object? defaultValue;

  bool get isNumber => kind == _Kind.integer || kind == _Kind.decimal;

  Object? parse(Object? input) {
    if (isNumber && (input is! String || input.trim().isEmpty)) return null;
    if (kind == _Kind.integer) return int.tryParse(input as String, radix: 10);
    if (kind == _Kind.decimal) {
      final value = double.tryParse(input as String);
      return value != null && value.isFinite ? value : null;
    }
    return input;
  }

  String? validate(Object? input) {
    final absent = input == null || (isNumber && input is String && input.trim().isEmpty);
    if (absent) return required ? 'Required.' : null;
    final value = parse(input);
    if (value == null) return 'Enter a valid number.';
    if (value is num) {
      if (minimum != null && value < minimum!) return 'Minimum: \$minimum.';
      if (maximum != null && value > maximum!) return 'Maximum: \$maximum.';
    }
    if (value is String) {
      final length = value.runes.length;
      if (minLength != null && length < minLength!) {
        return 'Minimum characters: \$minLength.';
      }
      if (maxLength != null && length > maxLength!) {
        return 'Maximum characters: \$maxLength.';
      }
    }
    return null;
  }
}
''';
}
