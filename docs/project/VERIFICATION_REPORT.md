# Verification report

| Evidence | Scope | Result |
| --- | --- | --- |
| T-000/Git | `git fetch --prune origin`, `git status --short --branch`, `git rev-list --left-right --count HEAD...@{upstream}` | Clean checkout and zero commits on either side at baseline `29ca1f0`. |
| T-000/remote | `git ls-remote origin refs/heads/main refs/heads/codex/flutter-devkit refs/pull/1/head` | Initial implementation branch and PR both pointed to `29ca1f0`. Main pointed to `62e7d92`. |
| T-000/spec | `cmp` with the supplied Markdown and a Python YAML/heading audit | Byte-identical master, 100 numbered sections, 88 unique IDs, all indexed existing code/test paths present. |
| T-000/publication review | Review the attached text and check common credential token and private-key shapes | No credential matches. Owner approved public persistence of the two instructions documents on the implementation branch. |

| T-001/Dart baseline | Linux x64, Dart 3.14.1, source `c1cf06c`. `dart pub get --enforce-lockfile`, `dart format --output=none --set-exit-if-changed bin lib test integration_test`, `dart analyze --fatal-infos`, `dart test --reporter expanded` | All exit 0. 38 files required no formatting, no analyzer issues, 116 tests passed. |
| T-001/Git-inventory | Linux x64, Dart 3.14.1. Targeted `dart format`, `dart analyze --fatal-infos lib/src/maintenance.dart test/maintenance_test.dart`, and `dart test test/maintenance_test.dart --reporter expanded` | All exit 0. Eight tests passed including ahead, behind, diverged, gone, and configured filter rejection. Source and tests are in checkpoint T-001. |
| T-001/CI baseline | [GitHub Actions run 46327582349](https://github.com/ahmedemara231/cli_dev_kit/actions/runs/46327582349) | Two Git fixture failures on each Dart runner. Linux Flutter smoke failed analysis on generated `use_null_aware_elements` lint. New checks must be inspected independently. |
| T-001b/Form-generator | Linux x64, Dart 3.14.1. Scoped format, fatal-info analysis, and `dart test test/contracts_test.dart`. | Nine tests passed. Generated Dart parsed in Dart 3.9 language mode. Flutter smoke and updated CI results are pending. |
| T-002a/Profile-validation | Linux x64, Dart 3.14.1. Scoped format and fatal-info analysis, `dart test test/profiles_test.dart test/cli_workflow_test.dart --reporter expanded`. | 17 tests passed. Successful validation does not create files. Bad configuration blocks the active validation without blocking inspection of a separately selected exact record. |
| T-004a/Effective-parameters | Linux x64, Dart 3.14.1. Scoped format and fatal-info analysis. `dart test test/contract_catalog_test.dart test/contracts_test.dart --reporter expanded`. | 20 tests passed. The regression failed before the fix. Local refs resolve overrides without exposing remote references or suppressing unresolved parameters. |
