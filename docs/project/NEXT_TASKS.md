# Next tasks

1. **T-003l, C12 and C11 (phase 2).** Add `template list` for effective custom generator sources. List exact generator identity, inline or file-backed source, and scoped file evidence without opening or rendering templates. Verify profile override behavior, missing input, no writes, and informative scope when the catalog is empty.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
