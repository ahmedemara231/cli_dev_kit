import 'package:flutter_devkit/src/sdk_changelog_sections.dart';
import 'package:test/test.dart';

void main() {
  test('selects exact Dart sections and only labels explicit notices', () {
    const changelog = '''## 3.14.1
- **Breaking change:** Newer entry.
## 3.14.0
### Libraries
- **Breaking change:** A signature changed
  for affected overrides.
- Fix a breaking behavior in tests.
- Deprecates the legacy analyzer plugin system.
- Deprecation warning formatting improved.
## 3.13.7
- **Breaking change:** Older entry.
''';
    expect(
      exactSdkChangelogSection(changelog, sdk: 'dart', version: '3.14.0'),
      {
        'status': 'section_found',
        'heading': '3.14.0',
        'section_line': 3,
        'unclassified_lines_observed': 2,
        'unclassified_line_ranges': [
          {'start': 7, 'end': 7},
          {'start': 9, 'end': 9},
        ],
        'explicit_findings': [
          {
            'id': 'dart-3.14.0-L5',
            'line': 5,
            'category': 'required_compatibility',
            'summary': '**Breaking change:** A signature changed for affected overrides.',
          },
          {
            'id': 'dart-3.14.0-L8',
            'line': 8,
            'category': 'deprecation',
            'summary': 'Deprecates the legacy analyzer plugin system.',
          },
        ],
      },
    );
  });

  test(
    'locates linked Flutter hotfix versions and fences off other releases',
    () {
      const changelog = '''## Flutter 3.47 Changes
### [3.47.9](https://github.com/flutter/flutter/releases/tag/3.47.9)
- Ordinary hotfix detail.
#### Deprecations
- An explicitly categorized API notice.
#### Other changes
- An ordinary feature.
#### 3.47.8
- **Breaking change:** A differently leveled release heading ends the section.
### [3.47.7](https://github.com/flutter/flutter/releases/tag/3.47.7)
- **Breaking change:** Older detail.
''';
      final result = exactSdkChangelogSection(
        changelog.replaceAll('\n', '\r\n'),
        sdk: 'flutter',
        version: '3.47.9',
      )!;
      expect(result['heading'], '3.47.9');
      expect(result['section_line'], 2);
      expect(result['explicit_findings'], [
        {
          'id': 'flutter-3.47.9-L5',
          'line': 5,
          'category': 'deprecation',
          'summary': 'An explicitly categorized API notice.',
        },
      ]);
    },
  );

  test(
    'reads a Flutter minor title and ignores commented or fenced Markdown',
    () {
      const markdown = '''<!--
# Flutter 3.44.0 release notes
-->
# Flutter 3.44.0 release notes
## What's changed
### Framework
* Deprecate the original callback.
~~~markdown
# Flutter 3.44.0 release notes
* **Breaking change:** An example inside a code fence.
~~~
<!--
* **Breaking change:** A comment.
-->
* Ordinary fix.
# Flutter 3.45.0 release notes
* **Breaking change:** Belongs to another release.
''';
      final result = exactSdkChangelogSection(
        markdown,
        sdk: 'flutter',
        version: '3.44.0',
      )!;
      expect(result['heading'], 'Flutter 3.44.0 release notes');
      expect(result['section_line'], 4);
      expect(result['explicit_findings'], [
        {
          'id': 'flutter-3.44.0-L7',
          'line': 7,
          'category': 'deprecation',
          'summary': 'Deprecate the original callback.',
        },
      ]);
    },
  );

  test(
    'keeps unsupported, missing, and duplicated release headings unknown',
    () {
      expect(
        exactSdkChangelogSection('## 3.14.10', sdk: 'dart', version: '3.14.1'),
        isNull,
      );
      expect(
        exactSdkChangelogSection(
          '## 3.14.1-dev.1',
          sdk: 'dart',
          version: '3.14.1',
        ),
        isNull,
      );
      expect(
        exactSdkChangelogSection(
          '## 3.14.1\n## 3.14.1',
          sdk: 'dart',
          version: '3.14.1',
        ),
        isNull,
      );
      expect(
        exactSdkChangelogSection(
          '## 3.14.1',
          sdk: 'unknown',
          version: '3.14.1',
        ),
        isNull,
      );
      expect(
        exactSdkChangelogSection(
          '## Flutter 3.47 Changes',
          sdk: 'flutter',
          version: '3.47.0',
        ),
        isNull,
      );
      expect(
        exactSdkChangelogSection('## 3.14.1', sdk: 'dart', version: '03.14.1'),
        isNull,
      );
    },
  );

  test('keeps unlabeled notes unclassified and caps published excerpts', () {
    final unclassified = exactSdkChangelogSection(
      '## 3.14.1\n- Fixes a compiler error.\n\nManual review can expand this note.',
      sdk: 'dart',
      version: '3.14.1',
    )!;
    expect(unclassified['explicit_findings'], isEmpty);
    expect(unclassified['unclassified_lines_observed'], 2);
    final many =
        '''## 3.14.1
${List.filled(33, '- **Breaking change:** ${'😀' * 200}').join('\n')}
''';
    final result = exactSdkChangelogSection(
      many,
      sdk: 'dart',
      version: '3.14.1',
    )!;
    expect(result['findings_truncated'], isTrue);
    expect(result['summaries_truncated'], isTrue);
    expect(result['unclassified_lines_observed'], 0);
    expect(result, isNot(contains('unclassified_line_ranges')));
    expect(result, isNot(contains('unclassified_lines_omitted')));
    final findings = result['explicit_findings']! as List<Map<String, Object?>>;
    expect(findings, hasLength(32));
    final excerpt = findings.first['summary']! as String;
    expect(excerpt.length, lessThanOrEqualTo(240));
    expect(excerpt, endsWith('…'));
    expect(excerpt.runes, isNot(contains(0xfffd)));
  });

  test('locates unclassified SDK lines inside the exact visible section', () {
    const changelog = '''## 3.14.1
- Newer release detail.
## 3.14.0
- First private excerpt.
Second private excerpt.
### Changes
- **Breaking change:** A classified note.
  This continues the classified note.
- Third private excerpt.
<!--
- Commented detail.
-->
- Fourth private excerpt.
```markdown
- Fenced detail.
```
Fifth private excerpt.
## 3.13.9
- Older release detail.
''';

    final result = exactSdkChangelogSection(
      changelog,
      sdk: 'dart',
      version: '3.14.0',
    )!;
    expect(result['unclassified_lines_observed'], 5);
    expect(result['unclassified_line_ranges'], [
      {'start': 4, 'end': 5},
      {'start': 9, 'end': 9},
      {'start': 13, 'end': 13},
      {'start': 17, 'end': 17},
    ]);
    expect(result, isNot(contains('unclassified_lines_omitted')));
    expect(result.toString(), isNot(contains('private excerpt')));
  });

  test('caps SDK ranges and counts every line in omitted ranges', () {
    final changelog = [
      '## 3.14.1',
      for (var i = 0; i < 31; i++) ...['- One unclassified line.', ''],
      '- Last retained range.',
      'The retained range continues.',
      '',
      '- First omitted range.',
      'The omitted range continues.',
      '',
      'Second omitted range.',
    ].join('\n');
    final result = exactSdkChangelogSection(
      changelog,
      sdk: 'dart',
      version: '3.14.1',
    )!;
    expect(result['unclassified_lines_observed'], 36);
    expect(result['unclassified_line_ranges'], [
      for (var line = 2; line <= 62; line += 2) {'start': line, 'end': line},
      {'start': 64, 'end': 65},
    ]);
    expect(result['unclassified_lines_omitted'], 3);
  });

  test(
    'preserves only requested unclassified coordinates beyond the SDK cap',
    () {
      final changelog = [
        '## 3.14.1',
        for (var i = 0; i < 32; i++) ...['- Retained unclassified line.', ''],
        '- Unrequested omitted line.',
        '- First requested omitted line.',
        '```markdown',
        '- Fenced detail.',
        '```',
        '- **Breaking change:** Explicitly classified detail.',
        '  Continues the classified detail.',
        '',
        '- Second requested omitted line.',
        '## 3.14.0',
        '- Adjacent release detail.',
      ].join('\n');
      final publicReport = exactSdkChangelogSection(
        changelog,
        sdk: 'dart',
        version: '3.14.1',
      )!;
      expect(publicReport['unclassified_lines_observed'], 35);
      expect(publicReport['unclassified_line_ranges'], [
        for (var line = 2; line <= 64; line += 2) {'start': line, 'end': line},
      ]);
      expect(publicReport['unclassified_lines_omitted'], 3);
      expect(
        publicReport,
        isNot(contains('reviewed_lines_beyond_range_limit')),
      );

      final reviewed = exactSdkChangelogSection(
        changelog,
        sdk: 'dart',
        version: '3.14.1',
        reviewedCoordinates: {76, 74, 72, 71, 69, 67, 64, 2},
      );
      expect(reviewed, {
        ...publicReport,
        'reviewed_lines_beyond_range_limit': [67, 74],
      });
    },
  );

  group('publisher package changelogs', () {
    test('selects an exact build heading and retains only label evidence', () {
      const markdown = '''## 1.2.4
- Breaking change: A newer release.
Publisher introduction <!--
## 1.2.3-alpha.1+4
-->
```markdown
## 1.2.3-alpha.1+4
```
## [1.2.3-alpha.1+4](https://example.test/retained-only) ###
### Breaking Changes
- Publisher text stays in the archive.
### Miscellaneous
- Deprecates a phrase without a category label.
- **Deprecation:** An explicitly labeled note.
- **Optional modernization**: An explicitly labeled note.
1. Dependencies: An explicitly labeled note.
- [Native configuration] An explicitly labeled note.
Toolchain: An explicitly labeled note.
A plain unclassified paragraph.
#### 1.2.3-alpha.1+3 - previous build
- Breaking change: An older release.
''';

      expect(pubPackageChangelogSection(markdown, '1.2.3-alpha.1+4'), {
        'status': 'section_found',
        'section_line': 9,
        'explicit_findings': [
          {'line': 11, 'category': 'required_compatibility'},
          {'line': 14, 'category': 'deprecation'},
          {'line': 15, 'category': 'optional_modernization'},
          {'line': 16, 'category': 'dependencies'},
          {'line': 17, 'category': 'native_configuration'},
          {'line': 18, 'category': 'toolchain'},
        ],
        'unclassified_lines_observed': 2,
      });
    });

    test('keeps non-exact and misleading headings unavailable', () {
      const markdown = '''# Package Changelog
## 11.2.3
## 1.2.30
## 1.2.3+1
## 1.2.3-beta.1
## v1.2.3
## Version 1.2.3
## 1.2.3 - 2026-12-02
### [1.2.3](javascript:script)
### [1.2.3](data:text/html)
## [1.2.3] notes
## Summary of release 1.2.3
<h2>1.2.3</h2>
    ## 1.2.3
> ## 1.2.3
<!-- ## 1.2.3 -->
~~~markdown
## 1.2.3
~~~
''';

      expect(pubPackageChangelogSection(markdown, '1.2.3'), {
        'status': 'section_unavailable',
      });
      expect(pubPackageChangelogSection('## 01.2.3', '01.2.3'), {
        'status': 'section_unavailable',
      });
    });

    test('recognizes bracketed and relative-link headings as duplicates', () {
      const markdown = '''## [1.2.3+4]
- Deprecation: One version heading.
### [1.2.3+4](./changes.md#release)
- Breaking: A second version heading.
''';
      expect(pubPackageChangelogSection(markdown, '1.2.3+4'), {
        'status': 'ambiguous_section',
      });
    });

    test('honors heading boundaries after comments and literal examples', () {
      const markdown = '''## [1.2.3] <!-- retained source comment -->
### Dependencies
- A categorized dependency change.
- An example opens a comment <!--
### 1.2.3
- Breaking: Hidden inside a comment.
--> ## 1.2.3
### 1.2.2 <!-- adjacent version -->
- Deprecation: An adjacent release.
''';
      expect(pubPackageChangelogSection(markdown, '1.2.3'), {
        'status': 'section_found',
        'section_line': 1,
        'explicit_findings': [
          {'line': 3, 'category': 'dependencies'},
          {'line': 4, 'category': 'dependencies'},
        ],
        'unclassified_lines_observed': 0,
      });
    });

    test('keeps near-match category labels unclassified and caps findings', () {
      final markdown =
          '''## 1.2.3
- **Breaking changes may occur** in test fixtures.
- Dependency output changed.
- Toolchain guidance: A near match.
- [Native configuration](#notes) is a link.
${List.filled(33, '- **Breaking change:** Raw package content.').join('\n')}
''';
      final result = pubPackageChangelogSection(markdown, '1.2.3');
      expect(result, {
        'status': 'section_found',
        'section_line': 1,
        'explicit_findings': [
          for (var i = 6; i < 38; i++)
            {'line': i, 'category': 'required_compatibility'},
        ],
        'unclassified_lines_observed': 4,
        'findings_truncated': true,
      });
    });

    test(
      'keeps classified continuations attached without recording excerpts',
      () {
        const markdown = '''## 1.2.3
- Breaking: A labeled note.
  This continues the classified note.
- An unlabeled note.
  This continues the unlabeled note.
''';
        expect(pubPackageChangelogSection(markdown, '1.2.3'), {
          'status': 'section_found',
          'section_line': 1,
          'explicit_findings': [
            {'line': 2, 'category': 'required_compatibility'},
          ],
          'unclassified_lines_observed': 2,
        });
      },
    );

    test('withholds results when the scan would exceed its Markdown cap', () {
      final markdown = '## 1.2.3\n${'a' * (8 * 1024 * 1024)}';
      expect(pubPackageChangelogSection(markdown, '1.2.3'), {
        'status': 'section_unavailable',
        'scan_truncated': true,
      });
    });
  });
}
