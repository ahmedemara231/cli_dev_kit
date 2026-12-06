import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/maintenance.dart';
import 'package:flutter_devkit/src/project.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const _assessmentId = 'flutter_3_50_1_android_toolchain';
const _wrapper = 'android/gradle/wrapper/gradle-wrapper.properties';
const _kotlin = 'android/settings.gradle.kts';
const _groovy = 'android/settings.gradle';

void main() {
  late Directory root;

  setUp(() => root = Directory.systemTemp.createTempSync('devkit-android-'));
  tearDown(() => root.deleteSync(recursive: true));

  String path(String relative) =>
      p.joinAll([root.path, ...relative.split('/')]);

  void write(String relative, String content) => File(path(relative))
    ..createSync(recursive: true)
    ..writeAsStringSync(content);

  Future<Map<String, Object?>> upgrade([String target = '3.50.1']) =>
      MaintenanceService(
        Project.find(path: root.path),
        sdkEnvironment: const <String, String>{},
        gitEnvironment: const <String, String>{},
      ).upgradePlan(mode: 'safe', target: target);

  test(
    'reports below-floor Kotlin and wrapper declarations without edits',
    () async {
      write(_wrapper, '''
# distributionUrl=https://services.gradle.org/distributions/gradle-9.5.0-bin.zip
${_distribution('9.1.0')}
''');
      write(_kotlin, '''
pluginManagement {
    repositories { maven { url = uri("https://example.invalid/private_marker") } }
}
plugins {
    // id("com.android.application") version "9.3.1" apply false
    id("com.android.application") version "9.0.1" apply false // checked in
}
''');
      final before = {
        for (final file in root.listSync(recursive: true).whereType<File>())
          p.relative(file.path, from: root.path): file.readAsStringSync(),
      };

      final result = await upgrade();
      final assessment = _assessments(result).single;
      expect(assessment['status'], 'review_required');
      expect(assessment['runtime_status'], 'pending');
      expect(result['status'], 'partial');
      _expectCheck(assessment, 'gradle', 'below_required', '9.1.0');
      _expectCheck(assessment, 'agp', 'below_required', '9.0.1');
      expect(_check(assessment, 'gradle'), containsPair('minimum', '9.3.1'));
      expect(
        _check(assessment, 'gradle'),
        containsPair('recommended', '9.5.0'),
      );
      expect(_check(assessment, 'agp'), containsPair('minimum', '9.1.1'));
      expect(_check(assessment, 'agp'), containsPair('recommended', '9.3.1'));
      final rendered = jsonEncode(result);
      expect(rendered, isNot(contains('private_marker')));
      expect(rendered, isNot(contains('https://services.gradle.org')));
      expect({
        for (final file in root.listSync(recursive: true).whereType<File>())
          p.relative(file.path, from: root.path): file.readAsStringSync(),
      }, before);

      expect(_assessments(await upgrade('3.50.0')), isEmpty);
      expect(_assessments(await upgrade('3.50.2')), isEmpty);
    },
  );

  test(
    'classifies reviewed Groovy versions without claiming a build',
    () async {
      write(_wrapper, _distribution('9.5.0', escaped: false));
      write(_groovy, '''
plugins {
    id 'com.android.application' version '9.1.1' apply false
}
''');
      final result = await upgrade();
      final assessment = _assessments(result).single;
      _expectCheck(assessment, 'gradle', 'meets_reviewed_range', '9.5.0');
      _expectCheck(assessment, 'agp', 'below_recommended', '9.1.1');
      expect(assessment['runtime_status'], 'pending');
      expect(result['status'], 'partial');

      write(_groovy, '''
plugins {
    id 'com.android.application' version '10.0.0' apply false
}
''');
      final unsupported = _assessments(await upgrade()).single;
      _expectCheck(unsupported, 'agp', 'unsupported_major', '10.0.0');
    },
  );

  test(
    'Java and Kotlin declarations leave Gradle runtime checks pending',
    () async {
      write(_wrapper, _distribution('9.5.0'));
      write(
        'android/gradle.properties',
        'org.gradle.java.home=/fixture/jdk-home',
      );
      for (final (java, kotlin) in [(11, '1.9.0'), (21, '2.4.20')]) {
        write(_kotlin, '''
plugins {
    id("com.android.application") version "9.3.1" apply false
    id("org.jetbrains.kotlin.android") version "$kotlin" apply false
}
''');
        write('android/app/build.gradle.kts', '''
android {
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_$java
        targetCompatibility = JavaVersion.VERSION_$java
    }
}
''');

        final result = await upgrade();
        final assessment = _assessments(result).single;
        _expectCheck(assessment, 'gradle', 'meets_reviewed_range', '9.5.0');
        _expectCheck(assessment, 'agp', 'meets_reviewed_range', '9.3.1');
        expect(assessment['checks'], hasLength(2));
        expect(assessment['runtime_status'], 'pending');
        expect(assessment['runtime_checks'], [
          {
            'id': 'java',
            'enforced_minimum': '17',
            'warning_threshold': '17',
            'observed_at': 'gradle_jvm',
            'status': 'pending',
          },
          {
            'id': 'kgp',
            'enforced_minimum': '2.4.10',
            'warning_threshold': '2.4.20',
            'applicability': 'when_detected_and_agp_built_in_kotlin_inactive',
            'status': 'pending',
          },
        ]);
        expect(jsonEncode(result), isNot(contains('/fixture/jdk-home')));
      }
    },
  );

  test(
    'attaches conventional Kotlin catalog evidence to the Flutter plan',
    () async {
      const catalogPath = 'android/gradle/libs.versions.toml';
      const properties = 'android/gradle.properties';
      const catalog = '''
[versions]
kotlin = "2.4.20"
[plugins]
kotlin-android = { id = "org.jetbrains.kotlin.android", version.ref = "kotlin" }
''';
      write(_wrapper, _distribution('9.5.0'));
      write(properties, 'android.builtInKotlin=false');
      write(_kotlin, '''
plugins {
    id("com.android.application") version "9.3.1" apply false
}
''');
      write('android/app/build.gradle.kts', '''
plugins {
    alias(libs.plugins.kotlin.android)
}
''');
      write(catalogPath, catalog);

      final result = await upgrade();
      final assessment = _assessments(result).single;
      final kotlin = assessment['kotlin_gradle_plugin'] as Map;
      expect(kotlin['app_application'], containsPair('status', 'declared'));
      expect(
        kotlin['app_application'],
        containsPair('catalog_path', catalogPath),
      );
      expect(
        kotlin['app_application'],
        containsPair('declared_version', '2.4.20'),
      );
      expect(kotlin['declaration'], containsPair('status', 'not_declared'));
      expect(
        kotlin['app_comparison'],
        containsPair('status', 'meets_reviewed_range'),
      );
      expect(kotlin['runtime_status'], 'pending');
      expect(result['status'], 'partial');
      expect(File(path(catalogPath)).readAsStringSync(), catalog);

      final belowMinimum = catalog.replaceFirst('2.4.20', '2.4.9');
      write(catalogPath, belowMinimum);
      final flagged = _assessments(await upgrade()).single;
      final flaggedKotlin = flagged['kotlin_gradle_plugin'] as Map;
      expect(flagged['status'], 'review_required');
      expect(
        flaggedKotlin['comparison'],
        containsPair('status', 'not_declared'),
      );
      expect(
        flaggedKotlin['app_comparison'],
        containsPair('status', 'below_required'),
      );
      expect(flagged['runtime_status'], 'pending');
      expect(File(path(catalogPath)).readAsStringSync(), belowMinimum);
    },
  );

  test(
    'leaves aliases, dynamic values and block comments unresolved',
    () async {
      write(
        _wrapper,
        r'distributionUrl=https\://services.gradle.org/distributions/gradle-${privateVersion}-all.zip',
      );
      for (final settings in [
        'plugins {\n    alias(libs.plugins.android.application) apply false\n}',
        'plugins {\n    id("com.android.application") version agpVersion apply false\n}',
        '/*\nplugins {\n    id("com.android.application") version "9.3.1" apply false\n}\n*/',
      ]) {
        write(_kotlin, settings);
        final result = await upgrade();
        final assessment = _assessments(result).single;
        _expectCheck(assessment, 'gradle', 'unresolved', null);
        _expectCheck(assessment, 'agp', 'unresolved', null);
        expect(jsonEncode(result), isNot(contains('privateVersion')));
      }
    },
  );

  test('does not select a version from conflicting declarations', () async {
    write(_wrapper, '${_distribution('9.1.0')}\n${_distribution('9.5.0')}');
    write(_kotlin, '''
plugins {
    id("com.android.application") version "9.0.1" apply false
    id("com.android.application") version "9.3.1" apply false
}
''');
    final assessment = _assessments(await upgrade()).single;
    _expectCheck(assessment, 'gradle', 'conflicting', null);
    _expectCheck(assessment, 'agp', 'conflicting', null);
  });

  test(
    'rejects an Android declaration path with the wrong file type',
    () async {
      Directory(path(_wrapper)).createSync(recursive: true);
      final assessment = _assessments(await upgrade()).single;
      _expectCheck(assessment, 'gradle', 'blocked_path', null);
    },
  );

  test(
    'does not read linked Android settings outside the project',
    () async {
      final outside = Directory.systemTemp.createTempSync('devkit-external-');
      addTearDown(() => outside.deleteSync(recursive: true));
      final source = File(p.join(outside.path, 'settings.gradle.kts'))
        ..writeAsStringSync('id("com.android.application") version "9.3.1"');
      Directory(path('android')).createSync();
      Link(path(_kotlin)).createSync(source.path);
      final result = await upgrade();
      final assessment = _assessments(result).single;
      _expectCheck(assessment, 'agp', 'blocked_path', null);
      expect(jsonEncode(result), isNot(contains(outside.path)));
    },
    skip: Platform.isWindows
        ? 'Symlink creation can require elevation.'
        : false,
  );
}

String _distribution(String version, {bool escaped = true}) =>
    'distributionUrl=https${escaped ? r'\' : ''}://services.gradle.org/distributions/gradle-$version-all.zip';

Iterable<Map> _assessments(Map<String, Object?> result) =>
    ((result['migration_assessments'] as List?) ?? const <Map>[])
        .whereType<Map>()
        .where((assessment) => assessment['id'] == _assessmentId);

Map _check(Map assessment, String id) => (assessment['checks'] as List)
    .cast<Map>()
    .singleWhere((check) => check['id'] == id);

void _expectCheck(Map assessment, String id, String status, String? version) {
  final check = _check(assessment, id);
  expect(check['status'], status, reason: id);
  expect(check['declared_version'], version, reason: id);
}
