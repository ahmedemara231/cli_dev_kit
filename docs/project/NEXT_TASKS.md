# Next tasks

1. **T-009d2, C38.5 (ready).** Attach pinned `material_ui` and `cupertino_ui` published changelogs to exact Flutter 3.50 release-range evidence and the read-only upgrade plan. Separate source review from observed project dependency and resolution evidence. T-009d1 verified the Android Gradle and AGP slice. T-009e is the combined §68 acceptance gate.
2. **T-011a, C52 (next independent bundle slice).** Inspect an explicitly selected normalized local profile bundle before installation. Verify version, digest, scope and collisions. T-002s is complete.
3. Follow the full matrix for the recent profile updates and SDK constraint checkpoints.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
