# Next tasks

1. **T-005ar, C13.34 (phase 4).** Compare the bounded live scoped inventory with the exact persisted source refresh around graph preview and save. Catch unexpected ignored Dart additions, missing roots, unsafe and incomplete inventory together with changed and reappeared sources. Preserve selected-only analysis when no graph is requested.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
