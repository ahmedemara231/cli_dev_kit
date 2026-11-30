# Next tasks

1. **T-006c, C04 and C28 (phase 1).** Add explicit forbidden Dart export URI rules for architecture boundaries. Reuse the bounded directive parser and exact or lexical URI selectors. Verify direct and conditional exports, independent import behavior, source evidence, and inline, profile and managed declarations.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
