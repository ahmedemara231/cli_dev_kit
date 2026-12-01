# Next tasks

1. **T-001m, C01.12 (phase 1).** Build the guarded `config edit --from PATH --dry-run` preview against exact active and candidate bytes. Verify safe scope, full candidate settings, original effective protections, unchanged detection, no content disclosure and no writes. Actual replacement is a separate guarded step.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
