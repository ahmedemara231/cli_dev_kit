# Next tasks

1. **T-002g, C03/C32 (phase 1).** Implement `skill add SOURCE` for exact project-local bundles with create-only installation under `.devkit/skills`. Reuse resource inventory, byte bounds and existing protected-path preflight. Preserve binary support files and publish the manifest last. Verify dry-run, existing conflicts and explicit configured discovery. Keep unattended replacement, remote synchronization and script execution pending. T-002f passed the local gate.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
