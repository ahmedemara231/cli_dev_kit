# Next tasks

1. **T-009e1, C38.4 (ready).** Reconcile each observed Flutter and Dart release with reviewed findings and captured sources. Show inventory-only Dart rows, absent sources, unavailable exact sections and unclassified or truncated content. Preserve existing archive availability semantics. T-009d1 verified scoped Android policy. T-009d2 verified reviewed standalone package sources. The combined T-009e gate still needs broader official breaking and migration sources and applicable package and native coverage.
2. **T-011a, C52 (next independent bundle slice).** Inspect an explicitly selected normalized local profile bundle before installation. Verify version, digest, scope and collisions. T-002s is complete.
3. Follow the full matrix for the recent profile updates and SDK constraint checkpoints.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
