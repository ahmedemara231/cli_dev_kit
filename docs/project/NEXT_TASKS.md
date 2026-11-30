# Next tasks

1. **T-005aj, C13.26 (phase 4).** Reanalyze only affected scoped Dart candidates from an eligible resolved refresh plan. Check current clean Git provenance, configured roots and recorded fingerprint evidence around analysis. Report affected scope and separate any pending graph merge or full rebuild.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
