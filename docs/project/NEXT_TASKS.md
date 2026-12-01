# Next tasks

1. **T-009a, C38 (ready).** Compare authoritative archive snapshots across supported hosts. Verify exact release provenance and unavailable host or architecture evidence before expanding the release acquisition batch.
2. **T-002s, C02 (ready).** Export an exact local profile as an importable manifest and verify protected destinations, deterministic content and no active pin changes.
3. Follow the full matrix for the recent profile updates and SDK constraint checkpoints.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
