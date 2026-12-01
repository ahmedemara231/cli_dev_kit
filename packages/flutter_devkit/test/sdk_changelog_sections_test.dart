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
    final findings = result['explicit_findings']! as List<Map<String, Object?>>;
    expect(findings, hasLength(32));
    final excerpt = findings.first['summary']! as String;
    expect(excerpt.length, lessThanOrEqualTo(240));
    expect(excerpt, endsWith('…'));
    expect(excerpt.runes, isNot(contains(0xfffd)));
  });
}
