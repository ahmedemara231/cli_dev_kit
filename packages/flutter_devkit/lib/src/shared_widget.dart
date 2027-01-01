import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/element/element.dart';

/// A loading slot supplies no arguments. Check the real exported Flutter
/// element in the same analyzer session, including indirect subclasses.
Future<bool> supportsLoadingWidget(ClassElement declaration) async {
  final constructor = declaration.unnamedConstructor;
  if (declaration.isAbstract ||
      declaration.typeParameters.isNotEmpty ||
      constructor == null ||
      !constructor.isPublic ||
      constructor.formalParameters.any((p) => p.isRequired)) {
    return false;
  }
  final result = await declaration.library.session.getLibraryByUri(
    'package:flutter/widgets.dart',
  );
  if (result is! LibraryElementResult) return false;
  final widget = result.element.exportNamespace.get2('Widget');
  return widget is ClassElement &&
      declaration.allSupertypes.any((type) => type.element == widget);
}
