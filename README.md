# Base

Flutter starter with shared CRUD, navigation, storage, widgets, Arabic and English localization, and the Sokoun dependency and plugin versions.

## Flutter DevKit CLI

The standalone Dart CLI lives in [packages/flutter_devkit](packages/flutter_devkit/README.md).

## Run

Use Flutter 3.44 or newer with the compatible Dart SDK. Start an Android device or open the project from macOS to run on iOS.

```sh
flutter pub get
flutter run
```

The home screen works before you configure an API. To use relative request paths, launch with your backend URL:

```sh
flutter run --dart-define=API_BASE_URL=https://api.example.com/v1/
```

Resolve `NetworkService` from the shared service locator. It accepts typed mappers and a `CancelToken` on each request. Use `UserCubit.setUserLoggedIn` with the user and Bearer token to start a persistent session, and `UserCubit.logout` to clear the token and account cache. Handle `UnauthorizedException` in your app's authentication flow.

## Translations and generated code

Edit `assets/translations/lang.json`. Regenerate the locale JSON files and locale getters after editing it.

```sh
dart run generate/strings/main.dart
dart run build_runner build --delete-conflicting-outputs
flutter analyze
flutter test
```

Pass `--watch` to the translation generator for continuous generation.

## Plugins

The local `property_capture`, `pagify`, and `voice_note_kit` dependencies are included in the repository. The fresh mobile projects use `com.example.base` as the starter identifier. Configure your own identifiers and platform settings before enabling integrations such as Firebase, Facebook or Google sign-in, Maps, or AppsFlyer.
