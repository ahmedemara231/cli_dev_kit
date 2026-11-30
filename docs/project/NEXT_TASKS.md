# Next tasks

1. **T-003k, C06, C11 and C12 (phase 5).** Resolve exact file-backed template paths declared by effective custom generators. Test pinned defaults and project overrides, file scope, missing and unsafe targets, and read-only behavior. Logical template IDs without exact registrations remain unresolved pending the canonical template registry.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
