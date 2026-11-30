# Next tasks

1. **T-005m, C17 (phase 4).** Attach a clean, exact-base graph snapshot to committed Git impact. Report historical identities and dependents for removed and renamed sources as separate evidence. Verify matching and mismatched snapshot revisions, incomplete coverage and unchanged current impact.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
