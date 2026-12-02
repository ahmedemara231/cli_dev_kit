# Next tasks

1. **T-009e16, C38.5.** Attach an explicitly selected package interval to the offline Flutter upgrade plan. Verify the interval baseline against the observed lockfile package version and source, retain per-version archive and changelog gaps, and preserve pending target dependency resolution and local file bytes.
2. **T-009e, C38.1, C38.4 and C38.5.** The first combined inspection and planning gate passed at 63312c8, including explicit missing cases. Each reviewed SDK row still has unclassified content. Exact package archive capture is available and reviewed package change classification covers three curated design sources. Reconcile applicable changes and remaining source gaps before closing C38.
3. **T-006i, C22.1.** Detect potential unused messages from an explicitly selected Dart scope and verified generated accessor references. Preserve files and report unresolved and out-of-scope usage limits.
4. **T-011c, C52.1 and C52.2.** Preview exact local bundle installation with reviewed digests and conflict evidence. Verify local catalog and resource destinations, effective protection and zero writes. Installation and activation still require separate steps.
5. Follow the full matrix for the current checkpoint and native regressions. All four jobs passed for the corrected Flutter localization checkpoint at 7775517.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
