import 'security.dart' show containsRecognizedCredential;

/// Validates logical references only. The project can supply their definitions
/// and generation checks the selected roles against discovered widget contracts.
Map<String, Map<String, String>> normalizeApiWidgetRoles(Object? value) {
  const slots = {
    'list': {'loading', 'empty', 'error', 'retry'},
    'form': {'submitting', 'error', 'success', 'submit'},
  };
  const invalid = FormatException('Invalid api_widget_roles configuration.');
  if (value is! Map) throw invalid;
  final controls = RegExp(r'[\x00-\x1f\x7f-\x9f\u2028-\u202e\u2066-\u2069]');
  final result = <String, Map<String, String>>{};
  for (final MapEntry(key: kind, value: selections) in value.entries) {
    final allowed = slots[kind];
    if (kind is! String || allowed == null || selections is! Map) throw invalid;
    final roles = <String, String>{};
    for (final MapEntry(key: slot, value: role) in selections.entries) {
      if (slot is! String ||
          !allowed.contains(slot) ||
          role is! String ||
          role.isEmpty ||
          role.trim() != role ||
          controls.hasMatch(role) ||
          containsRecognizedCredential(role)) {
        throw invalid;
      }
      roles[slot] = role;
    }
    result[kind] = roles;
  }
  return result;
}

/// A stable slot path is meaningful even when the referenced role changes.
Map<String, String> apiWidgetSlots(Map<String, Object?> manifest) {
  if (!manifest.containsKey('api_widget_roles')) return {};
  final roles = normalizeApiWidgetRoles(manifest['api_widget_roles']);
  return {
    for (final kind in roles.entries)
      for (final slot in kind.value.entries)
        '${kind.key}.${slot.key}': slot.value,
  };
}
