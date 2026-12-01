# Next tasks

1. **T-002m, C02.7 (phase 1, native CI pending).** Verify reviewed profile application on macOS and Windows in the configuration suite. Check exact digests, byte-preserving YAML edits, and retained private original.
2. **T-002n, C02.1 (phase 1).** Preview an explicit newer exact installed version of the active pinned profile. Reuse profile comparison and guarded selection evidence.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
