# Next tasks

1. **T-009e61, C38.5.** Use the real pinned Flutter 3.50.1 toolchain to resolve independent baseline and candidate fixtures for flutter_svg 2.2.3–2.2.4. Compare exact archive, package, SDK and lockfile evidence in the read-only plan. Reuse the official T-009e59 captures. Use the existing Flutter CI lane if local SDK acquisition is unavailable.
2. **T-009e, C38.1, C38.4 and C38.5.** The first combined gate at 63312c8 verified explicit missing cases. Four Flutter patch rows, three Dart patch rows and the exact Dart 3.14.0 changelog now have reconciled line evidence. Flutter 3.50.0 exact note classification is verified. Broader guidance, project applicability and the full closure gate remain open.
3. **T-006i, C22.1.** Detect potential unused messages from an explicitly selected Dart scope and verified generated accessor references. Preserve files and report unresolved and out-of-scope usage limits.
4. **T-011c, C52.1 and C52.2.** Preview exact local bundle installation with reviewed digests and conflict evidence. Verify local catalog and resource destinations, effective protection and zero writes. Installation and activation still require separate steps.
5. Follow the full matrix for the current checkpoint and native regressions. All four jobs passed for the corrected Flutter localization checkpoint at 7775517.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
