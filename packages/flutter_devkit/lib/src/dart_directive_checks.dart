import 'dart:io';

import 'package:analyzer/dart/ast/ast.dart';

import 'dart_source_checks.dart';

enum DartDirectiveKind {
  imports('import'),
  exports('export');

  const DartDirectiveKind(this.label);
  final String label;

  bool matches(NamespaceDirective directive) => switch (this) {
    imports => directive is ImportDirective,
    exports => directive is ExportDirective,
  };
}

/// Matches direct and conditional URI literals in the selected directive kind.
List<DartSourceFinding> checkForbiddenUris(
  File source,
  DartDirectiveKind kind,
  Set<String> uris,
  List<String> uriPrefixes,
) => checkDartSource(source, kind.label, (unit) sync* {
  for (final directive in unit.directives.whereType<NamespaceDirective>()) {
    if (!kind.matches(directive)) continue;
    for (final literal in [
      directive.uri,
      for (final configuration in directive.configurations) configuration.uri,
    ]) {
      final uri = literal.stringValue;
      if (uri == null ||
          (!uris.contains(uri) && !uriPrefixes.any(uri.startsWith))) {
        continue;
      }
      yield (message: 'Forbidden Dart ${kind.label}.', offset: literal.offset);
    }
  }
});
