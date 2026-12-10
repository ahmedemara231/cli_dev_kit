import 'dart:convert';

import 'package:flutter_devkit/src/flutter_localization_delegate_assessment.dart';
import 'package:test/test.dart';

void main() {
  const capturedSource = <String, Object?>{
    'url': 'https://raw.githubusercontent.com/flutter/flutter/refs/tags/3.50.2/CHANGELOG.md',
    'sha256':
        'c8232d9541ba483997b19e933a38682cc22a63e3592d4530599a255848f83a25',
    'revision': '7ba05ddf9b7af365a5d690bd7c42718d74a17a75',
    'finding_id': 'flutter_3502_standalone_ui_localizations',
    'line': 38,
  };

  Map<String, Object?> assess(Map<String, dynamic>? pubspec) {
    final before = jsonEncode(pubspec);
    final evidence = flutterLocalizationDelegateAssessment(
      pubspec,
      capturedSource: capturedSource,
    );
    expect(jsonEncode(pubspec), before);
    expect(evidence['id'], 'flutter_3_50_2_localization_delegates');
    expect(evidence['runtime_status'], 'pending');
    expect(evidence['captured_source'], capturedSource);
    return evidence;
  }

  void expectNoPrediction(Map<String, Object?> evidence) {
    expect(evidence, isNot(contains('generated_import')));
    expect(evidence, isNot(contains('delegate_spread')));
  }

  test(
    'selects the observed localization delegate from direct declarations',
    () {
      for (final (dependencies, declared, package, delegate) in const [
        (
          {
            'flutter_localizations': {'sdk': 'flutter'},
          },
          <String>[],
          'flutter_localizations',
          'GlobalMaterialLocalizations',
        ),
        (
          {'material_ui': '^1.0.0'},
          ['material_ui'],
          'material_ui',
          'GlobalMaterialLocalizations',
        ),
        (
          {'material_ui': null},
          ['material_ui'],
          'material_ui',
          'GlobalMaterialLocalizations',
        ),
        (
          {'cupertino_ui': '^1.0.0'},
          ['cupertino_ui'],
          'cupertino_ui',
          'GlobalCupertinoLocalizations',
        ),
        (
          {
            'cupertino_ui': '^1.0.0',
            'material_ui': {'path': 'internal-fixture-design-library'},
          },
          ['material_ui', 'cupertino_ui'],
          'material_ui',
          'GlobalMaterialLocalizations',
        ),
      ]) {
        final evidence = assess({
          'flutter': {'generate': true},
          'dependencies': dependencies,
        });

        expect(evidence['status'], 'observed', reason: '$dependencies');
        expect(evidence['standalone_dependencies'], declared);
        expect(evidence['generated_import'], 'package:$package/$package.dart');
        expect(evidence['delegate_spread'], '$delegate.delegates');
        expect(
          jsonEncode(evidence),
          isNot(contains('internal-fixture-design-library')),
        );
      }
    },
  );

  test(
    'does not select standalone delegates from dev or override-only packages',
    () {
      for (final dependencies in [null, <String, Object?>{}]) {
        final evidence = assess({
          'flutter': {'generate': true},
          if (dependencies != null) 'dependencies': dependencies,
          'dev_dependencies': {'material_ui': '^1.0.0'},
          'dependency_overrides': {'cupertino_ui': '^1.0.0'},
        });

        expect(evidence['status'], 'observed');
        expect(evidence['standalone_dependencies'], isEmpty);
        expect(
          evidence['generated_import'],
          'package:flutter_localizations/flutter_localizations.dart',
        );
        expect(
          evidence['delegate_spread'],
          'GlobalMaterialLocalizations.delegates',
        );
      }

      final directCupertino = assess({
        'flutter': {'generate': true},
        'dependencies': {'cupertino_ui': '^1.0.0'},
        'dev_dependencies': {
          'flutter_localizations': {'sdk': 'flutter'},
        },
        'dependency_overrides': {'material_ui': '^1.0.0'},
      });
      expect(directCupertino['standalone_dependencies'], ['cupertino_ui']);
      expect(
        directCupertino['generated_import'],
        'package:cupertino_ui/cupertino_ui.dart',
      );
      expect(
        directCupertino['delegate_spread'],
        'GlobalCupertinoLocalizations.delegates',
      );
    },
  );

  test('omits delegate predictions without explicitly enabled generation', () {
    for (final declaration in [
      <String, Object?>{},
      {'flutter': <String, Object?>{}},
      {
        'flutter': {'generate': false},
      },
    ]) {
      final evidence = assess({
        ...declaration,
        'dependencies': {'material_ui': '^1.0.0'},
      });

      expect(evidence['status'], 'not_enabled');
      expect(evidence['standalone_dependencies'], ['material_ui']);
      expectNoPrediction(evidence);
    }
  });

  test('omits delegate predictions for unsupported declarations and missing pubspec', () {
    for (final pubspec in <Map<String, dynamic>?>[
      null,
      {
        'flutter': ['generate', true],
      },
      {
        'flutter': {'generate': 'true'},
      },
      {
        'flutter': {'generate': true},
        'dependencies': ['cupertino_ui'],
      },
    ]) {
      final evidence = assess(pubspec);

      expect(evidence['status'], 'unresolved');
      expectNoPrediction(evidence);
    }
  });
}
