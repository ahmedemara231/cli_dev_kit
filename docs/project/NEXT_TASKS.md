# Next tasks

1. **T-003i, C06 and C04 (phase 5).** Extend `decision inspect ID --verify-links` to resolve exact rule IDs through the effective rule catalog used by `rule inspect`. Keep lookups read-only and return scoped, redacted evidence. Test profile defaults, project overrides, missing and invalid references, malformed records, and unchanged default inspection.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
