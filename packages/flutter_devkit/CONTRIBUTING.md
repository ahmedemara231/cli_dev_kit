# Contributing

Use Dart 3.13 or newer. Run the dependency install, format check, analysis, and tests before submitting a change.

```sh
dart pub get
dart format --output=none --set-exit-if-changed bin lib test integration_test
dart analyze --fatal-infos
dart test --reporter expanded
```

For Flutter generation, also run `dart run integration_test/flutter_smoke.dart` using Flutter 3.50.1. Keep examples independently authored and deterministic. Include regression coverage for changed file, config, or CLI behavior.

The owner reserved the package-release and license decisions.
