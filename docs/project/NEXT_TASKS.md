# Next tasks

1. **T-005ac, C13.19 (phase 4).** Implement compact exact feature catalog lookup through `inspect feature`. Reuse existing feature records. Verify scoped disambiguation, incomplete and unavailable catalog evidence, and no full specification or private context export.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
