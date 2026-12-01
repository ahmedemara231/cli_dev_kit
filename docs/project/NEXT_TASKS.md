# Next tasks

1. **T-009d, C38.5 (ready).** Attach version-relevant package changelogs and official native toolchain compatibility material with dated digests, classification and exact gaps. Use the release capture and replay boundaries from T-009c2b and the existing target project constraint observations. Verify complete and incomplete source range paths. T-009e is the combined §68 acceptance gate.
2. **T-002s, C02 (ready).** Export an exact local profile as an importable manifest and verify protected destinations, deterministic content and no active pin changes.
3. Follow the full matrix for the recent profile updates and SDK constraint checkpoints.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
