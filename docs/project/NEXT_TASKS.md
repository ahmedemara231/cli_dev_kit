# Next tasks

1. **T-003z, C04 and C28 (phase 1).** Add a deterministic `forbidden_imports` validator for configured exact URI strings in scoped Dart source. Parse imports and conditional alternatives, report unavailable evidence, preserve existing rule severity and check normal inline, profile and managed declarations.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
