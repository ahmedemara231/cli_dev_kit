# Security and privacy

DevKit runs with the invoking user's filesystem permissions. Use it from a trusted local project and review any profiles, templates, contracts, rules, or skills before importing them. Imported data grants no execution permissions. A custom template can produce arbitrary Dart text. Review generated source before compiling or executing it.

Write operations preflight every target, check both canonical project containment and protection rules, and reserve a new file exclusively. Existing file updates, automatic rollback, and unrestricted scripts are outside this release. Multi-file updates can be partial after a filesystem failure or interruption. Path checks are not an OS sandbox against hostile concurrent changes to directory entries or transitive dependencies read by the Dart analyzer.

The secret scan checks a bounded set of paths and selected file extensions for a small set of credential shapes. It emits rule IDs and locations without credential values. A clean scan may miss secrets. Retry skipped paths under an explicitly selected scope where appropriate. Keep tokens out of configs, API samples, feature specs, handoffs and command arguments. DevKit stores imported catalog and feature data locally. Review it before committing or sharing it.

Send suspected vulnerabilities privately to the repository owner with the affected version, relevant file, and expected behavior. Redact credentials and private project data from reports.
