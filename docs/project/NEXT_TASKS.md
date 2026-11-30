# Next tasks

1. **T-006a, C04 and C28 (phase 1).** Add explicit lexical URI prefix selectors to `forbidden_imports` for package namespace boundaries. Preserve exact matching and bounded source evidence. Verify mixed exact and prefix selectors, conditional imports, deduplicated findings and shared profile and managed validators.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
