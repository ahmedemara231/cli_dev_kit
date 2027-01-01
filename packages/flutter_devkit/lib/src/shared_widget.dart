import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';

/// A status widget receives no arguments.
Future<bool> supportsStatusWidget(ClassElement declaration) async {
  final parameters = declaration.unnamedConstructor?.formalParameters;
  if (parameters == null || parameters.any((p) => p.isRequired)) return false;
  return _isConcreteWidget(declaration);
}

/// Match the action contract used by the built-in widget generator. Require
/// a nullable callback so a pending submission can disable the control.
Future<bool> supportsActionWidget(ClassElement declaration) async {
  final parameters = declaration.unnamedConstructor?.formalParameters;
  if (parameters == null) return false;
  DartType? label;
  DartType? callback;
  for (final parameter in parameters) {
    if (parameter.isNamed && parameter.name == 'label') {
      label = parameter.type;
    } else if (parameter.isNamed && parameter.name == 'onPressed') {
      callback = parameter.type;
    } else if (parameter.isRequired) {
      return false;
    }
  }
  if (label == null ||
      !label.isDartCoreString ||
      label.nullabilitySuffix != NullabilitySuffix.none ||
      callback is! FunctionType ||
      callback.nullabilitySuffix != NullabilitySuffix.question ||
      callback.typeParameters.isNotEmpty ||
      callback.formalParameters.isNotEmpty ||
      callback.returnType is! VoidType) {
    return false;
  }
  return _isConcreteWidget(declaration);
}

/// Check the real exported Flutter element in the same analyzer session,
/// including indirect subclasses.
Future<bool> _isConcreteWidget(ClassElement declaration) async {
  if (declaration.isAbstract ||
      declaration.typeParameters.isNotEmpty ||
      declaration.unnamedConstructor?.isPublic != true) {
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
