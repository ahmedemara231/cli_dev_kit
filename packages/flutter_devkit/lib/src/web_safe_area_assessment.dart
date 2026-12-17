import 'dart:convert';

import 'package:html/parser.dart';

import 'project.dart';
import 'snapshot_reader.dart';

const webViewportDocument = 'web/index.html';
const _maxHtmlBytes = 256 * 1024;
const _unavailable = FormatException('Unavailable viewport document.');
final _viewportFitMention = RegExp(r'\bviewport-fit\b');
final _viewportFitValue = RegExp(
  r'^\s*viewport-fit\s*=\s*(auto|contain|cover)\s*$',
);

/// Observes static project evidence for the Flutter 3.50 Web safe-area guide.
Map<String, Object?> flutterWebSafeAreaAssessment(
  Project project, {
  required String pathStatus,
  Map<String, Object?>? capturedSource,
}) {
  final viewport = _observeViewport(project, pathStatus);
  final status = viewport['status'];
  return {
    'id': 'flutter_3_50_0_web_safe_area',
    'classification': 'required_compatibility',
    'status': switch (status) {
      _ when capturedSource == null => 'partial',
      'cover_declared' => 'review_required',
      'other_fit_declared' ||
      'fit_not_declared' ||
      'viewport_not_declared' => 'observed',
      _ => 'partial',
    },
    'guide_status': capturedSource == null ? 'not_captured' : 'captured',
    if (capturedSource != null) 'captured_source': capturedSource,
    'viewport': viewport,
    'runtime_status': 'pending',
    'verification': const {
      'effective_viewport': 'pending',
      'browser_safe_area': 'pending',
      'layout': 'pending',
    },
  };
}

Map<String, Object?> _observeViewport(Project project, String pathStatus) {
  if (pathStatus != 'present') {
    return {'path': webViewportDocument, 'status': pathStatus};
  }
  try {
    final snapshot = readSnapshotRecord(
      project,
      webViewportDocument,
      _parseViewport,
      _unavailable,
      maxBytes: _maxHtmlBytes,
    );
    return {
      'path': webViewportDocument,
      'sha256': snapshot.sha256,
      ...snapshot.record,
    };
  } on FormatException {
    return {'path': webViewportDocument, 'status': 'unavailable'};
  } on StackOverflowError {
    return {'path': webViewportDocument, 'status': 'unavailable'};
  }
}

Map<String, Object?> _parseViewport(List<int> bytes) {
  final parser = HtmlParser(utf8.decode(bytes), generateSpans: true);
  final document = parser.parse();
  final viewports = document
      .getElementsByTagName('meta')
      .where(
        (element) =>
            element.attributes['name']?.trim().toLowerCase() == 'viewport',
      );
  if (viewports.isEmpty) return {'status': 'viewport_not_declared'};
  if (viewports.length != 1 || viewports.single.parent != document.head) {
    return {'status': 'ambiguous'};
  }
  final viewport = viewports.single;
  final span = viewport.sourceSpan;
  final content = viewport.attributes['content'];
  if (content == null ||
      span == null ||
      parser.errors.any((error) {
        final offset = error.span?.start.offset;
        return error.errorCode == 'duplicate-attribute' &&
            offset != null &&
            offset >= span.start.offset &&
            offset <= span.end.offset;
      })) {
    return {'status': 'ambiguous'};
  }
  final fitDirectives = content
      .toLowerCase()
      .split(RegExp(r'[,;]'))
      .where(_viewportFitMention.hasMatch);
  if (fitDirectives.isEmpty) return {'status': 'fit_not_declared'};
  final fit = fitDirectives.length == 1
      ? _viewportFitValue.firstMatch(fitDirectives.single)?.group(1)
      : null;
  if (fit == null) return {'status': 'ambiguous'};
  return {
    'status': fit == 'cover' ? 'cover_declared' : 'other_fit_declared',
    'viewport_fit': fit,
  };
}
