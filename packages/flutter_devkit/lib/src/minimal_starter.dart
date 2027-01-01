import 'dart:io';

import 'package:analyzer/dart/ast/token.dart';

import 'project.dart';

/// Plans the optional starter only for a new design and localization surface.
/// The normal CLI create path handles formatting, protection and publication.
Map<String, String> minimalStarter(
  Project project,
  Map<String, dynamic> config,
) {
  if (config['profile'] != 'minimal' || config['profile_version'] != null) {
    throw const FormatException(
      'The starter requires the active built-in minimal profile.',
    );
  }
  final manifest = readYamlObject(
    File(project.resolve('pubspec.yaml')),
    boundExpandedText: true,
  );
  final package = manifest['name'];
  if (package is! String ||
      const {
        'flutter',
        'flutter_test',
        'flutter_localizations',
        'intl',
      }.contains(package) ||
      (Keyword.keywords[package]?.isReservedWord ?? false) ||
      !RegExp(r'^[a-z_][a-z0-9_]{0,63}(?![\s\S])').hasMatch(package)) {
    throw const FormatException(
      'Expected a Dart package name in pubspec.yaml.',
    );
  }
  final runtime = manifest['dependencies'];
  final development = manifest['dev_dependencies'];
  if (runtime case {'flutter': {'sdk': 'flutter'}}) {
    if (runtime.containsKey('easy_localization') ||
        runtime.containsKey('slang') ||
        manifest.containsKey('flutter_intl')) {
      throw const FormatException(
        'Reuse the existing localization setup instead of adding an ARB starter.',
      );
    }
  } else {
    throw const FormatException(
      'Declare flutter from the Flutter SDK in dependencies.',
    );
  }
  if (development is! Map ||
      development['flutter_test'] is! Map ||
      development['flutter_test']['sdk'] != 'flutter') {
    throw const FormatException(
      'Declare flutter_test from the Flutter SDK in dev_dependencies.',
    );
  }
  for (final path in const [
    'lib/l10n',
    'lib/design',
    '.devkit/design',
    'lib/src/l10n',
    'lib/i18n',
    'assets/translations',
    'lib/theme',
  ]) {
    if (FileSystemEntity.typeSync(project.resolve(path), followLinks: false) !=
        FileSystemEntityType.notFound) {
      throw FormatException(
        'Existing infrastructure at $path. Reuse it before scaffolding.',
      );
    }
  }
  return {
    'l10n.yaml': '''arb-dir: lib/l10n
template-arb-file: app_en.arb
output-localization-file: app_localizations.dart
''',
    'lib/l10n/app_en.arb': '''{
  "@@locale": "en",
  "emptyList": "No items yet.",
  "@emptyList": {"description": "Shown after loading an empty list."},
  "loadError": "Could not load items.",
  "@loadError": {"description": "Public error text without diagnostics."},
  "retry": "Retry",
  "@retry": {"description": "Action to repeat a failed request."}
}
''',
    'lib/design/app_tokens.dart': _tokens,
    'test/app_tokens_test.dart':
        """import 'package:$package/design/app_tokens.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('page margins adapt at the configured breakpoint', () {
    const tokens = AppTokens();
    expect(tokens.pageInsets(tokens.wideWidth - 1).horizontal, tokens.gap * 4);
    expect(tokens.pageInsets(tokens.wideWidth).horizontal, tokens.gap * 8);
    expect(tokens.pageInsets(tokens.wideWidth).vertical, tokens.gap * 4);
    expect(tokens.cardCorners.topRight, Radius.circular(tokens.radius));
  });
}
""",
    'DEVKIT_STARTER.md': _guide,
  };
}

const _tokens = '''
import 'package:flutter/widgets.dart';

/// Override these values to match your app's design system.
class AppTokens {
  const AppTokens({this.gap = 8, this.radius = 12, this.wideWidth = 600})
      : assert(gap >= 0), assert(radius >= 0), assert(wideWidth > 0);

  final double gap;
  final double radius;
  final double wideWidth;

  EdgeInsets pageInsets(double width) => EdgeInsets.symmetric(
    horizontal: gap * (width >= wideWidth ? 4 : 2),
    vertical: gap * 2,
  );

  BorderRadius get cardCorners => BorderRadius.circular(radius);
}
''';

const _guide = '''
# Minimal Flutter starter

The starter leaves your app entrypoint, dependencies and routes unchanged.

## Layout

Import `lib/design/app_tokens.dart` and pass
`const AppTokens().pageInsets(MediaQuery.sizeOf(context).width)` to
`Padding`. Use `cardCorners` for rounded containers. Adapt gap, radius and
wideWidth together with the tests in `test/app_tokens_test.dart`. Use
your theme for colors and typography.

## Localized labels

1. Review the English examples in `lib/l10n/app_en.arb`. Add a matching
   catalog for each supported locale. Keep keys and placeholders consistent.
   With only English present, validation reports target_catalogs_missing
   (exit 4) until you add a target catalog.
2. Run `devkit l10n validate`. Check translations with `devkit l10n missing`.
3. In pubspec.yaml, declare flutter_localizations from the Flutter SDK and a
   compatible intl dependency. Set generate to true under flutter.
4. Run `flutter pub get` and `flutter gen-l10n`. Import
   `lib/l10n/app_localizations.dart` from your app. Set the app's
   localizationsDelegates and supportedLocales from AppLocalizations.
5. In a descendant widget, use `AppLocalizations.of(context)!.retry`,
   `emptyList` and `loadError` for the matching states. Review the UI in
   each locale and replace any remaining literal labels.

Flutter 3.50.1 generates two deprecated SDK delegates. Review the generated
file after upgrading. Flutter 3.50.2 can use a declared standalone Material
or Cupertino package for these delegates. Keep the SDK-generated code
separate from changes to your source catalogs.

## Generate and verify

Preview `devkit make screen catalog --dry-run`. Omit the flag to create
`lib/screen/catalog_screen.dart`. Supply the title and body and register
the screen in your navigation. Use `devkit make list` for other generators.
For API-backed lists and forms, import a reviewed local OpenAPI contract,
select its operation and bind the generated callbacks to your data source.

Run `flutter analyze` and `flutter test`. Replace skipped scaffolds with
feature assertions and check loading, empty, retry and success states.
''';
