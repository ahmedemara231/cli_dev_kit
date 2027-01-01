import 'dart:convert';
import 'dart:io';

import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/diagnostic/diagnostic.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import 'project.dart';

const _maxSourceBytes = 512 * 1024;
const _maxEvidence = 128;
const _maxReportedKeyLength = 256;

/// Validates exact file selectors without discovering or scanning other files.
List<String> localizationUsageScope(List<String> paths) {
  const maxPaths = 32;
  if (paths.isEmpty || paths.length > maxPaths) {
    throw const FormatException('Supply between 1 and 32 Dart file paths.');
  }
  for (final path in paths) {
    validateRelativePath(path);
    if (!path.endsWith('.dart')) {
      throw const FormatException('Localization usage requires Dart files.');
    }
  }
  if (paths.map((path) => path.toLowerCase()).toSet().length != paths.length) {
    throw const FormatException('Supply distinct Dart file paths.');
  }
  return paths.toList()..sort();
}

/// Finds review candidates at resolved Flutter string parameters.
Future<Map<String, Object?>> inspectHardcodedFlutterStrings(
  Project project,
  List<String> paths,
) async {
  final scope = localizationUsageScope(paths);
  final gaps = <Map<String, Object?>>[];
  final candidates = <Map<String, Object?>>[];
  var count = 0;
  final sources = [
    for (final path in scope)
      if (_readSource(project, path, gaps) case final source?) source,
  ];
  if (sources.isNotEmpty) {
    final collection = AnalysisContextCollection(
      includedPaths: sources.map((source) => source.absolute).toList(),
    );
    try {
      for (final source in sources) {
        final unit = await _resolve(
          collection,
          project,
          source,
          gaps,
          allowAnalysisErrors: true,
        );
        if (unit == null) continue;
        unit.unit.accept(
          _HardcodedFlutterVisitor((widget, argument, literal) {
            count++;
            if (candidates.length == _maxEvidence) return;
            final location = unit.lineInfo.getLocation(literal.offset);
            candidates.add({
              'path': source.relative,
              'line': location.lineNumber,
              'column': location.columnNumber,
              'widget': widget,
              'argument': argument,
            });
          }),
        );
      }
    } finally {
      await collection.dispose();
    }
  }

  return {
    'status': count > 0 || gaps.isNotEmpty ? 'review_required' : 'passed',
    'scope': scope,
    'candidate_count': count,
    'candidates': candidates,
    'gaps': gaps,
    if (count > candidates.length)
      'candidates_omitted': count - candidates.length,
  };
}

/// Captures the literal at an exact reported location and hashes its source.
Future<
  ({String sourceSha256, List<({String text, String? placeholder})> parts})
>
captureFlutterLiteral(
  Project project,
  String path,
  int line,
  int column,
) async {
  localizationUsageScope([path]);
  if (line < 1 || column < 1) {
    throw const FormatException('Use a positive Dart line and column.');
  }
  const unresolved = FormatException(
    'The selected Dart source must resolve without analysis errors.',
  );
  final gaps = <Map<String, Object?>>[];
  final source = _readSource(project, path, gaps);
  if (source == null) throw unresolved;
  final collection = AnalysisContextCollection(
    includedPaths: [source.absolute],
  );
  try {
    final unit = await _resolve(collection, project, source, gaps);
    if (unit == null) throw unresolved;
    final matches = <StringLiteral>[];
    unit.unit.accept(
      _HardcodedFlutterVisitor((_, _, literal) {
        final location = unit.lineInfo.getLocation(literal.offset);
        if (location.lineNumber == line && location.columnNumber == column) {
          matches.add(literal);
        }
      }),
    );
    if (matches.length != 1) {
      throw const FormatException(
        'Select the exact start of one supported Flutter string literal.',
      );
    }
    final parts = <({String text, String? placeholder})>[];
    _literalParts(matches.single, parts);
    return (sourceSha256: source.sha256, parts: parts);
  } finally {
    await collection.dispose();
  }
}

void _literalParts(
  StringLiteral literal,
  List<({String text, String? placeholder})> parts,
) {
  void addText(String text) {
    if (text.isNotEmpty) parts.add((text: text, placeholder: null));
  }

  switch (literal) {
    case SimpleStringLiteral(:final value):
      addText(value);
    case AdjacentStrings(:final strings):
      for (final string in strings) {
        _literalParts(string, parts);
      }
    case StringInterpolation(:final elements):
      for (final element in elements) {
        switch (element) {
          case InterpolationString(:final value):
            addText(value);
          case InterpolationExpression(:final expression):
            if (expression case SimpleIdentifier(:final name, :final staticType)
                when staticType != null &&
                    staticType.isDartCoreString &&
                    staticType.nullabilitySuffix == NullabilitySuffix.none) {
              parts.add((text: '', placeholder: name));
            } else {
              throw const FormatException(
                'Extraction supports only non-nullable String identifiers in interpolation.',
              );
            }
        }
      }
  }
}

Future<Map<String, Object?>> inspectLocalizationUsage(
  Project project, {
  required List<String> scope,
  required String entrypoint,
  required String className,
  required Set<String> messageKeys,
}) async {
  final gaps = <Map<String, Object?>>[];
  final references = <String, ({String path, int line})>{};
  final generated = <String, Object?>{
    'path': entrypoint,
    'class': className,
    'status': 'unresolved',
  };

  Map<String, Object?> report() {
    final used = references.keys.toList()..sort();
    final candidates = gaps.isEmpty
        ? (messageKeys.difference(references.keys.toSet()).toList()..sort())
        : const <String>[];
    final reportedUsed = _reportedKeys(used);
    final reportedCandidates = _reportedKeys(candidates);
    return {
      'status': gaps.isEmpty ? 'passed' : 'review_required',
      'generated': generated,
      'used_count': used.length,
      'used_keys': reportedUsed,
      'references': [
        for (final key in reportedUsed)
          {
            'key': key,
            'path': references[key]!.path,
            'line': references[key]!.line,
          },
      ],
      'unused_candidate_count': gaps.isEmpty ? candidates.length : null,
      'unused_candidates': reportedCandidates,
      if (candidates.length > reportedCandidates.length)
        'unused_candidates_omitted':
            candidates.length - reportedCandidates.length,
      if (used.length > reportedUsed.length)
        'used_keys_omitted': used.length - reportedUsed.length,
      'gaps': gaps,
    };
  }

  final entry = _readSource(project, entrypoint, gaps);
  if (entry == null) return report();
  final selections = <_Source>[];
  for (final path in scope) {
    if (path.toLowerCase() == entrypoint.toLowerCase()) {
      gaps.add({'kind': 'generated_source_excluded', 'path': path});
    } else if (_readSource(project, path, gaps) case final source?) {
      if (_generatedSibling(entrypoint, source)) {
        gaps.add({'kind': 'generated_source_excluded', 'path': path});
      } else {
        selections.add(source);
      }
    }
  }

  final collection = AnalysisContextCollection(
    includedPaths: [entry.absolute, ...selections.map((file) => file.absolute)],
  );
  try {
    final unit = await _resolve(collection, project, entry, gaps);
    if (unit == null) return report();
    final classes = unit.libraryFragment.classes.where(
      (fragment) =>
          fragment.element.name == className && fragment.element.isAbstract,
    );
    if (!unit.isLibrary || classes.length != 1) {
      gaps.add({
        'kind': 'configured_accessor_class_unavailable',
        'path': entrypoint,
      });
      return report();
    }
    final accessorClass = classes.single.element;
    final accessors = {
      for (final member in [...accessorClass.getters, ...accessorClass.methods])
        if (!member.isStatic &&
            member.isAbstract &&
            member.returnType.isDartCoreString)
          member.displayName: member,
    };
    final missing = messageKeys.difference(accessors.keys.toSet()).toList()
      ..sort();
    final unexpected =
        accessors.keys.where((key) => !messageKeys.contains(key)).toList()
          ..sort();
    if (missing.isNotEmpty || unexpected.isNotEmpty) {
      gaps.add({
        'kind': 'generated_accessors_do_not_match_template',
        'path': entrypoint,
        'missing_count': missing.length,
        'missing_keys': _reportedKeys(missing),
        'unexpected_count': unexpected.length,
        'unexpected_keys': _reportedKeys(unexpected),
      });
      return report();
    }
    generated.addAll({'status': 'matched', 'accessor_count': accessors.length});

    for (final selection in selections) {
      final unit = await _resolve(collection, project, selection, gaps);
      if (unit == null) continue;
      final visitor = _UsageVisitor(accessors);
      unit.unit.accept(visitor);
      for (final MapEntry(key: key, value: offset)
          in visitor.references.entries) {
        references.putIfAbsent(
          key,
          () => (
            path: selection.relative,
            line: unit.lineInfo.getLocation(offset).lineNumber,
          ),
        );
      }
      if (visitor.unresolved) {
        gaps.add({
          'kind': 'unresolved_accessor_usage',
          'path': selection.relative,
        });
      }
    }
    return report();
  } finally {
    await collection.dispose();
  }
}

List<String> _reportedKeys(Iterable<String> keys) => keys
    .where((key) => key.length <= _maxReportedKeyLength)
    .take(_maxEvidence)
    .toList();

typedef _Source = ({
  String absolute,
  String relative,
  String text,
  String sha256,
});

bool _generatedSibling(String entrypoint, _Source source) =>
    p.posix.dirname(source.relative) == p.posix.dirname(entrypoint) &&
    p.posix
        .basename(source.relative)
        .startsWith('${p.posix.basenameWithoutExtension(entrypoint)}_') &&
    source.text.contains('// ignore_for_file: type=lint');

_Source? _readSource(
  Project project,
  String relative,
  List<Map<String, Object?>> gaps,
) {
  String reason;
  try {
    final absolute = project.resolve(relative);
    final type = FileSystemEntity.typeSync(absolute, followLinks: false);
    if (type == FileSystemEntityType.file) {
      final input = File(absolute).openSync();
      try {
        final bytes = input.readSync(_maxSourceBytes + 1);
        if (bytes.length <= _maxSourceBytes) {
          return (
            absolute: absolute,
            relative: relative,
            text: utf8.decode(bytes),
            sha256: sha256.convert(bytes).toString(),
          );
        }
        reason = 'dart_source_limit';
      } finally {
        input.closeSync();
      }
    } else {
      reason = type == FileSystemEntityType.notFound
          ? 'dart_source_missing'
          : 'dart_source_not_regular';
    }
  } on FormatException {
    reason = 'dart_source_unsafe_or_invalid';
  } on FileSystemException {
    reason = 'dart_source_unreadable';
  }
  gaps.add({'kind': reason, 'path': relative});
  return null;
}

Future<ResolvedUnitResult?> _resolve(
  AnalysisContextCollection collection,
  Project project,
  _Source source,
  List<Map<String, Object?>> gaps, {
  bool allowAnalysisErrors = false,
}) async {
  final session = collection.contexts
      .where((context) => context.contextRoot.isAnalyzed(source.absolute))
      .firstOrNull
      ?.currentSession;
  if (session == null) {
    gaps.add({
      'kind': 'dart_analysis_context_unavailable',
      'path': source.relative,
    });
    return null;
  }
  final parsed = session.getParsedUnit(source.absolute);
  if (parsed is ParsedUnitResult && parsed.content == source.text) {
    for (final directive in parsed.unit.directives) {
      final uri = switch (directive) {
        UriBasedDirective(:final uri) => uri,
        PartOfDirective(:final uri) => uri,
        _ => null,
      };
      if (uri != null && !_allowsDirective(project, source, uri.stringValue) ||
          directive is NamespaceDirective &&
              directive.configurations.any(
                (variant) =>
                    !_allowsDirective(project, source, variant.uri.stringValue),
              )) {
        gaps.add({
          'kind': 'dart_directive_outside_supported_scope',
          'path': source.relative,
        });
        return null;
      }
    }
    final result = await session.getResolvedUnit(source.absolute);
    if (result is ResolvedUnitResult &&
        result.exists &&
        result.content == source.text) {
      final errors =
          result.diagnostics
              .where((diagnostic) => diagnostic.severity == Severity.error)
              .map((diagnostic) => diagnostic.diagnosticCode.lowerCaseName)
              .toSet()
              .toList()
            ..sort();
      if (errors.isEmpty) return result;
      gaps.add({
        'kind': 'dart_analysis_errors',
        'path': source.relative,
        'codes': errors.take(_maxEvidence).toList(),
      });
      return allowAnalysisErrors ? result : null;
    }
  }
  gaps.add({'kind': 'dart_source_unresolved', 'path': source.relative});
  return null;
}

bool _allowsDirective(Project project, _Source source, String? value) {
  if (value == null) return false;
  final uri = Uri.tryParse(value);
  if (uri == null || uri.hasAuthority || uri.hasQuery || uri.hasFragment) {
    return false;
  }
  if (uri.scheme == 'package' || uri.scheme == 'dart') {
    return uri.path.isNotEmpty &&
        !uri.path.startsWith('/') &&
        !uri.pathSegments.any(
          (part) => part.isEmpty || part == '.' || part == '..',
        );
  }
  if (uri.hasScheme) return false;
  try {
    final relative = uri.toFilePath(windows: Platform.isWindows);
    if (p.isAbsolute(relative)) return false;
    final path = p.normalize(p.join(p.dirname(source.absolute), relative));
    if (!p.isWithin(project.path, path)) return false;
    project.resolve(p.split(p.relative(path, from: project.path)).join('/'));
    return true;
  } on FormatException {
    return false;
  } on UnsupportedError {
    return false;
  }
}

final class _HardcodedFlutterVisitor extends RecursiveAstVisitor<void> {
  _HardcodedFlutterVisitor(this.record);

  final void Function(String widget, String argument, StringLiteral literal)
  record;

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final constructor = node.constructorName.element;
    final widget = constructor?.enclosingElement.name;
    final parameters = switch ((
      constructor?.library.uri.toString(),
      widget,
      constructor?.name,
    )) {
      ('package:flutter/src/widgets/text.dart', 'Text', 'new') => const {
        'data',
        'semanticsLabel',
      },
      ('package:flutter/src/widgets/text.dart', 'Text', 'rich') => const {
        'semanticsLabel',
      },
      ('package:flutter/src/painting/text_span.dart', 'TextSpan', 'new') =>
        const {'text', 'semanticsLabel'},
      (
        'package:flutter/src/material/tooltip.dart' ||
            'package:material_ui/src/tooltip.dart',
        'Tooltip',
        'new',
      ) =>
        const {'message'},
      (
        'package:flutter/src/material/input_decorator.dart' ||
            'package:material_ui/src/input_decorator.dart',
        'InputDecoration',
        'new',
      ) =>
        const {
          'labelText',
          'hintText',
          'helperText',
          'errorText',
          'counterText',
        },
      (
        'package:flutter/src/material/input_decorator.dart' ||
            'package:material_ui/src/input_decorator.dart',
        'InputDecoration',
        'collapsed',
      ) =>
        const {'hintText'},
      _ => const <String>{},
    };

    // Walk arguments in source order so nested calls retain their position.
    for (final argument in node.argumentList.arguments) {
      final expression = argument.argumentExpression;
      final parameter = argument.correspondingParameter?.name;
      if (widget != null &&
          parameter != null &&
          parameters.contains(parameter) &&
          expression is StringLiteral &&
          _hasLiteralText(expression)) {
        record(widget, parameter, expression);
      }
      argument.accept(this);
    }
  }

  static bool _hasLiteralText(StringLiteral literal) => switch (literal) {
    SimpleStringLiteral(:final value) => value.trim().isNotEmpty,
    AdjacentStrings(:final strings) => strings.any(_hasLiteralText),
    StringInterpolation(:final elements) =>
      elements.whereType<InterpolationString>().any(
        (element) => element.value.trim().isNotEmpty,
      ),
  };
}

final class _UsageVisitor extends RecursiveAstVisitor<void> {
  _UsageVisitor(this.accessors);

  final Map<String, ExecutableElement> accessors;
  final references = <String, int>{};
  bool unresolved = false;

  @override
  void visitComment(Comment node) {}

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final accessor = accessors[node.name];
    if (accessor == null || node.inDeclarationContext()) return;
    final element = node.element?.baseElement;
    if (element is ExecutableElement && _sameDeclaration(element, accessor)) {
      references.putIfAbsent(node.name, () => node.offset);
      return;
    }
    final owner = element?.enclosingElement;
    if (node.isQualified && element == null ||
        owner is InterfaceElement &&
            owner.allSupertypes.any(
              (type) =>
                  type.element.name == accessor.enclosingElement?.name &&
                  type.element.firstFragment.libraryFragment.source.fullName ==
                      accessor.firstFragment.libraryFragment.source.fullName,
            )) {
      unresolved = true;
    }
  }
}

bool _sameDeclaration(
  ExecutableElement reference,
  ExecutableElement accessor,
) =>
    reference == accessor.baseElement ||
    (reference.kind == accessor.kind &&
        reference.enclosingElement?.name == accessor.enclosingElement?.name &&
        reference.firstFragment.nameOffset ==
            accessor.firstFragment.nameOffset &&
        reference.firstFragment.libraryFragment.source.fullName ==
            accessor.firstFragment.libraryFragment.source.fullName);
