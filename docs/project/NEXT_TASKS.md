# Next tasks

1. **T-002m, C02.7 (phase 1, native CI pending).** Verify reviewed profile application on macOS and Windows in the configuration suite. Check exact digests, byte-preserving YAML edits, and retained private original.
2. **T-002o, C02.9 (phase 1, native CI pending).** Verify the reviewed profile update on macOS and Windows with stale approval, exact bytes and retained backup.
3. **T-002p, C02.1 and C02.2 (phase 1).** Add and verify an optional local profile Dart SDK constraint through the profile catalog and selection preview.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
