# Next tasks

1. **T-001j, C01.9 (phase 1).** Treat EOF before a confirmed line in terminal initialization as interruption. Leave configuration untouched, retain explicit Enter-to-skip behavior, and verify empty and partial EOF, split line terminators and unattended execution.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
