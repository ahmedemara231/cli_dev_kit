import 'dart:convert';

import 'semantic_version.dart';

const _maxMarkdownLength = 8 * 1024 * 1024;
const _maxFindings = 32;
const _maxSummaryLength = 240;

/// Reads explicitly classified notes within an exact SDK release heading.
///
/// This reader recognizes the official Dart changelog, Flutter tagged
/// changelog, and Flutter minor release-note heading formats. It does not
/// interpret unlabeled descriptions or determine project applicability.
Map<String, Object?>? exactSdkChangelogSection(
  String markdown, {
  required String sdk,
  required String version,
}) {
  if ((sdk != 'dart' && sdk != 'flutter') ||
      !isExactSemanticVersion(version) ||
      markdown.length > _maxMarkdownLength) {
    return null;
  }

  final state = _MarkdownState();
  final findings = <Map<String, Object?>>[];
  String? releaseHeading;
  int? sectionLine;
  int? releaseLevel;
  int? categoryLevel;
  String? sectionCategory;
  var lineNumber = 0;
  var truncated = false;
  var summariesTruncated = false;
  var unclassifiedLines = 0;
  _Note? note;

  void addNote() {
    final current = note;
    note = null;
    if (current == null) return;
    if (findings.length == _maxFindings) {
      truncated = true;
      return;
    }
    summariesTruncated |= current.truncated;
    findings.add({
      'id': '$sdk-$version-L${current.line}',
      'line': current.line,
      'category': current.category,
      'summary': current.summary,
    });
  }

  for (final line in LineSplitter.split(markdown)) {
    lineNumber++;
    if (state.isLiteral(line)) {
      addNote();
      continue;
    }
    if (_heading.firstMatch(line) case final match?) {
      addNote();
      final level = match[1]!.length;
      final title = match[2]!.replaceFirst(_closingHeading, '').trim();
      final heading = _releaseTitle(sdk, level, title);
      if (heading?.version == version) {
        if (sectionLine != null) return null;
        releaseHeading = heading!.text;
        sectionLine = lineNumber;
        releaseLevel = level;
      } else if (releaseLevel != null &&
          (level <= releaseLevel || _displayedVersion(title) != null)) {
        releaseLevel = null;
      } else if (releaseLevel != null) {
        if (categoryLevel != null && level <= categoryLevel) {
          categoryLevel = null;
          sectionCategory = null;
        }
        final category = _sectionCategory(title);
        if (category != null) {
          categoryLevel = level;
          sectionCategory = category;
        }
      }
      continue;
    }
    if (releaseLevel == null) continue;
    if (_bullet.firstMatch(line) case final match?) {
      addNote();
      final text = match[1]!.trim();
      final category = _noteCategory(text) ?? sectionCategory;
      if (category != null) {
        note = _Note(lineNumber, category, text);
      } else {
        unclassifiedLines++;
      }
    } else if (note != null && _continuation.hasMatch(line)) {
      note!.append(line.trim());
    } else {
      addNote();
      if (line.trim().isNotEmpty) unclassifiedLines++;
    }
  }
  addNote();
  if (sectionLine == null) return null;
  return {
    'status': 'section_found',
    'heading': releaseHeading,
    'section_line': sectionLine,
    'explicit_findings': findings,
    'unclassified_lines_observed': unclassifiedLines,
    if (truncated) 'findings_truncated': true,
    if (summariesTruncated) 'summaries_truncated': true,
  };
}

({String version, String text})? _releaseTitle(
  String sdk,
  int level,
  String title,
) {
  final String? version;
  final String text;
  if (sdk == 'flutter' && level == 1) {
    version = _flutterMinorTitle.firstMatch(title)?[1];
    text = title;
  } else if ((sdk == 'dart' && level == 2) ||
      (sdk == 'flutter' && level == 3)) {
    version = _displayedVersion(title);
    text = version ?? title;
  } else {
    return null;
  }
  return version != null && isExactSemanticVersion(version)
      ? (version: version, text: text)
      : null;
}

String? _displayedVersion(String title) {
  final version = _linkedTitle.firstMatch(title)?[1] ?? title;
  return isExactSemanticVersion(version) ? version : null;
}

String? _sectionCategory(String title) => switch (title.toLowerCase()) {
  'breaking change' || 'breaking changes' => 'required_compatibility',
  'deprecation' || 'deprecations' => 'deprecation',
  _ => null,
};

String? _noteCategory(String note) {
  if (_breakingPrefix.hasMatch(note)) return 'required_compatibility';
  if (_deprecationPrefix.hasMatch(note)) return 'deprecation';
  return null;
}

final _heading = RegExp(r'^ {0,3}(#{1,6})[ \t]+(.+)$');
final _closingHeading = RegExp(r'[ \t]+#+[ \t]*$');
final _flutterMinorTitle = RegExp(r'^Flutter ([^ \t]+) release notes$');
final _linkedTitle = RegExp(r'^\[([^\[\]]+)\]\([^()\s]+\)$');
final _bullet = RegExp(r'^ {0,3}[-*+][ \t]+(.+)$');
final _continuation = RegExp(r'^ {2,3}[^ \t]');
final _fenceDelimiter = RegExp(r'^ {0,3}(`{3,}|~{3,})(.*)$');
final _breakingPrefix = RegExp(
  r'^(?:(?:\*\*|__)breaking changes?(?=[\s:*_]|$)|'
  r'breaking(?: changes?)?[ \t]*:|\[breaking(?: changes?)?\](?:\s|$))',
  caseSensitive: false,
);
final _deprecationPrefix = RegExp(
  r'^(?:(?:\*\*|__)deprecat(?:ed|ions?)(?=[:*_])|'
  r'deprecat(?:ed|ions?)[ \t]*:|\[deprecat(?:ed|ions?)\](?:\s|$)|'
  r'deprecat(?:e|es)[ \t]+\S|deprecated[ \t]+(?:the\s|`))',
  caseSensitive: false,
);

final class _MarkdownState {
  String? _fence;
  bool _comment = false;

  bool isLiteral(String line) {
    final trimmed = line.trimLeft();
    if (_comment || (_fence == null && trimmed.startsWith('<!--'))) {
      _comment = !trimmed.contains('-->');
      return true;
    }
    final active = _fence;
    final delimiter = _fenceDelimiter.firstMatch(line);
    if (active != null) {
      if (delimiter != null &&
          delimiter[1]!.startsWith(active) &&
          delimiter[2]!.trim().isEmpty) {
        _fence = null;
      }
      return true;
    }
    if (delimiter == null) return false;
    _fence = delimiter[1];
    return true;
  }
}

final class _Note {
  _Note(this.line, this.category, String text) : summary = text {
    _truncate();
  }

  final int line;
  final String category;
  String summary;
  bool truncated = false;

  void append(String text) {
    if (truncated) return;
    summary = '$summary $text';
    _truncate();
  }

  void _truncate() {
    if (summary.length <= _maxSummaryLength) return;
    truncated = true;
    var end = _maxSummaryLength - 1;
    final last = summary.codeUnitAt(end - 1);
    if (last >= 0xd800 && last <= 0xdbff) end--;
    summary = '${summary.substring(0, end)}…';
  }
}
