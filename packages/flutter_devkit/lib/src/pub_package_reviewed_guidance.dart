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
          'explicit_findings': final List explicit,
          'unclassified_lines_observed': final int count,
        }
        when heading == _headingLine &&
            !section.containsKey('unclassified_lines_omitted') &&
            section['findings_truncated'] != true &&
            section['scan_truncated'] != true) {
      final covered = {..._structuralLines};
      var explicitIndex = 0;
      var explicitLines = 0;
      for (final finding in _findings) {
        if (finding.publisherClassified) {
          if (explicitIndex >= explicit.length) return null;
          if (explicit[explicitIndex++]
              case {
                'line': final int start,
                'end_line': final int end,
                'category': final String category,
              }
              when start == finding.startLine &&
                  end == finding.endLine &&
                  category == finding.category) {
            explicitLines += end - start + 1;
            continue;
          }
          return null;
        }
        for (var line = finding.startLine; line <= finding.endLine; line++) {
          if (!covered.add(line)) return null;
        }
      }
      if (covered.length != count || explicitIndex != explicit.length) {
        return null;
      }
      final ranges = section['unclassified_line_ranges'] ?? const [];
      if (ranges is! List) return null;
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
          'publisher_lines': count + explicitLines,
          'structural_lines': _structuralLines,
          'unclassified_lines_remaining': 0,
          'findings': [
            for (final finding in _findings)
              {
                'category': finding.category,
                'summary': finding.summary,
                'start_line': finding.startLine,
                'end_line': finding.endLine,
                if (finding.publisherClassified) 'publisher_classified': true,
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
    this.publisherClassified = false,
  }) : endLine = endLine ?? startLine;

  final int startLine;
  final int endLine;
  final String category;
  final String summary;
  final bool publisherClassified;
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
  ('http', '1.5.0'): ReviewedPubPackageChangelog._(
    archiveDigest:
        'bb2ce4590bc2667c96f318d68cac1b5a7987ec819351d32b1c987239a815e007',
    changelogDigest:
        '1ef7071b7820a82cc55ca19d3e598926daa1855cfe0b531ad4c1561245a7827d',
    headingLine: 1,
    findings: [
      _ReviewedNote(
        3,
        'compatibility_fix',
        'IOClient avoids canceling the underlying response stream after it completes.',
        endLine: 4,
      ),
      _ReviewedNote(
        5,
        'optional_modernization',
        'Adds support for aborting requests before completion in clients that support abortion.',
      ),
      _ReviewedNote(
        6,
        'optional_modernization',
        'Clarifies that platform clients may exclude some request and response headers.',
      ),
    ],
  ),
  ('http', '1.6.0'): ReviewedPubPackageChangelog._(
    archiveDigest:
        '87721a4a50b19c7f1d49001e51409bddc46303966ce89a65af4f4e6004896412',
    changelogDigest:
        '9a6ba3bc202ce976bd6f5eee4a35a8c5a08d60817746103d5354eec17089a876',
    headingLine: 1,
    findings: [
      _ReviewedNote(
        3,
        'required_compatibility',
        'Request.body adds a missing charset only to text and XML Content-Type values. Explicit charset parameters are preserved.',
        endLine: 5,
        publisherClassified: true,
      ),
      _ReviewedNote(
        6,
        'compatibility_fix',
        'Browser response body subscriptions can cancel while waiting for the next chunk.',
        endLine: 7,
      ),
      _ReviewedNote(
        8,
        'optional_modernization',
        'Exports MediaType from package:http_parser.',
      ),
      _ReviewedNote(
        9,
        'optional_modernization',
        'Adds testing guidance for injectable clients and MockClient.',
      ),
    ],
  ),
  ('meta', '1.17.0'): ReviewedPubPackageChangelog._(
    archiveDigest:
        '23f08335362185a5ea2ad3a4e597f1375e78bce8a040df5c600c8d3552ef2394',
    changelogDigest:
        '0ef10a48afcd430e15af58a45c2266ad128bf4ca9affdc152fe60cfdf28b6059',
    headingLine: 1,
    // The prose around the fenced example illustrates the same annotation.
    structuralLines: [8, 9, 10, 20, 21, 22, 23],
    findings: [
      _ReviewedNote(
        3,
        'optional_modernization',
        'Adds @awaitNotRequired for Future-returning functions and Future values that callers can leave unawaited.',
        endLine: 6,
      ),
      _ReviewedNote(25, 'deprecation', 'Deprecates Required and required.'),
      _ReviewedNote(26, 'toolchain', 'The package requires Dart ^3.5.0.'),
    ],
  ),
  ('meta', '1.18.0'): ReviewedPubPackageChangelog._(
    archiveDigest:
        '1741988757a65eb6b36abe716829688cf01910bbf91c34354ff7ec1c3de2b349',
    changelogDigest:
        '219319ec2b3f54a6c00065730dd9d12957c301eefcaf37c080fbb49259b3ab1c',
    headingLine: 1,
    findings: [
      _ReviewedNote(
        3,
        'optional_modernization',
        'The @redeclare annotation is no longer experimental.',
      ),
      _ReviewedNote(
        4,
        'optional_modernization',
        'Adds TargetKind.exportDirective and TargetKind.partOfDirective for annotations on export and part of directives.',
        endLine: 7,
      ),
      _ReviewedNote(
        8,
        'deprecation',
        'Deprecates TargetKind.directive in favor of TargetKind.exportDirective, TargetKind.partOfDirective and TargetKind.library.',
        endLine: 9,
      ),
    ],
  ),
  ('flutter_svg', '2.2.3'): ReviewedPubPackageChangelog._(
    archiveDigest:
        '87fbd7c534435b6c5d9d98b01e1fd527812b82e68ddd8bd35fc45ed0fa8f0a95',
    changelogDigest:
        '6ff4e00a6ca6cff12f74715a86cbcd15ec314651000514bb801d14225aa943bb',
    headingLine: 1,
    findings: [
      _ReviewedNote(
        3,
        'optional_modernization',
        'Uses Color.toARGB32 in place of the deprecated Color.value getter when loading SVG colors.',
      ),
      _ReviewedNote(
        4,
        'toolchain',
        'Raises the minimum supported SDKs to Flutter 3.32 and Dart 3.8.',
      ),
    ],
  ),
  ('flutter_svg', '2.2.4'): ReviewedPubPackageChangelog._(
    archiveDigest:
        '1ded017b39c8e15c8948ea855070a5ff8ff8b3d5e83f3446e02d6bb12add7ad9',
    changelogDigest:
        '026bf393fd98601e6150bfd3ff2b20901b7a8c942650c1c233cf113a3d89ec7c',
    headingLine: 1,
    findings: [
      _ReviewedNote(
        3,
        'optional_modernization',
        'Adds a README example that scales an SVG during canvas drawing to preserve vector quality.',
      ),
      _ReviewedNote(
        4,
        'toolchain',
        'Raises the minimum supported SDKs to Flutter 3.35 and Dart 3.9.',
      ),
    ],
  ),
};
