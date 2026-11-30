# Next tasks

1. **T-001c, C36/C47/E25.** Check current PR matrix and run `dart run integration_test/flutter_smoke.dart --build-web` on Flutter 3.50.1. Record current jobs and diagnose any remaining regression.
2. **T-002b, C03/C04.** Implement safe read-only `skill inspect` and `rule inspect` using existing local guidance inventory. Verify real CLI paths and failure cases against §§12–13.
3. **T-003a, C06.** Add versioned project-local ADR discovery and query before tying it into feature context. See §61.

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
