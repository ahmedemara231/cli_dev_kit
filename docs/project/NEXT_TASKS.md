# Next tasks

1. **T-005w, C13.13 (phase 4).** Record opt-in scoped Git provenance in immutable source fingerprint baselines. Reuse the observed Git revision service. Verify comparable clean revision, dirty and unavailable evidence, stable dry-run digests and inspection of earlier records.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
