# Next tasks

1. **T-009b, C38.3 (ready).** Explicitly acquire a bounded official host archive and persist replayable provenance. Verify offline refusal, malformed sources and safe create-only cache behavior.
2. **T-002s, C02 (ready).** Export an exact local profile as an importable manifest and verify protected destinations, deterministic content and no active pin changes.
3. Follow the full matrix for the recent profile updates and SDK constraint checkpoints.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
