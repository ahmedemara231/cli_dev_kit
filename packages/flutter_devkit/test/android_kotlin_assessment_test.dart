import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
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

  Map<String, Object?> assessAndroid() {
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
    expect(
      (report['runtime_checks'] as List).map(
        (check) => (check as Map)['status'],
      ),
      everyElement('pending'),
    );
    final kotlin = report['kotlin_gradle_plugin'] as Map<String, Object?>;
    expect(kotlin['runtime_status'], 'pending');
    expect(kotlin['comparison'], containsPair('minimum', '2.4.10'));
    expect(kotlin['comparison'], containsPair('recommended', '2.4.20'));
    return report;
  }

  Map<String, Object?> assess() =>
      assessAndroid()['kotlin_gradle_plugin'] as Map<String, Object?>;

  const properties = 'android/gradle.properties';
  const wrapper = 'android/gradle/wrapper/gradle-wrapper.properties';
  const reviewedWrapper =
      'distributionUrl=https://services.gradle.org/distributions/gradle-9.5.0-bin.zip\n';
  const kotlinSettings = 'android/settings.gradle.kts';
  const groovySettings = 'android/settings.gradle';
  const kotlinApp = 'android/app/build.gradle.kts';
  const groovyApp = 'android/app/build.gradle';
  const catalog = 'android/gradle/libs.versions.toml';
  const kotlinAlias = 'alias(libs.plugins.kotlin.android)';
  const kotlinCatalog = '''
[versions]
kotlin = "2.3.10"

[plugins]
kotlin-android = { id = "org.jetbrains.kotlin.android", version.ref = "kotlin" }
android-application = { id = "com.android.application", version = "9.3.1" }
''';

  void appPlugins(String declarations, {String script = kotlinApp}) {
    write(script, 'plugins {\n$declarations\n}\n');
  }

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

  test('withholds app evidence for missing catalogs and dynamic apply', () {
    write(kotlinSettings, settings());
    write(properties, 'android.builtInKotlin=false\n');
    for (final declaration in [
      kotlinAlias,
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

  test('binds a literal app alias to the conventional catalog and version', () {
    write(kotlinSettings, settings());
    write(properties, 'android.builtInKotlin=false\n');
    write(catalog, kotlinCatalog);
    const app =
        '''
plugins {
  alias(libs.plugins.android.application)
  $kotlinAlias
}
''';
    write(kotlinApp, app);

    final kotlin = assess();
    expect(
      kotlin['app_application'],
      allOf([
        containsPair('status', 'declared'),
        containsPair('path', kotlinApp),
        containsPair('line', 3),
        containsPair('sha256', sha256.convert(utf8.encode(app)).toString()),
        containsPair('catalog_path', catalog),
        containsPair(
          'catalog_sha256',
          sha256.convert(utf8.encode(kotlinCatalog)).toString(),
        ),
        containsPair('catalog_alias', 'kotlin-android'),
        containsPair('plugin_id', 'org.jetbrains.kotlin.android'),
        containsPair('declared_version', '2.3.10'),
      ]),
    );
    expect(kotlin['declaration'], containsPair('declared_version', '2.4.20'));
    expect(
      kotlin['comparison'],
      allOf(
        containsPair('status', 'meets_reviewed_range'),
        containsPair('declared_version', '2.4.20'),
      ),
    );
  });

  test(
    'checks the app catalog range independently from the settings version',
    () {
      write(wrapper, reviewedWrapper);
      write(kotlinSettings, settings(kgp: '"2.4.21"'));
      write(properties, 'android.builtInKotlin=false\n');
      appPlugins('  $kotlinAlias');

      for (final (version, appStatus, assessmentStatus) in [
        ('2.4.9', 'below_required', 'review_required'),
        ('2.4.10', 'below_recommended', 'review_required'),
        ('2.4.20', 'meets_reviewed_range', 'observed'),
      ]) {
        write(catalog, kotlinCatalog.replaceFirst('2.3.10', version));

        final report = assessAndroid();

        expect(report['status'], assessmentStatus);
        expect(
          (report['checks'] as List).map((check) => (check as Map)['status']),
          everyElement('meets_reviewed_range'),
        );
        final kotlin = report['kotlin_gradle_plugin'] as Map;
        expect(
          kotlin['app_application'],
          containsPair('declared_version', version),
        );
        expect(
          kotlin['app_comparison'],
          allOf(
            containsPair('status', appStatus),
            containsPair('declared_version', version),
            containsPair('minimum', '2.4.10'),
            containsPair('recommended', '2.4.20'),
          ),
        );
        expect(
          kotlin['comparison'],
          allOf(
            containsPair('status', 'meets_reviewed_range'),
            containsPair('declared_version', '2.4.21'),
          ),
        );
      }

      write(kotlinSettings, settings(kgp: '"2.4.9"'));
      final report = assessAndroid();
      final kotlin = report['kotlin_gradle_plugin'] as Map;
      expect(report['status'], 'review_required');
      expect(kotlin['comparison'], containsPair('status', 'below_required'));
      expect(
        kotlin['app_comparison'],
        containsPair('status', 'meets_reviewed_range'),
      );
    },
  );

  test(
    'retains app catalog evidence without comparing an inapplicable version',
    () {
      write(wrapper, reviewedWrapper);
      write(kotlinSettings, settings());
      write(catalog, kotlinCatalog);

      for (final (apply, property, status) in [
        (' apply false', 'false', 'not_applied'),
        ('', 'true', 'built_in_kotlin_declared'),
        ('', 'dynamic', 'applicability_unresolved'),
      ]) {
        write(properties, 'android.builtInKotlin=$property\n');
        appPlugins('  $kotlinAlias$apply');

        final report = assessAndroid();

        expect(report['status'], isNot('review_required'));
        final kotlin = report['kotlin_gradle_plugin'] as Map;
        expect(
          kotlin['app_application'],
          containsPair('declared_version', '2.3.10'),
        );
        expect(kotlin['app_comparison'], containsPair('status', status));
        expect(kotlin['app_comparison'], isNot(contains('declared_version')));
      }
    },
  );

  test('omits app comparisons without a resolved catalog version', () {
    write(kotlinSettings, settings());
    write(properties, 'android.builtInKotlin=false\n');
    write(catalog, kotlinCatalog);

    for (final (declaration, application) in [
      ('alias(libs.plugins.unknown)', 'unresolved'),
      ('$kotlinAlias apply choice', 'unresolved'),
      ('id("org.jetbrains.kotlin.android")', 'declared'),
    ]) {
      appPlugins('  $declaration');
      final kotlin = assess();
      expect(kotlin['app_application'], containsPair('status', application));
      expect(kotlin['app_application'], isNot(contains('declared_version')));
      expect(kotlin, isNot(contains('app_comparison')));
      expect(kotlin['comparison'], containsPair('declared_version', '2.4.20'));
    }
  });

  test('normalizes version references and reports competing keys', () {
    write(kotlinSettings, settings());
    appPlugins('  $kotlinAlias');
    const plugin = '''
[plugins]
kotlin-android = { id = "org.jetbrains.kotlin.android", version.ref = "kotlin_version" }
''';
    const versions = '''
[versions]
kotlin-version = "2.3.10"
''';
    write(catalog, '$versions$plugin');
    expect(
      assess()['app_application'],
      allOf(
        containsPair('status', 'declared'),
        containsPair('declared_version', '2.3.10'),
      ),
    );

    write(catalog, '$versions\nkotlin_version = "2.4.20"\n$plugin');
    final application = assess()['app_application'];
    expect(application, containsPair('status', 'conflicting'));
    expect(application, isNot(contains('declared_version')));
  });

  test(
    'recognizes a Groovy app alias with an inline version and apply false',
    () {
      write(groovySettings, '// Conventional Gradle project settings.\n');
      write(catalog, '''
[plugins]
kotlin_android = { id = "org.jetbrains.kotlin.android", version = "2.4.10" }
''');
      appPlugins('  $kotlinAlias apply false', script: groovyApp);

      expect(
        assess()['app_application'],
        allOf(
          containsPair('status', 'not_applied'),
          containsPair('path', groovyApp),
          containsPair('catalog_alias', 'kotlin_android'),
          containsPair('declared_version', '2.4.10'),
        ),
      );
    },
  );

  test('keeps known non-Kotlin aliases separate from unknown accessors', () {
    write(kotlinSettings, settings());
    write(catalog, kotlinCatalog);
    appPlugins('  alias(libs.plugins.android.application)');
    expect(assess()['app_application'], containsPair('status', 'not_declared'));

    appPlugins('  $kotlinAlias\n  alias(libs.plugins.unknown)');
    expect(assess()['app_application'], containsPair('status', 'unresolved'));
  });

  test('detects competing Kotlin declarations and normalized aliases', () {
    write(kotlinSettings, settings());
    write(catalog, kotlinCatalog);
    appPlugins('  $kotlinAlias\n  id("org.jetbrains.kotlin.android")');
    expect(assess()['app_application'], containsPair('status', 'conflicting'));

    appPlugins('  $kotlinAlias');
    write(catalog, '''$kotlinCatalog
kotlin_android = { id = "org.jetbrains.kotlin.android", version = "2.4.20" }
''');
    final application = assess()['app_application'];
    expect(application, containsPair('status', 'conflicting'));
    expect(application, isNot(contains('declared_version')));
  });

  test('keeps custom and dynamic app accessors unresolved', () {
    write(kotlinSettings, settings());
    write(catalog, '''$kotlinCatalog
kotlin-class = { id = "org.jetbrains.kotlin.android", version = "2.4.20" }
''');
    for (final declaration in [
      'alias(customLibs.plugins.kotlin.android)',
      'alias(libs.plugins.kotlin.android.get())',
      'alias libs.plugins.kotlin.android',
      'alias(libs.plugins.kotlin.class)',
      '$kotlinAlias apply choice',
    ]) {
      appPlugins('  $declaration');
      final application = assess()['app_application'];
      expect(application, containsPair('status', 'unresolved'));
      expect(application, isNot(contains('declared_version')));
    }
  });

  test(
    'withholds catalog evidence when settings override the libs extension',
    () {
      write(kotlinSettings, '''${settings()}
dependencyResolutionManagement {
  defaultLibrariesExtensionName = "customLibs"
}
''');
      write(catalog, kotlinCatalog);
      appPlugins('  $kotlinAlias');

      final application = assess()['app_application'];
      expect(application, containsPair('status', 'unresolved'));
      expect(application, isNot(contains('declared_version')));
    },
  );

  test('does not bind an Android catalog without Android settings', () {
    write('settings.gradle.kts', 'include(":android:app")\n');
    write(
      'gradle/libs.versions.toml',
      kotlinCatalog.replaceAll('2.3.10', '2.4.20'),
    );
    write(catalog, kotlinCatalog);
    appPlugins('  $kotlinAlias');

    final application = assess()['app_application'];
    expect(application, containsPair('status', 'unresolved'));
    expect(application, isNot(contains('declared_version')));
  });

  test(
    'does not use catalogs outside the Android Gradle root or version bounds',
    () {
      write(kotlinSettings, settings());
      write('gradle/libs.versions.toml', kotlinCatalog);
      appPlugins('  $kotlinAlias');
      expect(assess()['app_application'], containsPair('status', 'unresolved'));

      for (final contents in [
        '[plugins\nkotlin-android = "2.4.20"',
        '''
[plugins]
kotlin-android = { id = "org.jetbrains.kotlin.android", version.ref = "absent" }
''',
        '''
[versions]
kotlin = { strictly = "[2.4, 3.0[", prefer = "2.4.20" }

[plugins]
kotlin-android = { id = "org.jetbrains.kotlin.android", version.ref = "kotlin" }
''',
        '$kotlinCatalog\n# ${'x' * (64 * 1024)}',
      ]) {
        write(catalog, contents);
        final application = assess()['app_application'];
        expect(application, containsPair('status', 'unresolved'));
        expect(application, isNot(contains('declared_version')));
      }
    },
  );

  test(
    'does not resolve a symlinked catalog',
    () {
      write(kotlinSettings, settings());
      write('fixture.toml', kotlinCatalog);
      final link = Link(p.joinAll([root.path, ...catalog.split('/')]));
      final target = p.join(root.path, 'fixture.toml');
      link.createSync(target, recursive: true);
      appPlugins('  $kotlinAlias');

      final application = assess()['app_application'];
      expect(application, containsPair('status', 'unresolved'));
      expect(application, isNot(contains('declared_version')));
      expect(link.targetSync(), target);
    },
    skip: Platform.isWindows
        ? 'Creating symlinks may require elevation.'
        : false,
  );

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
