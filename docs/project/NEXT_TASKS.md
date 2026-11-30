# Next tasks

1. **T-003j, C06 and C03 (phase 5).** Resolve exact active local `SKILL.md` paths in `decision inspect ID --verify-links`, using the same configured or default selection and manifest validation as `skill inspect`. Check missing, malformed, unselected and linked paths. Verify that inspection discloses no body or resource content, changes no files and leaves decision applicability unchanged.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
