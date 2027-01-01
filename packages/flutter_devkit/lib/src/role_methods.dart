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

/// Resolve identity and exportability before checking any capabilities.
/// A compatible-looking candidate cannot settle an ambiguous role.
({String status, List<String> missing, List<String> mismatches})
assessRoleCandidates(
  List<Map<String, Object?>> candidates,
  List<RoleMethod> required,
) {
  final status = switch (candidates.length) {
    0 => 'missing',
    1 when (candidates.single['import_uris'] as List).isEmpty =>
      'not_importable',
    1 => 'resolved',
    _ => 'ambiguous',
  };
  if (status != 'resolved' || required.isEmpty) {
    return (status: status, missing: const [], mismatches: const []);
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
  return (
    status: missing.isEmpty && mismatches.isEmpty ? 'resolved' : 'incompatible',
    missing: missing,
    mismatches: mismatches,
  );
}
