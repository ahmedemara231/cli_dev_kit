import 'dart:convert';

import 'semantic_version.dart';

const _maxMarkdownLength = 8 * 1024 * 1024;
const _maxFindings = 32;
const _maxSummaryLength = 240;
const _maxUnclassifiedRanges = 32;

/// Reads explicitly classified notes within an exact SDK release heading.
///
/// This reader recognizes the official Dart changelog, Flutter tagged
/// changelog, and Flutter minor release-note heading formats. It does not
/// interpret unlabeled descriptions or determine project applicability.
/// Callers can retain preselected review coordinates beyond the raw range cap.
Map<String, Object?>? exactSdkChangelogSection(
  String markdown, {
  required String sdk,
  required String version,
  Set<int> reviewedCoordinates = const {},
}) {
  if ((sdk != 'dart' && sdk != 'flutter') ||
      !isExactSemanticVersion(version) ||
      markdown.length > _maxMarkdownLength) {
    return null;
  }
  final report = _scanSection(
    markdown,
    version,
    sdk: sdk,
    reviewedCoordinates: reviewedCoordinates,
  );
  return report['status'] == 'section_found' ? report : null;
}

/// Reads exact package version headings and returns only line-level evidence.
Map<String, Object?> pubPackageChangelogSection(
  String markdown,
  String version, {
  bool includeUnclassifiedCoordinates = false,
}) {
  if (!isExactSemanticVersion(version)) {
    return {'status': 'section_unavailable'};
  }
  if (markdown.length > _maxMarkdownLength) {
    return {'status': 'section_unavailable', 'scan_truncated': true};
  }
  return _scanSection(
    markdown,
    version,
    includeUnclassifiedCoordinates: includeUnclassifiedCoordinates,
  );
}

Map<String, Object?> _scanSection(
  String markdown,
  String version, {
  String? sdk,
  bool includeUnclassifiedCoordinates = false,
  Set<int> reviewedCoordinates = const {},
}) {
  final package = sdk == null;
  final state = _MarkdownState(inlineComments: package);
  final findings = <Map<String, Object?>>[];
  final unclassifiedRanges = <Map<String, int>>[];
  final reviewedLinesBeyondLimit = <int>[];
  String? releaseHeading;
  int? sectionLine;
  int? releaseLevel;
  int? categoryLevel;
  String? sectionCategory;
  var lineNumber = 0;
  var truncated = false;
  var summariesTruncated = false;
  var unclassifiedLines = 0;
  var unclassifiedOmitted = 0;
  _Note? note;

  void addUnclassifiedLine() {
    unclassifiedLines++;
    if (package && !includeUnclassifiedCoordinates) return;
    final previous = unclassifiedRanges.lastOrNull;
    if (previous != null && previous['end'] == lineNumber - 1) {
      previous['end'] = lineNumber;
    } else if (unclassifiedRanges.length < _maxUnclassifiedRanges) {
      unclassifiedRanges.add({'start': lineNumber, 'end': lineNumber});
    } else {
      unclassifiedOmitted++;
      if (reviewedCoordinates.contains(lineNumber)) {
        reviewedLinesBeyondLimit.add(lineNumber);
      }
    }
  }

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
      if (!package) 'id': '$sdk-$version-L${current.line}',
      'line': current.line,
      if (package && includeUnclassifiedCoordinates)
        'end_line': current.endLine,
      'category': current.category,
      if (!package) 'summary': current.summary,
    });
  }

  for (final rawLine in LineSplitter.split(markdown)) {
    lineNumber++;
    final line = state.visibleLine(rawLine);
    if (line == null) {
      addNote();
      continue;
    }
    if ((package ? _packageHeading : _heading).firstMatch(line)
        case final match?) {
      addNote();
      final level = match[1]!.length;
      final title = (match[2] ?? '').replaceFirst(_closingHeading, '').trim();
      final heading = package ? null : _releaseTitle(sdk, level, title);
      final headingVersion = package
          ? _packageVersion(title)
          : heading?.version;
      if (headingVersion == version) {
        if (sectionLine != null) return {'status': 'ambiguous_section'};
        releaseHeading = heading?.text;
        sectionLine = lineNumber;
        releaseLevel = level;
      } else if (releaseLevel != null &&
          (level <= releaseLevel ||
              (package
                  ? _packageReleaseBoundary(title)
                  : _displayedVersion(title) != null))) {
        releaseLevel = null;
      } else if (releaseLevel != null) {
        if (categoryLevel != null && level <= categoryLevel) {
          categoryLevel = null;
          sectionCategory = null;
        }
        final category = package
            ? _packageCategory(title)
            : _sectionCategory(title);
        if (category != null) {
          categoryLevel = level;
          sectionCategory = category;
        }
      }
      continue;
    }
    if (releaseLevel == null) continue;
    if ((package ? _packageBullet : _bullet).firstMatch(line)
        case final match?) {
      addNote();
      final text = match[1]!.trim();
      final category =
          (package ? _packageNoteCategory(text) : _noteCategory(text)) ??
          sectionCategory;
      if (category != null) {
        note = _Note(lineNumber, category, package ? '' : text);
      } else {
        addUnclassifiedLine();
      }
    } else if (note != null && _continuation.hasMatch(line)) {
      if (package) {
        note!.endLine = lineNumber;
      } else {
        note!.append(line.trim());
      }
    } else {
      addNote();
      final category = package ? _packageNoteCategory(line) : null;
      if (category != null) {
        note = _Note(lineNumber, category, '');
      } else if (line.trim().isNotEmpty) {
        addUnclassifiedLine();
      }
    }
  }
  addNote();
  if (sectionLine == null) return {'status': 'section_unavailable'};
  return {
    'status': 'section_found',
    if (!package) 'heading': releaseHeading,
    'section_line': sectionLine,
    'explicit_findings': findings,
    'unclassified_lines_observed': unclassifiedLines,
    if (unclassifiedRanges.isNotEmpty)
      'unclassified_line_ranges': unclassifiedRanges,
    if (unclassifiedOmitted != 0)
      'unclassified_lines_omitted': unclassifiedOmitted,
    if (reviewedLinesBeyondLimit.isNotEmpty)
      'reviewed_lines_beyond_range_limit': reviewedLinesBeyondLimit,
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

String? _packageVersion(String title) {
  final link = _linkedTitle.firstMatch(title);
  if (link != null && !_isPackageHeadingLink(link[2]!)) return null;
  final version = link?[1] ?? _bracketedTitle.firstMatch(title)?[1] ?? title;
  return isExactSemanticVersion(version) ? version : null;
}

bool _isPackageHeadingLink(String destination) {
  if (destination.contains('\\')) return false;
  final uri = Uri.tryParse(destination);
  if (uri == null) return false;
  if (!uri.hasScheme) return !uri.hasAuthority;
  return (uri.isScheme('https') || uri.isScheme('http')) &&
      uri.host.isNotEmpty &&
      uri.userInfo.isEmpty;
}

bool _packageReleaseBoundary(String title) {
  final token = _releaseLikeTitle.firstMatch(title)?[1];
  return token != null &&
      (isExactSemanticVersion(token) || token.toLowerCase() == 'unreleased');
}

String? _sectionCategory(String title) => switch (title.toLowerCase()) {
  'breaking change' || 'breaking changes' => 'required_compatibility',
  'deprecation' || 'deprecations' => 'deprecation',
  _ => null,
};

String? _packageCategory(String title) => switch (title.toLowerCase()) {
  'breaking' => 'required_compatibility',
  'deprecated' => 'deprecation',
  'optional modernization' ||
  'optional modernizations' => 'optional_modernization',
  'dependency' || 'dependencies' => 'dependencies',
  'native configuration' || 'native configurations' => 'native_configuration',
  'toolchain' || 'toolchains' => 'toolchain',
  _ => _sectionCategory(title),
};

String? _packageNoteCategory(String note) {
  final styled = _styledPackageLabel.firstMatch(note);
  final label =
      styled?[2] ?? styled?[3] ?? _plainPackageLabel.firstMatch(note)?[1];
  return label == null
      ? null
      : _packageCategory(label.replaceFirst(_labelColon, '').trim());
}

String? _noteCategory(String note) {
  if (_breakingPrefix.hasMatch(note)) return 'required_compatibility';
  if (_deprecationPrefix.hasMatch(note)) return 'deprecation';
  return null;
}

final _heading = RegExp(r'^ {0,3}(#{1,6})[ \t]+(.+)$');
final _packageHeading = RegExp(r'^ {0,3}(#{1,6})(?:[ \t]+(.*))?$');
final _closingHeading = RegExp(r'[ \t]+#+[ \t]*$');
final _flutterMinorTitle = RegExp(r'^Flutter ([^ \t]+) release notes$');
final _linkedTitle = RegExp(r'^\[([^\[\]]+)\]\(([^()\s]+)\)$');
final _bracketedTitle = RegExp(r'^\[([^\[\]]+)\]$');
final _releaseLikeTitle = RegExp(
  r'^(?:version[ \t]+)?\[?v?([^\[\]():\s]+)',
  caseSensitive: false,
);
final _bullet = RegExp(r'^ {0,3}[-*+][ \t]+(.+)$');
final _packageBullet = RegExp(r'^ {0,3}(?:[-*+]|[0-9]{1,9}[.)])[ \t]+(.+)$');
final _continuation = RegExp(r'^ {2,3}[^ \t]');
final _fenceDelimiter = RegExp(r'^ {0,3}(`{3,}|~{3,})(.*)$');
final _styledPackageLabel = RegExp(
  r'^ {0,3}(?:(\*\*|__)(.+?)\1|\[([^\[\]]+)\])(?=[ \t:]|$)',
);
final _plainPackageLabel = RegExp(r'^ {0,3}([A-Za-z]+(?: [A-Za-z]+)*) *:');
final _labelColon = RegExp(r':[ \t]*$');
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
  _MarkdownState({required this.inlineComments});

  final bool inlineComments;
  String? _fence;
  bool _comment = false;

  String? visibleLine(String line) {
    final trimmed = line.trimLeft();
    if (!inlineComments &&
        (_comment || (_fence == null && trimmed.startsWith('<!--')))) {
      _comment = !trimmed.contains('-->');
      return null;
    }
    if (_comment) {
      _finishComments(line, 0);
      return null;
    }
    final active = _fence;
    final delimiter = _fenceDelimiter.firstMatch(line);
    if (active != null) {
      if (delimiter != null &&
          delimiter[1]!.startsWith(active) &&
          delimiter[2]!.trim().isEmpty) {
        _fence = null;
      }
      return null;
    }
    if (delimiter != null) {
      _fence = delimiter[1];
      return null;
    }
    if (inlineComments) {
      final start = line.indexOf('<!--');
      if (start >= 0) {
        _finishComments(line, start + 4);
        final prefix = line.substring(0, start);
        return prefix.trim().isEmpty ? null : prefix;
      }
    }
    return line;
  }

  void _finishComments(String line, int offset) {
    while (true) {
      final end = line.indexOf('-->', offset);
      if (end < 0) {
        _comment = true;
        return;
      }
      final next = line.indexOf('<!--', end + 3);
      if (next < 0) {
        _comment = false;
        return;
      }
      offset = next + 4;
    }
  }
}

final class _Note {
  _Note(this.line, this.category, String text)
    : endLine = line,
      summary = text {
    _truncate();
  }

  final int line;
  int endLine;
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
