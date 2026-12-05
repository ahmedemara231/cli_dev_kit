import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/android_release_guidance.dart';
import 'package:flutter_devkit/src/android_upgrade_assessment.dart';
import 'package:flutter_devkit/src/project.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;
  late Project project;
  final policy = AndroidReleaseGuidance.forVersion('3.50.1')!;

  setUp(() {
    root = Directory.systemTemp.createTempSync('devkit-android-kotlin-');
    addTearDown(() => root.deleteSync(recursive: true));
    project = Project.find(path: root.path);
  });

  void write(String name, String contents) {
    final file = File(p.joinAll([root.path, ...name.split('/')]));
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(contents);
  }

  Map<String, String> inputs() => {
    for (final file in root.listSync(recursive: true).whereType<File>())
      p.relative(file.path, from: root.path): base64.encode(
        file.readAsBytesSync(),
      ),
  };

  Map<String, Object?> assess() {
    final before = inputs();
    final report = HttpOverrides.runZoned(
      () => flutterAndroidAssessment(project, policy),
      createHttpClient: (_) => throw StateError('Unexpected HTTP request'),
    );
    expect(inputs(), before);
    expect(report['runtime_status'], 'pending');
    expect((report['checks'] as List).map((check) => (check as Map)['id']), [
      'gradle',
      'agp',
    ]);
    final kotlin = report['kotlin_gradle_plugin'] as Map<String, Object?>;
    expect(kotlin['runtime_status'], 'pending');
    expect(kotlin['comparison'], containsPair('minimum', '2.4.10'));
    expect(kotlin['comparison'], containsPair('recommended', '2.4.20'));
    return kotlin;
  }

  const properties = 'android/gradle.properties';
  const kotlinSettings = 'android/settings.gradle.kts';
  const groovySettings = 'android/settings.gradle';
  const kotlinApp = 'android/app/build.gradle.kts';
  const groovyApp = 'android/app/build.gradle';

  String settings({String agp = '"9.3.1"', String kgp = '"2.4.20"'}) =>
      '''
plugins {
  id("com.android.application") version $agp apply false
  id("org.jetbrains.kotlin.android") version $kgp apply false
}
''';

  test(
    'checks Kotlin DSL literal versions when built-in Kotlin is disabled',
    () {
      write(properties, '# Local declaration\nandroid.builtInKotlin=false\n');
      for (final (version, status) in [
        ('2.4.9', 'below_required'),
        ('2.4.10', 'below_recommended'),
        ('2.4.20', 'meets_reviewed_range'),
      ]) {
        write(kotlinSettings, settings(kgp: '"$version"'));
        final kotlin = assess();
        expect(kotlin['declaration'], containsPair('path', kotlinSettings));
        expect(
          kotlin['declaration'],
          containsPair('declared_version', version),
        );
        expect(kotlin['built_in_kotlin'], containsPair('enabled', false));
        expect(kotlin['built_in_kotlin'], containsPair('line', 2));
        expect(kotlin['comparison'], containsPair('status', status));
      }
    },
  );

  test('retains the external version when explicit built-in Kotlin wins', () {
    write(kotlinSettings, settings(kgp: '"2.4.9"'));
    write(properties, '! Comment\nandroid.builtInKotlin : true\n');
    final kotlin = assess();
    expect(kotlin['declaration'], containsPair('declared_version', '2.4.9'));
    expect(kotlin['built_in_kotlin'], containsPair('enabled', true));
    expect(
      kotlin['comparison'],
      containsPair('status', 'built_in_kotlin_declared'),
    );
  });

  test('compares Groovy declarations for AGP 8 without a project property', () {
    write(groovySettings, '''
plugins {
  // id 'org.jetbrains.kotlin.android' version '1.0.0'
  println("id 'org.jetbrains.kotlin.android' version '1.0.0'")
  id 'com.android.application' version '8.9.1' apply false
  id 'org.jetbrains.kotlin.android' version '2.4.20' apply false
}
''');
    final kotlin = assess();
    expect(kotlin['declaration'], containsPair('path', groovySettings));
    expect(kotlin['declaration'], containsPair('declared_version', '2.4.20'));
    expect(
      kotlin['comparison'],
      containsPair('status', 'meets_reviewed_range'),
    );
  });

  test('keeps unknown applicability separate from literal declarations', () {
    write(kotlinSettings, settings());
    expect(
      assess()['comparison'],
      containsPair('status', 'applicability_unresolved'),
    );
    for (final content in [
      'android.builtInKotlin=external\n',
      'android.builtInKotlin=false\nandroid.builtInKotlin=true\n',
    ]) {
      write(properties, content);
      final kotlin = assess();
      expect(kotlin['built_in_kotlin'], isNot(contains('enabled')));
      expect(
        kotlin['comparison'],
        containsPair('status', 'applicability_unresolved'),
      );
    }
    write(properties, 'android.builtInKotlin=false\n');
    write(kotlinSettings, settings(agp: 'agpVersion'));
    expect(
      assess()['comparison'],
      containsPair('status', 'applicability_unresolved'),
    );
  });

  test('withholds dynamic and conflicting external versions', () {
    write(properties, 'android.builtInKotlin=false\n');
    write(kotlinSettings, settings(kgp: 'kotlinVersion'));
    var kotlin = assess();
    expect(kotlin['declaration'], containsPair('status', 'unresolved'));
    expect(kotlin['comparison'], isNot(contains('declared_version')));
    write(kotlinSettings, settings());
    write(groovySettings, '// Competing settings file.\n');
    kotlin = assess();
    expect(kotlin['declaration'], containsPair('status', 'conflicting'));
    expect(kotlin['comparison'], isNot(contains('declared_version')));
  });

  test('observes applied Kotlin and Groovy app plugin literals', () {
    write(kotlinSettings, settings());
    write(properties, 'android.builtInKotlin=false\n');
    write(kotlinApp, '''
plugins {
  id("com.android.application")
  id("org.jetbrains.kotlin.android")
}
''');
    var kotlin = assess();
    expect(
      kotlin['app_application'],
      allOf(
        containsPair('status', 'declared'),
        containsPair('path', kotlinApp),
      ),
    );
    final comparison = kotlin['comparison'];
    File(p.joinAll([root.path, ...kotlinApp.split('/')])).deleteSync();
    write(groovyApp, '''
plugins {
  id 'com.android.application'
  id 'kotlin-android'
}
''');
    kotlin = assess();
    expect(
      kotlin['app_application'],
      allOf(
        containsPair('status', 'declared'),
        containsPair('path', groovyApp),
      ),
    );
    expect(kotlin['comparison'], comparison);
  });

  test('keeps settings-only, commented and disabled app plugins distinct', () {
    write(kotlinSettings, settings());
    write(properties, 'android.builtInKotlin=false\n');
    write(kotlinApp, '''
plugins {
  id("com.android.application")
  // id("org.jetbrains.kotlin.android")
}
kotlin {
  compilerOptions {
    jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
  }
}
''');
    var kotlin = assess();
    expect(kotlin['declaration'], containsPair('declared_version', '2.4.20'));
    expect(kotlin['app_application'], containsPair('status', 'not_declared'));
    final comparison = kotlin['comparison'];
    write(kotlinApp, '''
plugins {
  id("org.jetbrains.kotlin.android") apply false
}
''');
    kotlin = assess();
    expect(kotlin['app_application'], containsPair('status', 'not_applied'));
    expect(kotlin['comparison'], comparison);
  });

  test('withholds app application evidence from aliases and dynamic apply', () {
    write(kotlinSettings, settings());
    write(properties, 'android.builtInKotlin=false\n');
    for (final declaration in [
      'alias(libs.plugins.kotlin.android)',
      'id("org.jetbrains.kotlin.android") apply choice',
    ]) {
      write(kotlinApp, 'plugins {\n  $declaration\n}\n');
      final kotlin = assess();
      expect(kotlin['app_application'], containsPair('status', 'unresolved'));
      expect(
        kotlin['comparison'],
        containsPair('status', 'meets_reviewed_range'),
      );
    }
  });

  test(
    'leaves linked Gradle properties outside the comparison',
    () {
      write(kotlinSettings, settings());
      write('linked.properties', 'android.builtInKotlin=false\n');
      final link = Link(p.join(root.path, 'android', 'gradle.properties'));
      final target = p.join(root.path, 'linked.properties');
      link.createSync(target);
      final kotlin = assess();
      expect(kotlin['built_in_kotlin'], containsPair('status', 'blocked_path'));
      expect(
        kotlin['comparison'],
        containsPair('status', 'applicability_unresolved'),
      );
      expect(link.targetSync(), target);
    },
    skip: Platform.isWindows
        ? 'Creating symlinks may require elevation.'
        : false,
  );
}
