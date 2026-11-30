# Next tasks

1. **T-001e, §§90/98.** Capture actual fixture Web output and check CI. Use `dart run integration_test/flutter_smoke.dart --build-web` with Flutter 3.50.1.
2. **T-002c, C03/C14.** Verify a bounded front matter reader with `dart test test/guidance_test.dart` and integrated analysis.
3. **T-003c, C36/C32.** Implement owned-create evidence and concurrency/recovery without deleting files whose ownership cannot be established.
4. **T-003d, C06/C14.** Select applicable accepted, unsuperseded ADRs in feature context after defining reference authority.

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
