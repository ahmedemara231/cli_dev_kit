import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';

/// Finds explicit source references while the discovery session is alive.
/// Each offset is reported once, including for constructor type projections.
List<Map<String, Object?>> resolvedUsages(
  Element declaration,
  Map<String, ResolvedUnitResult> units,
) {
  final result = <Map<String, Object?>>[];
  for (final source in units.keys.toList()..sort()) {
    final unit = units[source]!;
    final visitor = _ReferenceVisitor(declaration.baseElement);
    for (final member in unit.unit.declarations) {
      member.accept(visitor);
    }
    for (final offset in visitor.offsets.toList()..sort()) {
      final location = unit.lineInfo.getLocation(offset);
      result.add({
        'source': source,
        'line': location.lineNumber,
        'column': location.columnNumber,
      });
    }
  }
  return result;
}

final class _ReferenceVisitor extends RecursiveAstVisitor<void> {
  _ReferenceVisitor(this.target);

  final Element target;
  final offsets = <int>{};

  @override
  void visitComment(Comment node) {}

  @override
  void visitNamedType(NamedType node) {
    _record(node.element, node.name.offset);
    super.visitNamedType(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (!node.inDeclarationContext()) _record(node.element, node.offset);
  }

  void _record(Element? reference, int offset) {
    var element = reference?.baseElement;
    if (element is PropertyAccessorElement && element.isOriginVariable) {
      element = element.variable.baseElement;
    }
    if (element == null) return;
    // Distinct analyzer contexts can load the same library. Require the
    // actual declaration location and owning library in that case too.
    if (element == target ||
        (element.kind == target.kind &&
            element.lookupName == target.lookupName &&
            element.enclosingElement is LibraryElement &&
            element.library?.uri == target.library?.uri &&
            element.firstFragment.nameOffset ==
                target.firstFragment.nameOffset &&
            element.firstFragment.libraryFragment?.source.fullName ==
                target.firstFragment.libraryFragment?.source.fullName)) {
      offsets.add(offset);
    }
  }
}
