import 'dart:io';

import 'package:analyzer/dart/ast/ast.dart';

import 'dart_source_checks.dart';

/// Checks spelled type names in explicit top-level inheritance clauses.
List<DartSourceFinding> checkForbiddenInheritance(
  File source,
  Set<String> typeNames,
) => checkDartSource(source, 'inheritance', (unit) sync* {
  for (final declaration in unit.declarations) {
    for (final (clause, type) in _references(declaration)) {
      final prefix = type.importPrefix?.name.lexeme;
      final name = prefix == null
          ? type.name.lexeme
          : '$prefix.${type.name.lexeme}';
      if (typeNames.contains(name)) {
        yield (
          message: 'Forbidden Dart inheritance reference in $clause.',
          offset: type.offset,
        );
      }
    }
  }
});

Iterable<(String, NamedType)> _references(
  CompilationUnitMember declaration,
) sync* {
  final (superclass, mixins, interfaces, constraints) = switch (declaration) {
    ClassDeclaration() => (
      declaration.extendsClause?.superclass,
      declaration.withClause,
      declaration.implementsClause,
      null,
    ),
    ClassTypeAlias() => (
      declaration.superclass,
      declaration.withClause,
      declaration.implementsClause,
      null,
    ),
    MixinDeclaration() => (
      null,
      null,
      declaration.implementsClause,
      declaration.onClause,
    ),
    EnumDeclaration() => (
      null,
      declaration.withClause,
      declaration.implementsClause,
      null,
    ),
    ExtensionTypeDeclaration() => (
      null,
      null,
      declaration.implementsClause,
      null,
    ),
    _ => (null, null, null, null),
  };
  if (superclass != null) yield ('extends', superclass);
  if (constraints != null) {
    for (final type in constraints.superclassConstraints) {
      yield ('on', type);
    }
  }
  if (mixins != null) {
    for (final type in mixins.mixinTypes) {
      yield ('with', type);
    }
  }
  if (interfaces != null) {
    for (final type in interfaces.interfaces) {
      yield ('implements', type);
    }
  }
}
