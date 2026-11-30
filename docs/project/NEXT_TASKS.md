# Next tasks

1. **T-006d, C04 and C28 (phase 1).** Add deterministic inheritance checks for explicitly forbidden direct Dart superclass, interface and mixin names. Keep syntax evidence distinct from resolved identity or transitive ancestry. Reuse the bounded source scan and prove project, changed-only, profile and managed paths.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
