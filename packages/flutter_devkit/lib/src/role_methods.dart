import 'security.dart' show containsRecognizedCredential;

final _publicName = RegExp(r'^[a-zA-Z$][a-zA-Z0-9_$]*$');

/// Normalize only explicit method requirements. Do not infer a contract from
/// a role's name or treat an empty declaration as a successful check.
List<String> requiredRoleMethods(Map role) {
  if (!role.containsKey('required_methods')) return const [];
  const invalid = FormatException(
    'required_methods must list distinct public method identifiers.',
  );
  final raw = role['required_methods'];
  if (raw is! List || raw.isEmpty) throw invalid;
  final names = <String>{};
  for (final name in raw) {
    if (name is! String ||
        !_publicName.hasMatch(name) ||
        containsRecognizedCredential(name) ||
        !names.add(name)) {
      throw invalid;
    }
  }
  return names.toList()..sort();
}

/// Use only declared instance methods from the indexed public signature.
/// Getters, static methods and unrelated extension methods cannot satisfy it.
List<String> _missingRoleMethods(
  Map<String, Object?> symbol,
  List<String> required,
) {
  if (required.isEmpty) return const [];
  if (!const {
    'class',
    'enum',
    'mixin',
    'extension_type',
  }.contains(symbol['kind'])) {
    return required;
  }
  final available = <String>{
    for (final method
        in (symbol['methods'] as List? ?? const []).whereType<Map>())
      if (method['kind'] == 'method' &&
          method['static'] == false &&
          method['name'] is String)
        method['name'] as String,
  };
  return [
    for (final name in required)
      if (!available.contains(name)) name,
  ];
}

/// Resolve identity and exportability before checking any capabilities.
/// A compatible-looking candidate cannot settle an ambiguous role.
({String status, List<String> missing}) assessRoleCandidates(
  List<Map<String, Object?>> candidates,
  List<String> required,
) {
  if (candidates.isEmpty) return (status: 'missing', missing: const []);
  if (candidates.length > 1) return (status: 'ambiguous', missing: const []);
  final symbol = candidates.single;
  if ((symbol['import_uris'] as List).isEmpty) {
    return (status: 'not_importable', missing: const []);
  }
  final missing = _missingRoleMethods(symbol, required);
  return (
    status: missing.isEmpty ? 'resolved' : 'incompatible',
    missing: missing,
  );
}
