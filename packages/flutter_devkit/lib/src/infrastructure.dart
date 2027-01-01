import 'dart:io';

import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/diagnostic/diagnostic.dart';
import 'package:path/path.dart' as p;

import 'core_usage.dart';
import 'project.dart';
import 'role_methods.dart';
import 'security.dart' show containsRecognizedCredential;

/// Resolves declaration signatures from the project's configured core roots.
final class InfrastructureService {
  InfrastructureService(this.project, this.config);

  final Project project;
  final Map<String, dynamic> config;

  Future<Map<String, Object?>> discover() => _discover();

  /// Evaluate the class constraint for a single role.
  Future<Map<String, Object?>> discoverForClass(
    String role,
    Future<bool> Function(ClassElement) accepts,
  ) => discoverForClasses({role}, accepts);

  /// Evaluate a consumer-specific class constraint within the resolution
  /// session. Suitability never filters candidates or resolves ambiguity.
  Future<Map<String, Object?>> discoverForClasses(
    Set<String> roles,
    Future<bool> Function(ClassElement) accepts,
  ) => discoverForClassContracts({for (final role in roles) role: accepts});

  /// Check different consumer contracts in the same analysis session.
  Future<Map<String, Object?>> discoverForClassContracts(
    Map<String, Future<bool> Function(ClassElement)> checks,
  ) => _discover(classChecks: checks);

  /// Resolves the exact requested Dart paths in the configured roots.
  Future<Map<String, Object?>> discoverFiles(Set<String> paths) =>
      _discover(requestedPaths: paths);

  /// Analyze references only for an explicit lookup. Ordinary discovery and
  /// snapshot creation keep their existing scope, cost and output schema.
  Future<Map<String, Object?>> discoverUsage(String query) =>
      _discover(usageQuery: query);

  Future<Map<String, Object?>> _discover({
    Set<String>? requestedPaths,
    String? usageQuery,
    Map<String, Future<bool> Function(ClassElement)> classChecks = const {},
  }) async {
    final usageTargets = <Element>[];
    final usageUnits = <String, ResolvedUnitResult>{};
    var usages = const <Map<String, Object?>>[];
    final selectors = requestedPaths == null
        ? _roleSelectors(config['infrastructure_roles'])
        : const <_RoleSelector>[];
    final checkedRoles = <String, List<String>>{};
    for (final selector in selectors) {
      if (classChecks.containsKey(selector.role)) {
        (checkedRoles[selector.symbol] ??= []).add(selector.role);
      }
    }
    final roots = stringList(
      config['infrastructure_roots'],
      'infrastructure_roots',
    ).toSet().toList()..sort();
    final findings = <Map<String, Object?>>[];
    final files = requestedPaths == null
        ? _configuredFiles(roots, findings)
        : _requestedFiles(roots, requestedPaths, findings);

    final symbols = <Map<String, Object?>>[];
    final libraryUnits = <Map<String, Object?>>[];
    final conditionalDirectives = <Map<String, Object?>>[];
    if (files.isNotEmpty) {
      final barrels = <String>{
        if (requestedPaths == null)
          for (final directory
              in files.map(_packageLib).whereType<String>().toSet())
            ..._dartFiles(Directory(directory), recursive: false)
        else
          for (final file in files)
            if (p.dirname(file) == _packageLib(file)) file,
      };
      final collection = AnalysisContextCollection(
        includedPaths: [
          ...{...files, ...barrels},
        ]..sort(),
      );
      try {
        final resolved = <String, ResolvedUnitResult>{};
        final candidates = {...files, ...barrels}.toList()..sort();
        for (final file in candidates) {
          final source = _relative(file);
          final session = collection.contextFor(file).currentSession;
          late final String location;
          try {
            location = project.resolve(source);
          } on FormatException {
            if (requestedPaths == null) rethrow;
            findings.add({'source': source, 'status': 'unsafe_source'});
            continue;
          } on FileSystemException {
            if (requestedPaths == null) rethrow;
            findings.add({'source': source, 'status': 'unresolved'});
            continue;
          }
          final parsed = session.getParsedUnit(location);
          if (parsed is! ParsedUnitResult) {
            findings.add({'source': source, 'status': 'unresolved'});
            continue;
          }
          if (!_localFileDirectives(file, parsed.unit)) {
            findings.add({
              'source': source,
              'status': 'out_of_scope_directive',
            });
            continue;
          }
          if (files.contains(file) &&
              !parsed.diagnostics.any(
                (error) => error.severity == Severity.error,
              )) {
            conditionalDirectives.addAll(
              _conditionalDirectives(file, source, parsed),
            );
          }
          final unit = await session.getResolvedUnit(file);
          if (unit is! ResolvedUnitResult || !unit.exists) {
            findings.add({'source': source, 'status': 'unresolved'});
            continue;
          }
          final errors = unit.diagnostics.where(
            (error) => error.severity == Severity.error,
          );
          if (errors.isNotEmpty) {
            final codes =
                errors
                    .map((error) => error.diagnosticCode.lowerCaseName)
                    .toSet()
                    .toList()
                  ..sort();
            findings.add({
              'source': source,
              'status': 'analysis_errors',
              'codes': codes,
            });
            continue;
          }
          resolved[file] = unit;
        }
        // A unit can resolve while another part of its library fails. Keep
        // the clean declarations for inspection but never recommend an import
        // through a declaring or exporting library with a known failed unit.
        final failed = candidates.toSet()..removeAll(resolved.keys);
        bool hasFailedUnit(LibraryElement library) =>
            failed.isNotEmpty &&
            library.fragments.any(
              (part) => failed.contains(part.source.fullName),
            );

        final publicLibraries = [
          for (final barrel in barrels)
            if (resolved[barrel] case final unit? when unit.isLibrary)
              if (_publicPackageLibrary(unit.libraryElement) &&
                  !hasFailedUnit(unit.libraryElement))
                unit.libraryElement,
        ];
        for (final file in files.toList()..sort()) {
          final unit = resolved[file];
          if (unit == null) continue;
          final ownLibrary = unit.libraryElement;
          final librarySource = ownLibrary.firstFragment.source.fullName;
          if (!p.isWithin(project.path, librarySource)) {
            findings.add({
              'source': _relative(file),
              'status': 'out_of_scope_library',
            });
            continue;
          }
          if (usageQuery != null) usageUnits[_relative(file)] = unit;
          final imports =
              unit.libraryFragment.importedLibraries
                  .map(_dependencyLibraryId)
                  .whereType<String>()
                  .toSet()
                  .toList()
                ..sort();
          final publicImports = imports
              .where((id) => !id.startsWith('project:'))
              .toList();
          final libraries = {
            if (!hasFailedUnit(ownLibrary)) ...[
              ...publicLibraries,
              if (_publicPackageLibrary(ownLibrary)) ownLibrary,
            ],
          };
          final libraryUri = ownLibrary.uri.scheme == 'package'
              ? ownLibrary.uri.toString()
              : 'project:${_relative(librarySource)}';
          final unitEvidence = {
            'library_uri': libraryUri,
            'source': _relative(file),
            'library_dependencies': imports,
          };
          final exports =
              unit.libraryFragment.libraryExports
                  .map((directive) => directive.exportedLibrary)
                  .whereType<LibraryElement>()
                  .map(_dependencyLibraryId)
                  .whereType<String>()
                  .toSet()
                  .toList()
                ..sort();
          libraryUnits.add({...unitEvidence, 'library_exports': exports});
          for (final declaration in _declarations(unit.libraryFragment)) {
            if (!declaration.isPublic ||
                declaration.lookupName == null ||
                declaration.firstFragment.libraryFragment?.source.fullName !=
                    file) {
              continue;
            }
            final uris = <String>{
              for (final candidate in libraries)
                if (_exports(candidate, declaration)) candidate.uri.toString(),
            }.toList()..sort();
            final id = '$libraryUri#${declaration.lookupName}';
            final signature = _signature(declaration);
            if (usageQuery != null &&
                (usageQuery == id || usageQuery == signature['name'])) {
              usageTargets.add(declaration);
            }
            final roles = checkedRoles[signature['name']];
            final compatible = [
              if (roles != null && declaration is ClassElement)
                for (final role in roles)
                  if (await classChecks[role]!(declaration)) role,
            ];
            symbols.add({
              ...signature,
              if (roles != null) ...{
                'class_compatible': compatible.length == roles.length,
                'compatible_roles': compatible,
              },
              'id': id,
              ...unitEvidence,
              'library_dependencies': publicImports,
              'package': ownLibrary.uri.scheme == 'package'
                  ? ownLibrary.uri.pathSegments.first
                  : null,
              'line': unit.lineInfo
                  .getLocation(declaration.firstFragment.offset)
                  .lineNumber,
              'import_uris': uris,
              'visibility': 'public_declaration',
              'protected': true,
            });
          }
        }
        if (usageTargets.length == 1) {
          usages = resolvedUsages(usageTargets.single, usageUnits);
        }
      } finally {
        await collection.dispose();
      }
    }

    symbols.sort((a, b) => (a['id'] as String).compareTo(b['id'] as String));
    return {
      'roots': roots,
      'symbols': symbols,
      if (usageQuery != null) 'usages': usages,
      'library_units': libraryUnits,
      'conditional_directives': conditionalDirectives,
      'roles': [
        for (final selector in selectors) _matchRole(selector, symbols),
      ],
      'findings': findings,
      'limitations': [
        if (requestedPaths == null)
          'Only declarations in configured local roots are indexed.'
        else ...[
          'Indexed evidence comes from the requested Dart files. Resolution can load their dependencies.',
          'Import URI evidence comes from selected files. Project-wide role resolution requires full discovery.',
        ],
        'Analysis uses the active Dart SDK and the existing project package configuration.',
        'Internal libraries require a verified export through a top-level lib Dart file.',
        'Inventory covers declared members and import dependencies. Role signatures check explicitly declared methods, static fields and top-level variables using exact analyzer type text. Inheritance, assignability and behavior require separate verification.',
      ],
    };
  }

  Set<String> _configuredFiles(
    List<String> roots,
    List<Map<String, Object?>> findings,
  ) {
    final files = <String>{};
    for (final root in roots) {
      final directory = Directory(project.resolve(root));
      if (directory.existsSync()) {
        files.addAll(_dartFiles(directory));
      } else {
        findings.add({'source': root, 'status': 'missing_root'});
      }
    }
    return files;
  }

  Set<String> _requestedFiles(
    List<String> roots,
    Set<String> requestedPaths,
    List<Map<String, Object?>> findings,
  ) {
    final files = <String>{};
    for (final source in requestedPaths.toList()..sort()) {
      try {
        validateRelativePath(source);
      } on FormatException {
        findings.add({'status': 'invalid_source'});
        continue;
      }
      if (!source.endsWith('.dart') ||
          !roots.any((root) => source.startsWith('$root/'))) {
        findings.add({'status': 'out_of_scope_source'});
        continue;
      }
      try {
        final file = project.resolve(source);
        final type = FileSystemEntity.typeSync(file, followLinks: false);
        if (type == FileSystemEntityType.file) {
          files.add(file);
        } else {
          findings.add({
            'source': source,
            'status': type == FileSystemEntityType.notFound
                ? 'missing_source'
                : 'unsafe_source',
          });
        }
      } on FormatException {
        findings.add({'source': source, 'status': 'unsafe_source'});
      } on FileSystemException {
        findings.add({'source': source, 'status': 'unresolved'});
      }
    }
    return files;
  }

  String? _dependencyLibraryId(LibraryElement library) {
    final uri = library.uri;
    if (uri.scheme == 'package' || uri.scheme == 'dart') return uri.toString();
    final source = library.firstFragment.source.fullName;
    return p.isWithin(project.path, source)
        ? 'project:${_relative(source)}'
        : null;
  }

  Iterable<Map<String, Object?>> _conditionalDirectives(
    String file,
    String source,
    ParsedUnitResult parsed,
  ) sync* {
    for (final directive
        in parsed.unit.directives.whereType<NamespaceDirective>()) {
      if (directive.configurations.isEmpty) continue;
      yield {
        'source': source,
        'line': parsed.lineInfo.getLocation(directive.offset).lineNumber,
        'kind': directive is ImportDirective ? 'import' : 'export',
        'default_target': _directiveTarget(file, directive.uri.stringValue),
        'alternatives': [
          for (final configuration in directive.configurations)
            {
              'condition': configuration.name.tokens
                  .map((token) => token.lexeme)
                  .join(),
              'target': _directiveTarget(file, configuration.uri.stringValue),
              'has_comparison': configuration.equalToken != null,
            },
        ],
        'evidence': 'declared',
      };
    }
  }

  String? _directiveTarget(String file, String? value) {
    if (value == null) return null;
    final uri = Uri.tryParse(value);
    if (uri == null || uri.hasAuthority || uri.hasQuery || uri.hasFragment) {
      return null;
    }
    if (uri.scheme == 'package' || uri.scheme == 'dart') {
      if (uri.path.isEmpty ||
          uri.path.startsWith('/') ||
          uri.pathSegments.any((part) => part == '..' || part == '.')) {
        return null;
      }
      return uri.toString();
    }
    if (uri.hasScheme) return null;
    try {
      final relative = uri.toFilePath(windows: Platform.isWindows);
      if (p.isAbsolute(relative)) return null;
      final path = p.normalize(p.join(p.dirname(file), relative));
      if (!p.isWithin(project.path, path)) return null;
      final scoped = _relative(path);
      project.resolve(scoped);
      return 'project:$scoped';
    } on FormatException {
      return null;
    } on UnsupportedError {
      return null;
    }
  }

  bool _localFileDirectives(String file, CompilationUnit unit) {
    for (final directive in unit.directives) {
      final literals = [
        if (directive is UriBasedDirective) directive.uri,
        if (directive is NamespaceDirective)
          for (final configuration in directive.configurations)
            configuration.uri,
        if (directive is PartOfDirective && directive.uri != null)
          directive.uri!,
      ];
      for (final literal in literals) {
        final value = literal.stringValue;
        if (value != null && _directiveTarget(file, value) == null) {
          return false;
        }
      }
    }
    return true;
  }

  Iterable<String> _dartFiles(
    Directory directory, {
    bool recursive = true,
  }) sync* {
    for (final entity in directory.listSync(followLinks: false)) {
      if (entity is File && p.extension(entity.path) == '.dart') {
        yield entity.path;
      } else if (recursive &&
          entity is Directory &&
          !p.basename(entity.path).startsWith('.') &&
          p.basename(entity.path) != 'build') {
        yield* _dartFiles(entity);
      }
    }
  }

  String? _packageLib(String file) {
    var directory = p.dirname(file);
    while (directory == project.path || p.isWithin(project.path, directory)) {
      final lib = p.join(directory, 'lib');
      final pubspec = p.join(directory, 'pubspec.yaml');
      if (p.isWithin(lib, file) &&
          FileSystemEntity.typeSync(pubspec, followLinks: false) ==
              FileSystemEntityType.file) {
        return lib;
      }
      if (directory == project.path) break;
      directory = p.dirname(directory);
    }
    return null;
  }

  String _relative(String file) =>
      p.split(p.relative(file, from: project.path)).join('/');
}

bool _publicPackageLibrary(LibraryElement library) =>
    library.uri.scheme == 'package' &&
    library.uri.pathSegments.length >= 2 &&
    library.uri.pathSegments[1] != 'src';

bool _exports(LibraryElement library, Element declaration) {
  final key = declaration.lookupName;
  if (key == null) return false;
  final target = library.exportNamespace.get2(key)?.baseElement;
  if (target == declaration.baseElement) return true;
  return declaration is PropertyInducingElement &&
      target != null &&
      target == declaration.getter?.baseElement;
}

Iterable<Element> _declarations(LibraryFragment unit) => [
  for (final declaration in [
    ...unit.classes,
    ...unit.enums,
    ...unit.mixins,
    ...unit.extensions,
    ...unit.extensionTypes,
    ...unit.functions,
    ...unit.topLevelVariables.where((item) => item.element.isOriginDeclaration),
    ...unit.getters.where((item) => !item.element.variable.isOriginDeclaration),
    ...unit.setters.where((item) => !item.element.variable.isOriginDeclaration),
    ...unit.typeAliases,
  ])
    declaration.element,
];

Map<String, Object?> _signature(Element element) => {
  'name': element.displayName.isEmpty ? element.name : element.displayName,
  'kind': element.kind.name.toLowerCase(),
  'documented': element.documentationComment != null,
  if (element is TypeParameterizedElement)
    'type_parameters': [
      for (final parameter in element.typeParameters)
        {
          'name': parameter.name,
          if (parameter.bound case final bound?)
            'bound': bound.getDisplayString(),
        },
    ],
  if (element is ExecutableElement) ...{
    'return_type': element.returnType.getDisplayString(),
    if (element.returnType.alias case final alias?)
      'return_type_alias': alias.element.name,
    'parameters': [
      for (final parameter in element.formalParameters)
        {
          'name': parameter.name,
          'type': parameter.type.getDisplayString(),
          if (parameter.type.alias case final alias?)
            'type_alias': alias.element.name,
          'named': parameter.isNamed,
          'required': parameter.isRequired,
          'has_default': parameter.hasDefaultValue,
        },
    ],
    'static': element.isStatic,
  },
  if (element is VariableElement) ...{
    'type': element.type.getDisplayString(),
    if (element.type.alias case final alias?) 'type_alias': alias.element.name,
    'static': element.isStatic,
    'writable': !element.isFinal && !element.isConst,
  },
  if (element is TypeAliasElement)
    'type': element.aliasedType.getDisplayString(),
  if (element is InterfaceElement) ...{
    if (element.supertype case final supertype?)
      'supertype': supertype.getDisplayString(),
    'interfaces': [
      for (final interface in element.interfaces) interface.getDisplayString(),
    ],
    'mixins': [for (final mixin in element.mixins) mixin.getDisplayString()],
    'constructors': _publicSignatures(element.constructors),
  },
  if (element is InstanceElement) ...{
    'methods': _publicSignatures(element.methods),
    'fields': _publicSignatures(
      element.fields.where((field) => !field.isOriginGetterSetter),
    ),
    'getters': _publicSignatures(
      element.getters.where((getter) => getter.variable.isOriginGetterSetter),
    ),
    'setters': _publicSignatures(
      element.setters.where((setter) => setter.variable.isOriginGetterSetter),
    ),
  },
};

List<Map<String, Object?>> _publicSignatures(Iterable<Element> members) {
  final sorted = members.where((member) => member.isPublic).toList()
    ..sort((a, b) => (a.lookupName ?? '').compareTo(b.lookupName ?? ''));
  return sorted.map(_signature).toList();
}

typedef _RoleSelector = ({
  String role,
  String symbol,
  String? libraryUri,
  String? source,
  RoleRequirements requirements,
});

/// Validate declarative roles without reading project files or expanding roots.
/// Profile sources are filters over a later project-controlled discovery.
Map<String, Map<String, dynamic>> normalizeProfileRoles(Object? raw) {
  const invalid = FormatException('Invalid profile infrastructure role.');
  if (raw is! Map) throw invalid;
  final roles = <String, Map<String, dynamic>>{};
  try {
    for (final selector in _roleSelectors(raw)) {
      final uri = selector.libraryUri;
      if (selector.role.trim() != selector.role ||
          selector.symbol.trim() != selector.symbol ||
          selector.symbol.startsWith('_') ||
          [selector.role, selector.symbol, ?uri, ?selector.source].any(
            (value) =>
                RegExp(r'[\x00-\x1f\x7f]').hasMatch(value) ||
                containsRecognizedCredential(value),
          )) {
        throw invalid;
      }
      if (uri != null) {
        final parsed = Uri.tryParse(uri);
        if (parsed == null ||
            !const {'package', 'project'}.contains(parsed.scheme) ||
            parsed.hasAuthority ||
            parsed.hasQuery ||
            parsed.hasFragment ||
            !uri.endsWith('.dart')) {
          throw invalid;
        }
        validateRelativePath(
          Uri.decodeComponent(uri.substring(uri.indexOf(':') + 1)),
        );
      }
      roles[selector.role] = {
        'symbol': selector.symbol,
        if (uri != null) 'library_uri': uri,
        if (selector.source != null) 'source': selector.source,
        ...selector.requirements.evidence,
      };
    }
  } on FormatException {
    throw invalid;
  } on ArgumentError {
    throw invalid;
  }
  return roles;
}

List<_RoleSelector> _roleSelectors(Object? raw) {
  if (raw == null) return [];
  if (raw is! Map) {
    throw const FormatException('infrastructure_roles must be an object.');
  }
  final selectors = <_RoleSelector>[];
  for (final entry in raw.entries) {
    final role = entry.key;
    final value = entry.value;
    if (role is! String ||
        role.trim().isEmpty ||
        value is! Map ||
        value['symbol'] is! String ||
        (value['symbol'] as String).trim().isEmpty ||
        (value.containsKey('library_uri') &&
            (value['library_uri'] is! String ||
                (value['library_uri'] as String).trim().isEmpty))) {
      throw const FormatException(
        'Each infrastructure role requires a symbol and may specify a library_uri.',
      );
    }
    if (value.keys.any(
      (key) => !const {
        'symbol',
        'library_uri',
        'source',
        'required_methods',
        'required_static_fields',
        'required_variable_type',
      }.contains(key),
    )) {
      throw FormatException('Unsupported infrastructure role field: $role.');
    }
    final source = value['source'];
    if (value.containsKey('source')) {
      const invalid = FormatException(
        'Role source must be a safe project-relative Dart file.',
      );
      if (source is! String || !source.endsWith('.dart')) throw invalid;
      try {
        validateRelativePath(source);
      } on FormatException {
        throw invalid;
      }
    }
    selectors.add((
      role: role,
      source: source as String?,
      requirements: RoleRequirements(value),
      symbol: value['symbol'] as String,
      libraryUri: value['library_uri'] as String?,
    ));
  }
  return selectors..sort((a, b) => a.role.compareTo(b.role));
}

Map<String, Object?> _matchRole(
  _RoleSelector selector,
  List<Map<String, Object?>> symbols,
) {
  final matches = symbols.where((symbol) {
    final imports = symbol['import_uris'] as List<String>;
    return symbol['name'] == selector.symbol &&
        (selector.source == null || symbol['source'] == selector.source) &&
        (selector.libraryUri == null ||
            symbol['library_uri'] == selector.libraryUri ||
            imports.contains(selector.libraryUri));
  }).toList();
  final (status: suitability, :issues) = selector.requirements.assess(matches);
  // A unique declaration can still have several legal public imports.
  // Never choose one by directory traversal or lexical order.
  final imports = suitability == 'resolved'
      ? matches.single['import_uris'] as List<String>
      : const <String>[];
  final multiple = imports.length > 1;
  final selected = selector.libraryUri;
  final status = multiple && !imports.contains(selected)
      ? 'ambiguous_import'
      : suitability;
  return {
    'role': selector.role,
    if (multiple) 'import_candidates': imports,
    if (multiple && status == 'resolved') 'selected_import': selected,
    'symbol': selector.symbol,
    ...selector.requirements.evidence,
    ...issues,
    'status': status,
    'candidates': [for (final candidate in matches) candidate['id']],
    if (status == 'resolved') 'contract_id': matches.single['id'],
  };
}
