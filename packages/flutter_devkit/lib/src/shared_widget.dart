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

/// Groups normalized API slots by logical role, independent of symbol names.
/// A role used across both kinds must satisfy every selected contract.
final class WidgetRoleContracts {
  WidgetRoleContracts(Map<String, Map<String, String>> selections) {
    for (final kind in selections.entries) {
      final actions = <String>{};
      final statuses = <String>{};
      for (final slot in kind.value.entries) {
        (_slots[slot.value] ??= []).add('${kind.key}.${slot.key}');
        if (slot.key == 'retry' || slot.key == 'submit') {
          actions.add(slot.value);
        } else {
          statuses.add(slot.value);
        }
      }
      _conflicts.addAll(actions.intersection(statuses));
      _actions.addAll(actions);
      _statuses.addAll(statuses);
    }
  }

  final _slots = <String, List<String>>{};
  final _actions = <String>{};
  final _statuses = <String>{};
  final _conflicts = <String>{};

  Map<String, Future<bool> Function(ClassElement)> get checks => {
    for (final role in _slots.keys)
      role: (declaration) async =>
          !_conflicts.contains(role) &&
          (!_actions.contains(role) ||
              await supportsActionWidget(declaration)) &&
          (!_statuses.contains(role) ||
              await supportsStatusWidget(declaration)),
  };

  /// Keep the ordinary discovery status separate from consumer suitability.
  /// An ambiguous or missing declaration must never look like a type error.
  List<Map<String, Object?>> assess(Map<String, Object?> report) {
    final roles = {
      for (final row in (report['roles'] as List).cast<Map>()) row['role']: row,
    };
    final symbols = {
      for (final row in (report['symbols'] as List).cast<Map>())
        row['id']: row['compatible_roles'] as List?,
    };
    return [
      for (final role in _slots.keys.toList()..sort())
        {
          'role': role,
          'slots': _slots[role]!.toList()..sort(),
          'status': switch (roles[role]?['status']) {
            null => 'unconfigured',
            'resolved' when _conflicts.contains(role) => 'conflicting_slots',
            'resolved'
                when symbols[roles[role]?['contract_id']]?.contains(role) !=
                    true =>
              'incompatible',
            final status => status,
          },
        },
    ];
  }
}
