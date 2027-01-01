import 'security.dart' show containsRecognizedCredential;

final _publicName = RegExp(r'^[a-zA-Z$][a-zA-Z0-9_$]*$');
final _control = RegExp(r'[\x00-\x1f\x7f]');
const _invalid = FormatException(
  'Use distinct public names or explicit method signatures in required_methods.',
);

String _name(Object? value) {
  if (value is! String ||
      !_publicName.hasMatch(value) ||
      containsRecognizedCredential(value)) {
    throw _invalid;
  }
  return value;
}

String _type(Object? value) {
  if (value is! String ||
      value.isEmpty ||
      value.trim() != value ||
      _control.hasMatch(value) ||
      containsRecognizedCredential(value)) {
    throw _invalid;
  }
  return value;
}

typedef _Argument = ({String? name, String type, bool required});

/// Positional parameter names are not part of the call. Named parameters
/// are keyed by name and may be reordered without changing the contract.
List<_Argument> _arguments(Object? raw, {bool captured = false}) {
  if (raw is! List) throw _invalid;
  final positional = <_Argument>[];
  final named = <String, _Argument>{};
  var optional = false;
  for (final item in raw) {
    if (item is! Map || item['named'] is! bool || item['required'] is! bool) {
      throw _invalid;
    }
    final isNamed = item['named'] as bool;
    if (!captured && item.length != (isNamed ? 4 : 3)) throw _invalid;
    final name = isNamed ? _name(item['name']) : null;
    final argument = (
      name: name,
      type: _type(item['type']),
      required: item['required'] as bool,
    );
    if (name != null) {
      if (optional || named.containsKey(name)) throw _invalid;
      named[name] = argument;
    } else {
      if (named.isNotEmpty || (optional && argument.required)) throw _invalid;
      optional = !argument.required;
      positional.add(argument);
    }
  }
  return [
    ...positional,
    for (final name in named.keys.toList()..sort()) named[name]!,
  ];
}

final class RoleMethod {
  RoleMethod._(this.name, this.returnType, this._parameters);

  final String name;
  final String? returnType;
  final List<_Argument> _parameters;

  Object get evidence => returnType == null
      ? name
      : {
          'name': name,
          'return_type': returnType,
          'parameters': [
            for (final parameter in _parameters)
              {
                if (parameter.name != null) 'name': parameter.name,
                'type': parameter.type,
                'named': parameter.name != null,
                'required': parameter.required,
              },
          ],
        };

  bool accepts(Map method) {
    if (returnType == null) return true;
    if (method['return_type'] != returnType ||
        (method['type_parameters'] as List? ?? const []).isNotEmpty) {
      return false;
    }
    final parameters = _arguments(method['parameters'], captured: true);
    if (parameters.length != _parameters.length) return false;
    for (var i = 0; i < parameters.length; i++) {
      if (parameters[i] != _parameters[i]) return false;
    }
    return true;
  }
}

List<RoleMethod> requiredRoleMethods(Map role) {
  if (!role.containsKey('required_methods')) return const [];
  final raw = role['required_methods'];
  if (raw is! List || raw.isEmpty) throw _invalid;
  final methods = <String, RoleMethod>{};
  for (final item in raw) {
    final RoleMethod method;
    if (item is String) {
      method = RoleMethod._(_name(item), null, const []);
    } else if (item is Map && item.length == 3) {
      method = RoleMethod._(
        _name(item['name']),
        _type(item['return_type']),
        _arguments(item['parameters']),
      );
    } else {
      throw _invalid;
    }
    if (methods.containsKey(method.name)) throw _invalid;
    methods[method.name] = method;
  }
  return [for (final name in methods.keys.toList()..sort()) methods[name]!];
}

/// Public static fields accessed directly on a bound type. Preserve the
/// analyzer's type spelling, including generic arguments and nullability.
Map<String, String> requiredStaticFields(Map role) {
  if (!role.containsKey('required_static_fields')) return const {};
  const invalid = FormatException(
    'Use a nonempty map of public field names to exact types in required_static_fields.',
  );
  final raw = role['required_static_fields'];
  if (raw is! Map || raw.isEmpty) throw invalid;
  try {
    final fields = <String, String>{
      for (final entry in raw.entries) _name(entry.key): _type(entry.value),
    };
    return {for (final key in fields.keys.toList()..sort()) key: fields[key]!};
  } on FormatException {
    throw invalid;
  }
}

/// Resolve identity and exportability before checking any capabilities.
/// A compatible-looking candidate cannot settle an ambiguous role.
({
  String status,
  List<String> missing,
  List<String> mismatches,
  List<String> missingFields,
  List<String> fieldMismatches,
})
assessRoleCandidates(
  List<Map<String, Object?>> candidates,
  List<RoleMethod> required,
  Map<String, String> staticFields,
) {
  final status = switch (candidates.length) {
    0 => 'missing',
    1 when (candidates.single['import_uris'] as List).isEmpty =>
      'not_importable',
    1 => 'resolved',
    _ => 'ambiguous',
  };
  if (status != 'resolved' || (required.isEmpty && staticFields.isEmpty)) {
    return (
      status: status,
      missing: const [],
      mismatches: const [],
      missingFields: const [],
      fieldMismatches: const [],
    );
  }

  final symbol = candidates.single;
  const types = {'class', 'enum', 'mixin', 'extension_type'};
  final available = <String, Map>{
    if (types.contains(symbol['kind']))
      for (final method
          in (symbol['methods'] as List? ?? const []).whereType<Map>())
        if (method['kind'] == 'method' &&
            method['static'] == false &&
            method['name'] is String)
          method['name'] as String: method,
  };
  final missing = <String>[];
  final mismatches = <String>[];
  for (final requirement in required) {
    final method = available[requirement.name];
    if (method == null) {
      missing.add(requirement.name);
    } else if (!requirement.accepts(method)) {
      mismatches.add(requirement.name);
    }
  }
  final fields = <String, Map>{
    if (staticFields.isNotEmpty && types.contains(symbol['kind']))
      for (final field
          in (symbol['fields'] as List? ?? const []).whereType<Map>())
        if (field['kind'] == 'field' &&
            field['static'] == true &&
            field['name'] is String)
          field['name'] as String: field,
  };
  final missingFields = <String>[];
  final fieldMismatches = <String>[];
  for (final entry in staticFields.entries) {
    final field = fields[entry.key];
    if (field == null) {
      missingFields.add(entry.key);
    } else if (field['type'] != entry.value) {
      fieldMismatches.add(entry.key);
    }
  }
  final compatible =
      missing.isEmpty &&
      mismatches.isEmpty &&
      missingFields.isEmpty &&
      fieldMismatches.isEmpty;
  return (
    status: compatible ? 'resolved' : 'incompatible',
    missing: missing,
    mismatches: mismatches,
    missingFields: missingFields,
    fieldMismatches: fieldMismatches,
  );
}
