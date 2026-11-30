# Next tasks

1. **T-005x, C13.14 (phase 4).** Reuse committed Git change evidence for one exact baseline captured at an observed clean revision. Compare only scoped committed candidates and preserve dirty current evidence, invalidation inputs, and unavailable or invalid provenance.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
