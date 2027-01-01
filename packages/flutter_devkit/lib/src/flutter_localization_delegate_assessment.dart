/// Observes direct declarations used by the reviewed Flutter 3.50.2 generator.
Map<String, Object?> flutterLocalizationDelegateAssessment(
  Map<String, dynamic>? pubspec, {
  required Map<String, Object?> capturedSource,
}) {
  final flutter = pubspec?['flutter'];
  final dependencies = pubspec?['dependencies'];
  final generate = flutter is Map ? flutter['generate'] : null;
  final valid =
      pubspec != null &&
      (flutter == null || flutter is Map) &&
      (dependencies == null || dependencies is Map) &&
      (generate == null || generate is bool);
  final enabled = valid && generate == true;
  final standalone = [
    if (dependencies is Map)
      for (final name in ['material_ui', 'cupertino_ui'])
        if (dependencies.containsKey(name)) name,
  ];
  final (libraryImport, delegates) = switch (standalone.firstOrNull) {
    'material_ui' => (
      'package:material_ui/material_ui.dart',
      'GlobalMaterialLocalizations.delegates',
    ),
    'cupertino_ui' => (
      'package:cupertino_ui/cupertino_ui.dart',
      'GlobalCupertinoLocalizations.delegates',
    ),
    _ => (
      'package:flutter_localizations/flutter_localizations.dart',
      'GlobalMaterialLocalizations.delegates',
    ),
  };
  return {
    'id': 'flutter_3_50_2_localization_delegates',
    'classification': 'toolchain',
    'status': !valid
        ? 'unresolved'
        : enabled
        ? 'observed'
        : 'not_enabled',
    'captured_source': capturedSource,
    'standalone_dependencies': standalone,
    if (enabled) ...{
      'generated_import': libraryImport,
      'core_widgets_import': 'package:flutter/widgets.dart',
      'delegate_spread': delegates,
    },
    'runtime_status': 'pending',
    'limitations': [
      'Shows the import and delegate spread selected by the reviewed Flutter '
          '3.50.2 generator for the declared dependencies.',
      'Package resolution, successful generation and widget behavior require '
          'separate verification.',
    ],
  };
}
