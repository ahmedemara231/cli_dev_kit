# Continuation handoff

Resume from [`codex/flutter-devkit`](https://github.com/ahmedemara231/cli_dev_kit/tree/codex/flutter-devkit), tracked by [PR #1](https://github.com/ahmedemara231/cli_dev_kit/pull/1). Compare the head with `git ls-remote origin refs/heads/codex/flutter-devkit refs/pull/1/head`. T-000 is `c1cf06c`. The latest checkpoint subject names its task.

Resume at T-003s in phase 2, developer-guided template extraction. T-003n through T-003r added feature schema checks, v2 provenance, migration candidates, profile comparison and bounded feature documents. T-003l and T-003m added effective custom template inventory, inspection and validation. T-003h through T-003k added opt-in ADR link checks. See [progress](PROGRESS.md) for the slice history and the three progress measurements. Scenario A and Linux activation are verified in T-012b.

Read [Appendix C](MASTER_SPECIFICATION.md#appendix-c--cross-agent-continuation-protocol-second-account-or-new-session), [verification](VERIFICATION_REPORT.md), [blockers](BLOCKERS.md) and the [next-task queue](NEXT_TASKS.md). Work in `packages/flutter_devkit/`. Keep the Flutter starter, separate confidential inputs, and `main` outside this work. The owner approved public persistence of the complete specification and execution instructions on this implementation branch.

All four CI checks passed at `37fc99eafc4bda0b8b7e3f8d67e330d997e87e41`. T-003r passed format, fatal-info analysis and all 289 Dart tests locally. The detached Flutter 3.50.1 starter still requires tracked lockfile migration and native Android and iOS runtime verification. See the [verification report](VERIFICATION_REPORT.md) and [blockers](BLOCKERS.md) for exact evidence and input requirements.
