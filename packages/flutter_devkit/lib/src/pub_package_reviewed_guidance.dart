/// Reviewed changelog notes for exact verified public package artifacts.
ReviewedPubPackageChangelog? reviewedPubPackageChangelog({
  required String package,
  required String version,
  required String archiveDigest,
  required String changelogDigest,
}) {
  final review = _reviews[(package, version)];
  return review != null &&
          review._archiveDigest == archiveDigest &&
          review._changelogDigest == changelogDigest
      ? review
      : null;
}

final class ReviewedPubPackageChangelog {
  const ReviewedPubPackageChangelog._({
    required this._archiveDigest,
    required this._changelogDigest,
    required this._headingLine,
    required this._findings,
    this._structuralLines = const [],
  });

  final String _archiveDigest;
  final String _changelogDigest;
  final int _headingLine;
  final List<_ReviewedNote> _findings;
  final List<int> _structuralLines;

  /// Reports complete review only when every visible source line is accounted for.
  Map<String, Object?>? report(Map<String, Object?> section) {
    if (section
        case {
          'status': 'section_found',
          'section_line': final int heading,
          'explicit_findings': [],
          'unclassified_lines_observed': final int count,
          'unclassified_line_ranges': final List ranges,
        }
        when heading == _headingLine &&
            !section.containsKey('unclassified_lines_omitted') &&
            section['findings_truncated'] != true &&
            section['scan_truncated'] != true) {
      final covered = {..._structuralLines};
      for (final finding in _findings) {
        for (var line = finding.startLine; line <= finding.endLine; line++) {
          if (!covered.add(line)) return null;
        }
      }
      if (covered.length != count) return null;
      for (final range in ranges) {
        if (range case {'start': final int start, 'end': final int end}
            when start > heading && start <= end && end - start < count) {
          for (var line = start; line <= end; line++) {
            if (!covered.remove(line)) return null;
          }
        } else {
          return null;
        }
      }
      if (covered.isEmpty) {
        return {
          'status': 'complete',
          'publisher_lines': count,
          'structural_lines': _structuralLines,
          'unclassified_lines_remaining': 0,
          'findings': [
            for (final finding in _findings)
              {
                'category': finding.category,
                'summary': finding.summary,
                'start_line': finding.startLine,
                'end_line': finding.endLine,
              },
          ],
        };
      }
    }
    return null;
  }
}

final class _ReviewedNote {
  const _ReviewedNote(
    this.startLine,
    this.category,
    this.summary, {
    int? endLine,
  }) : endLine = endLine ?? startLine;

  final int startLine;
  final int endLine;
  final String category;
  final String summary;
}

const _reviews = {
  ('collection', '1.19.0'): ReviewedPubPackageChangelog._(
    archiveDigest:
        'a1ace0a119f20aabc852d165077c036cd864315bd99b7eaa10a60100341941bf',
    changelogDigest:
        '989c273c2f8c06622d67694e38f0566550142adc4e7d4db6d70c4ac28f8ba9d6',
    headingLine: 1,
    structuralLines: [9],
    findings: [
      _ReviewedNote(
        3,
        'optional_modernization',
        'Adds IterableExtension.shuffled to produce a shuffled list.',
      ),
      _ReviewedNote(
        4,
        'compatibility_fix',
        'IterableExtension.sample now shuffles its results. The result order was already unspecified.',
      ),
      _ReviewedNote(
        5,
        'compatibility_fix',
        'mergeSort handles a runtime element type more specific than its static type.',
        endLine: 6,
      ),
      _ReviewedNote(
        7,
        'optional_modernization',
        'Adds CanonicalizedMap.fromEntries.',
      ),
      _ReviewedNote(
        8,
        'optional_modernization',
        'Declares NonGrowableListMixin, UnmodifiableSetMixin and UnmodifiableMapMixin as abstract mixin classes.',
      ),
      _ReviewedNote(
        10,
        'optional_modernization',
        'Adds flattenedToList as a more efficient way to materialize a flattened list.',
      ),
      _ReviewedNote(
        11,
        'optional_modernization',
        'Adds flattenedToSet to collect unique elements from nested iterables.',
      ),
      _ReviewedNote(
        12,
        'deprecation',
        'Deprecates transitiveClosure. The publisher suggests considering package:graphs.',
      ),
      _ReviewedNote(
        13,
        'deprecation',
        'Deprecates IterableNullableExtension.whereNotNull in favor of the Dart core nonNulls extension.',
        endLine: 15,
      ),
      _ReviewedNote(16, 'toolchain', 'The package requires Dart ^3.4.0.'),
    ],
  ),
  ('collection', '1.19.1'): ReviewedPubPackageChangelog._(
    archiveDigest:
        '2f5709ae4d3d59dd8f7cd309b4e023046b57d8a6c82130785d2b0e5868084e76',
    changelogDigest:
        '9a795e9f3881c5a28b01cf343e2b1cf8b2f6735969b6b296085ff5a26d455972',
    headingLine: 1,
    findings: [
      _ReviewedNote(
        3,
        'dependencies',
        'The package moves to the dart-lang/core monorepo.',
      ),
    ],
  ),
};
