# Next tasks

1. **T-003w, C04 and C32 (phase 1).** Add `rule inspect ID VERSION` and `rule list --versions`. Verify exact label and hashed storage identity, report bounded partial catalog evidence, and preserve active rule listing, inspection and evaluation. Test malformed or linked records, deterministic order, no writes and redacted diagnostics.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
