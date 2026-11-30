# Next tasks

1. **T-005t, C13.10 (phase 4).** Persist an optional immutable source fingerprint baseline. Use the guarded create pipeline, exact IDs, bounded schema validation and explicit partial capture status. Verify dry-run and digest parity, protected paths, and read-only inspection independent of active configuration.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
