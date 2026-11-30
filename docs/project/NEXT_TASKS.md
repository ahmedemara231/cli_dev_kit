# Next tasks

1. **T-003h, C06 (phase 5).** Add opt-in read-only link evidence to `decision inspect ID`. Resolve exact recorded feature identities and related ADR IDs through their existing project catalogs. Report missing records, unsupported link namespaces and invalid scope distinctly. Preserve default inspection and applicability rules. Test closed and partial output and absence of writes.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
