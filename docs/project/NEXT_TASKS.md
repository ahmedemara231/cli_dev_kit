# Next tasks

1. **T-005am, C13.29 (phase 4).** Add an opt-in source baseline binding to a new resolved graph capture. Check the exact clean Git revision, configured roots, complete source membership and recorded bytes around analysis. Persist the baseline ID and digest with compatible snapshot reads. Verify refused captures on drift and unchanged default behavior.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
