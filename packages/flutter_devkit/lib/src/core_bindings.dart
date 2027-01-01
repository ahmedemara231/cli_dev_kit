import 'package:analyzer/dart/element/element.dart';

import 'infrastructure.dart';
import 'project.dart';
import 'security.dart' show containsRecognizedCredential;

/// Resolves declared template variables against the project's public contracts.
final class CoreBindings {
  CoreBindings(this.project, this.config) : _bindings = _parse(config);

  final Project project;
  final Map<String, dynamic> config;
  final Map<String, List<_Binding>> _bindings;

  static final _identifier = RegExp(r'^[a-z][a-z0-9]*(?:_[a-z0-9]+)*$');

  /// Returns declared selectors only. Public symbol resolution happens on make.
  Map<String, Map<String, String>> declarationsFor(String generator) =>
      _declarations(_bindings[generator] ?? const []);

  /// Store only explicit selectors. Do not persist templates, resolved values
  /// or arbitrary configuration in the contract registry.
  static Map<String, Map<String, Map<String, String>>> snapshotBindings(
    Map<String, dynamic> config,
  ) {
    const invalid = FormatException('Invalid generator binding evidence.');
    try {
      final parsed = _parse(config);
      final result = <String, Map<String, Map<String, String>>>{};
      for (final name in parsed.keys.toList()..sort()) {
        final bindings = parsed[name]!
          ..sort((a, b) => a.variable.compareTo(b.variable));
        if (containsRecognizedCredential(name) ||
            bindings.any(
              (b) =>
                  containsRecognizedCredential(b.variable) ||
                  containsRecognizedCredential(b.role) ||
                  RegExp(r'[\x00-\x1f\x7f]').hasMatch(b.role),
            )) {
          throw invalid;
        }
        result[name] = _declarations(bindings);
      }
      return result;
    } on FormatException {
      throw invalid;
    }
  }

  static Map<String, Map<String, String>> _declarations(
    List<_Binding> bindings,
  ) => {
    for (final binding in bindings)
      binding.variable: {
        'role': binding.role,
        'select': switch (binding.select) {
          _Selection.symbol => 'symbol',
          _Selection.importUri => 'import_uri',
        },
      },
  };

  /// Reuses one fresh discovery report for all roles used by [generator].
  ///
  /// The caller's map is returned unchanged when there are no bindings. Bound
  /// variables cannot be supplied by the caller, even with the same value.
  Future<Map<String, String>> resolve(
    String generator,
    Map<String, String> variables,
  ) async {
    final bindings = _bindings[generator];
    if (bindings == null || bindings.isEmpty) return variables;
    for (final binding in bindings) {
      if (variables.containsKey(binding.variable)) {
        throw FormatException(
          'Generator "$generator" binds "${binding.variable}" to core role '
          '"${binding.role}". Remove the --var override.',
        );
      }
    }

    final report = await InfrastructureService(project, config).discover();
    final roles = _index(report['roles'], 'role');
    final symbols = _index(report['symbols'], 'id');
    final result = Map<String, String>.of(variables);
    final contracts = <String, _PublicContract>{};
    for (final binding in bindings) {
      final contract = contracts.putIfAbsent(
        binding.role,
        () => _contract(binding.role, roles[binding.role], symbols),
      );
      result[binding.variable] = switch (binding.select) {
        _Selection.symbol => contract.name,
        _Selection.importUri => contract.importUri,
      };
    }
    return result;
  }

  /// Check one public class using the same rules as [resolveClasses].
  Future<({String name, String importUri})> resolveClass(
    String role,
    Future<bool> Function(ClassElement) accepts,
  ) async => (await resolveClasses({role}, accepts))[role]!;

  /// Resolve one consistent set of widget roles with a single discovery.
  Future<Map<String, ({String name, String importUri})>> resolveClasses(
    Set<String> roles,
    Future<bool> Function(ClassElement) accepts,
  ) => resolveClassContracts({for (final role in roles) role: accepts});

  /// Require each selected role to satisfy its own consumer contract.
  Future<Map<String, ({String name, String importUri})>> resolveClassContracts(
    Map<String, Future<bool> Function(ClassElement)> checks,
  ) async {
    if (checks.isEmpty) return {};
    final report = await InfrastructureService(
      project,
      config,
    ).discoverForClassContracts(checks);
    final resolutions = _index(report['roles'], 'role');
    final symbols = _index(report['symbols'], 'id');
    final contracts = <String, _PublicContract>{};
    for (final role in checks.keys) {
      final resolution = resolutions[role];
      final contract = _contract(role, resolution, symbols);
      final compatible =
          symbols[resolution!['contract_id']]?['compatible_roles'];
      if (compatible is! List || !compatible.contains(role)) {
        throw FormatException(
          'Core role "$role" does not satisfy the requested class contract.',
        );
      }
      contracts[role] = contract;
    }
    return contracts;
  }

  _PublicContract _contract(
    String role,
    Map<String, Object?>? resolution,
    Map<String, Map<String, Object?>> symbols,
  ) {
    if (resolution == null) {
      throw FormatException(
        'Core role "$role" is not configured in infrastructure_roles.',
      );
    }
    final status = resolution['status'];
    if (status != 'resolved') {
      final remedy = switch (status) {
        'ambiguous' =>
          'Select the intended source or library_uri in infrastructure_roles.',
        'ambiguous_import' => 'The symbol has ambiguous public imports. Set library_uri to a verified export.',
        'incompatible' => 'Check the required methods, static fields or variable type against the public contract.',
        'not_importable' =>
          'Use a symbol exported by a public package library.',
        _ => 'Check the symbol selector and configured infrastructure roots.',
      };
      throw FormatException('Core role "$role" is $status. $remedy');
    }

    final symbol = symbols[resolution['contract_id']];
    final name = symbol?['name'];
    if (symbol == null ||
        symbol['visibility'] != 'public_declaration' ||
        name is! String ||
        name != resolution['symbol']) {
      throw FormatException('Core role "$role" has no matching public symbol.');
    }

    final imports = (symbol['import_uris'] as List<String>).toSet();
    final preferred = resolution['selected_import'];
    if (preferred is String && imports.contains(preferred)) {
      return (name: name, importUri: preferred);
    }
    if (imports.isEmpty) {
      throw FormatException(
        'Core role "$role" has no verified public import URI.',
      );
    }
    if (imports.length != 1) {
      final choices = imports.toList()..sort();
      throw FormatException(
        'Core role "$role" has ambiguous public imports. Set library_uri to '
        'a verified option from ${choices.join(', ')}.',
      );
    }
    return (name: name, importUri: imports.single);
  }

  static Map<String, Map<String, Object?>> _index(Object? rows, String field) {
    return {
      for (final row in (rows as List).cast<Map<String, Object?>>())
        row[field] as String: row,
    };
  }

  static Map<String, List<_Binding>> _parse(Map<String, dynamic> config) {
    const key = 'generator_role_bindings';
    if (!config.containsKey(key)) return {};
    final raw = config[key];
    if (raw is! Map) {
      throw const FormatException('generator_role_bindings must be a mapping.');
    }
    final parsed = <String, List<_Binding>>{};
    for (final entry in raw.entries) {
      final generator = entry.key;
      final bindings = entry.value;
      if (generator is! String ||
          !_identifier.hasMatch(generator) ||
          generator == 'list' ||
          bindings is! Map) {
        throw const FormatException(
          'Each generator_role_bindings entry needs a generator identifier and '
          'a variable mapping.',
        );
      }
      parsed[generator] = [
        for (final entry in bindings.entries)
          _parseBinding(generator, entry.key, entry.value),
      ];
    }
    return parsed;
  }

  static _Binding _parseBinding(
    String generator,
    Object? variable,
    Object? spec,
  ) {
    if (variable is! String || !_identifier.hasMatch(variable)) {
      throw FormatException(
        'Generator "$generator" bindings need lower_snake_case variables.',
      );
    }
    if (spec is! Map ||
        spec.length != 2 ||
        !spec.containsKey('role') ||
        !spec.containsKey('select')) {
      throw FormatException(
        'Generator "$generator" variable "$variable" needs exactly role and select.',
      );
    }
    final role = spec['role'];
    if (role is! String || role.isEmpty || role.trim() != role) {
      throw FormatException(
        'Generator "$generator" variable "$variable" needs an infrastructure role name.',
      );
    }
    final select = switch (spec['select']) {
      'symbol' => _Selection.symbol,
      'import_uri' => _Selection.importUri,
      _ => throw FormatException(
        'Generator "$generator" variable "$variable" select must be symbol or import_uri.',
      ),
    };
    return (variable: variable, role: role, select: select);
  }
}

enum _Selection { symbol, importUri }

typedef _Binding = ({String variable, String role, _Selection select});
typedef _PublicContract = ({String name, String importUri});
