# Next tasks

1. **T-009d, C38.5 (active).** Attach version-relevant package changelogs and official native toolchain compatibility material with dated digests, classification and exact gaps. Start with revision-pinned Android Gradle and AGP sources. Use the release capture and replay boundaries from T-009c2b and the existing target project constraint observations. Verify complete and incomplete source range paths. T-009e is the combined §68 acceptance gate.
2. **T-011a, C52 (next independent bundle slice).** Inspect an explicitly selected normalized local profile bundle before installation. Verify version, digest, scope and collisions. T-002s is complete.
3. Follow the full matrix for the recent profile updates and SDK constraint checkpoints.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
