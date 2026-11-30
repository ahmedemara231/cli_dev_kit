# Next tasks

## T-001 — Reproduce baseline and address the first verified foundation gap

Ready after T-000 is visible on GitHub. Use Dart 3.14.1, matching `.github/workflows/flutter-devkit-checks.yml`. From `packages/flutter_devkit` run:

```sh
dart pub get --enforce-lockfile
dart format --output=none --set-exit-if-changed bin lib test integration_test
dart analyze --fatal-infos
dart test
```

Inspect `lib/src/changes.dart`, the mutation entry points in `lib/src/cli.dart`, and the relevant tests for §§9, 57, 62, 66 and 88. Prefer a verified defect or missing behavior with a scoped regression test. Track actual outcomes under C01, C32, C36 and E21 as applicable. Then checkpoint and verify the remote ref.

In parallel after T-000, review disjoint existing profile/guidance and local API-contract boundaries for one dependency-ready improvement per slice. Assign each worker owned paths, a scoped test, and a stop condition. The coordinator owns shared interfaces, registry, handoff and checkpoints.
