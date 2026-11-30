# Next tasks

1. **T-003g, C06/C31 (phase 5).** Implement read-only `feature plan SCOPE NAME` from the exact recorded specification. Reuse T-003d’s applicable ADR selection, provenance and redaction. Include effective accepted decisions and rejected alternatives as planning evidence and show pending feature work. Preserve export and MCP contracts. Test supersession, authority limits, redaction and absence of writes.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
