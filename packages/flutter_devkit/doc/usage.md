# DevKit usage

## Profiles and local generators

The built-in `minimal` profile uses simple folders under `lib/`. It exposes Flutter generators when the project already declares the Flutter SDK. It selects the separate `material_ui` package when declared, otherwise the Flutter SDK's bundled Material library. Dart test scaffolds require a test dependency and are explicitly skipped until a real case is supplied. Run `devkit make list` for the compatible types. State-management-specific generators require a project template.

Use another profile ID to supply a custom set of types. This profile groups project directives in `devkit.yaml`.

```yaml
schema_version: 1
profile: vertical_slice
infrastructure_roots: [lib/shared]
protected_paths: [lib/platform]
generators:
  command_receipt:
    content: |
      final class {{class_name}}Receipt {
        const {{class_name}}Receipt(this.id);
        final String id;
      }
    output: 'lib/commands/{{name}}'
    naming: '{{name}}_receipt.dart'
```

Run `devkit make command_receipt logout`. A definition may use `template: path/to/template.dart.txt` instead of `content`. Declare optional string defaults or required null values in `variables`; supply them with repeated `--var KEY=VALUE`. The available identity placeholders are `name`, `class_name`, `camel_name`, and `feature_path`. Rendering produces one Dart file and uses literal substitutions. Template hooks are outside the supported format.

Use `devkit template extract lib/receipt.dart templates/receipt.dart.txt --replace class_name=Receipt --dry-run` to preview extraction from a project-local Dart file. Repeat `--replace NAME=LITERAL` to select more exact text. Matches are taken left to right and the longest literal wins when two start at the same position. Each requested literal must be selected at least once. Source and output are limited to 16 MiB. Extraction refuses existing template syntax and known credential shapes. Review the output before using it as a custom generator template.

Use `devkit template create templates/receipt.dart.txt --from-skills receipts --example examples/receipt.dart --replace class_name=Receipt` to start from one Dart example in a selected skill. Add `--skill-version VERSION` for an exact installed version, or omit it to use the active skill. The same literal replacement, source safety, create-only and dry-run behavior applies.

To reuse a local profile manifest, use `profile import profile.yaml`, then pin it in a new project with `init --profile ID --profile-version VERSION`. Existing projects can explicitly set `profile` and `profile_version` in `devkit.yaml`. A manifest requires `schema_version: 1`, `id` and an exact semantic `version`. It can supply inline generators, rules, and protected paths. The project can override named definitions and add protected paths. Imported protection and existing project protection both apply. Catalog entries are immutable. A profile version is selected only when explicitly pinned.

Use `profile create ID VERSION OUTPUT` to write an editable local manifest
with an exact version. Choose a YAML or JSON output and use `--dry-run` to
preview the target and digest. Use `profile import OUTPUT` to install it.
Use `profile export ID VERSION OUTPUT` to export one installed version as a
deterministic YAML-compatible JSON manifest. Export supports `--dry-run` and
uses create-only output outside the profile catalog. Import the manifest in
the destination project and copy any separately referenced resources.

Use `profile inspect-bundle FILE` to check a YAML or JSON bundle descriptor.
Set `schema_version` to 1, supply a `profile` mapping with `path` and
`sha256`, and list `resources` with the same fields. The resource list can
be empty. Optional `license` text is self-declared. Each path is relative to
the descriptor's directory and each digest is lowercase SHA-256 of the exact
member bytes. Paths must remain within the selected project and cannot cross
symbolic links. Up to 128 resources and 16 MiB of member bytes are accepted.
The command reports the exact catalog destination and returns exit 4 if
it is occupied. Inspection leaves the project unchanged.

Use `profile export-bundle ID VERSION OUTPUT` to prepare a local bundle for
an exact installed profile. Choose a new descriptor path ending in
`.json`, `.yaml` or `.yml`. Each repeated `--resource PATH` selects a
project-relative file, and its exact bytes are copied at the same relative
path under the descriptor's directory. The normalized manifest is
`profile.json`. Supply `--license ID` for self-declared license metadata
and `--dry-run` to preview output paths and the descriptor digest.
Export respects effective protected paths and rejects occupied destinations
and recognized credential shapes. It writes the descriptor after the member
files. A failed write can leave earlier files for review.

Run `profile validate` to check the active profile with project overrides, or `profile validate ID VERSION` to check one installed record independently of project settings. Both modes validate definitions without writing files, rendering templates, or evaluating rules against application code.

Local profile manifests can declare `dart_sdk` as a semantic version
constraint, such as `">=3.13.0 <4.0.0"`. Profile validation and selection
report whether the running Dart SDK satisfies it. Compatibility evidence
is advisory and the profile remains explicitly selected. An optional
`flutter_sdk` constraint uses the observed Flutter SDK cache. When only a
project pin is available, compatibility is reported as unavailable.

## Skills, rules and evidence

Skill manifests can be in `skills/`, `.devkit/skills/`, or explicitly selected with `skills: [path/to/SKILL.md]`. DevKit inventories metadata and does not run scripts. Rules support deterministic `file_name_pattern`, `required_paths`, and `forbidden_paths` checks with scopes and exceptions. A naming rule accepts a pattern with `{name}` or a Dart regex. A path rule takes `config.paths`. Protected-path rules depend on change evidence and currently remain pending. Use `infrastructure_roots` and `protected_paths` for actual write prevention. All paths are project-relative, use forward slashes, and cannot traverse links.

Use `skill inspect NAME` to read one skill's metadata and `skill validate [NAME]` to check one manifest or the full inventory. Names match the manifest's parent directory. Add `--resources` to inspect paths under `assets/`, `examples/`, `references/`, and `scripts/`. The inventory lists paths only and skips symlinks, hidden names and paths outside its depth or length bounds. It omits the file list when more than 512 entries are encountered, and reports partial coverage with exit 4. `rule inspect ID` returns one rule definition by exact ID. `rule explain ID` also reports that rule's scoped findings. Use `rule validate` or `validate` to evaluate the active catalog.

`forbidden_imports` checks direct and conditional Dart import directives against exact `config.uris` strings or lexical `config.uri_prefixes` strings. Either list may be supplied on its own, or both may be combined. Prefixes are case-sensitive and apply to the decoded URI without resolving the import. Use a trailing slash for package boundaries, for example `uri_prefixes: ["package:internal/"]`. `forbidden_exports` uses the same selectors for direct and conditional `export` directives. Use `scope` and `exceptions` to select files. The default scope is `lib/**/*.dart`. Syntax gaps, unsafe sources, and files above 1 MiB yield pending evidence. Each rule inspects up to 512 paths and reports partial coverage for larger scopes.

`forbidden_inheritance` checks exact spelled type names in direct `extends`, `with`, `implements`, and mixin `on` clauses. List unqualified or explicitly prefixed names in `config.types`, for example `types: [LegacyBase, old.LegacyMixin]`. Type arguments do not affect these matches. The rule uses the same source boundaries and reports lexical evidence. Library resolution, aliases and transitive ancestry require separate evidence.

`validate --changed-only` uses the local Git index and working tree for fast validation. It includes staged, unstaged, and untracked paths. Protected-path rules check deletions and both sides of renames. Naming, forbidden-path, and Dart directive checks use current affected paths. Required paths remain project-wide invariants. File-based rules with no matching changed paths are marked `not_applicable` when the inventory is complete. This mode reports partial results for unavailable or incomplete Git evidence. It excludes committed changes since an upstream ref, ignored files, and dirty submodule worktrees. Use this option with fast validation.

`rule add FILE` installs one exact version to the managed local catalog. Append `--dry-run` to preview the new record. Active rule selection still comes from effective profile and project settings.

Use `rule inspect ID VERSION` to read one exact managed record. `rule list --versions` lists metadata for up to 1,024 catalog entries and 64 MiB of candidate manifest bytes. Invalid or unsafe entries yield partial results. If a catalog exceeds either bound, the command reports the limit and omits the list.

Set `rule_versions` in `devkit.yaml` to activate an installed version by exact ID and version. A pin overrides a profile's matching rule. An inline project rule with the same ID produces a configuration conflict. An existing pin can be repaired by installing its selected version.

Active rule listings, inspection and explanation include the selected managed rule's exact `version` and project-relative `path`. Opt-in ADR link verification includes the same provenance for a resolved managed rule.

```yaml
rule_versions:
  Require-Feature-Tests: 1.2.0
```

```yaml
schema_version: 1
version: 1.2.0
rule:
  id: Require-Feature-Tests
  severity: error
  enforcement: deterministic
  validator: required_paths
  config:
    paths: [test/features]
```

```yaml
rules:
  - id: WRK-001
    severity: error
    enforcement: deterministic
    scope: ['lib/commands/**/*.dart']
    validator: file_name_pattern
    config:
      pattern: '{name}_receipt.dart'
```

Fast validation evaluates rules. Required pending rules return partial. Deep validation adds Dart parser checks and a bounded secret scan, and reports partial until resolved application analysis, behavior, and acceptance evidence are available. Run the app's analyzer, tests and applicable builds independently.

Use `skill add SOURCE --dry-run` to preview installation of an explicitly selected project-relative skill directory or manifest. The command preserves bytes in `SKILL.md` and the conventional resource directories. It installs under `.devkit/skills/NAME` using create-only writes, with the manifest written last. It reads up to 1 MiB per file and 16 MiB per bundle. Explicit `skills` settings determine whether the destination is discoverable. Installation leaves those settings intact and does not execute scripts.

Use `skill add SOURCE --versioned` when the manifest declares an exact semantic version in `metadata.version`. Multiple versions can coexist under `.devkit/skill-versions/`. The directory uses the lowercase version spelling and the manifest retains its exact label. Inspect one with `skill inspect NAME VERSION [--resources]`. To include a version in the active inventory, select its exact path in project `skills` configuration.

Run `skill list --versions` to list managed records and see which manifest paths appear in the configured selection. Validate one exact record with `skill validate NAME VERSION`. The managed inventory scans up to 1,024 directory entries and returns exit 4 for incomplete evidence. Default `skill list` still lists only the active inventory.

Run `skill sync SOURCE [--dry-run]` to reconcile a project-local bundle with its managed version. It installs an unseen version and reports identical installed bytes as unchanged. A differing bundle at the same version is a conflict. The command preserves existing versions and project skill selection.

Run `skill diff BEFORE AFTER` to compare two exact project-relative skill directories or manifest paths. The output reports changed metadata fields, whether instructions changed, and added, removed or changed support paths. It keeps contents and digests internal. If either inventory is partial, added and removed paths are withheld. Individual content reads are limited to 1 MiB, with a combined 16 MiB budget for resource comparisons. Partial evidence returns exit 4.

## Architecture decisions

Import a project-local YAML manifest with `decision add FILE`. Use `--dry-run` to preview the output path and content hash. Records are stored under `.devkit/decisions/`. List them with `decision list`, find a literal case-insensitive match with `decision search QUERY`, or load one with `decision inspect ID`.

```yaml
schema_version: 1
id: ADR-001
title: Keep application transport at the application boundary
date: '2026-11-30'
status: accepted
context: Generated screens need a way to load data.
decision: Pass a typed callback into each generated widget.
rationale: The application already owns authentication and networking.
alternatives:
  - Let the generated widget select a networking library.
links:
  features: [catalog/inventory]
```

Use `related` to link other ADR IDs and `supersedes` on an accepted ADR to replace an earlier accepted decision. Superseded decisions remain readable and report their successor. Link values are project-relative references supplied by the author.

## Infrastructure

On a terminal, `init` shows possible infrastructure directories and prompts for exact project-relative paths. Enter your paths or press Enter to skip. Only the paths you confirm become tracked and protected. If input ends before you confirm a line, `init` exits with code 130 and creates no configuration. For scripts, use `--non-interactive` and pass each root with `--core-root PATH`. JSON mode and dry runs also skip prompting. You can edit the roots in `devkit.yaml` later.

With the project's package configuration resolved, `core discover` reports declarations, resolved signatures, importable package URIs, and role matches. Set a role with `infrastructure_roles: {request_client: {symbol: AppClient, library_uri: 'package:my_app/my_app.dart'}}`. A same-named declaration in multiple libraries stays ambiguous without a qualifier. A declaration under `lib/src/` is eligible when a public top-level library actually exports it. Discovery reports limits around dependency metadata, current SDK, external packages and usage. Automatic component matching remains open.

`core index ID` saves an immutable local snapshot using the current resolved view. `core snapshots` lists saved IDs. `core diff OLD NEW` compares declaration and role changes and includes the exact snapshot hashes. The comparison cannot identify all callers or prove source compatibility.

`architecture discover` lists scoped observations such as dependency names, candidate directories, configured roots, and resolved infrastructure evidence when configured. It reports inference separately from observations. Findings that need review return a partial status. Discovery leaves configuration and source files untouched.

`core graph` and `graph --all` use configured core declarations to report resolved library dependencies. The report retains observed imports outside the indexed scope. `graph --cycles` shows strongly connected groups among indexed libraries. Dynamic dependencies and libraries without indexed declarations may require separate review.

`core index ID --include-graph` records a version 2 snapshot with resolved library units and import and export edges. Use `core graph --snapshot ID` to inspect that captured evidence and its snapshot digest. `core index ID` still creates a version 1 contract snapshot, and `core diff` accepts both versions. Snapshot reads are bounded at 16 MiB. Graph snapshots also record the observed local Git commit and scoped worktree state when available. A clean observation refers to the captured project scope. Ignored external inputs and subsequent worktree edits need separate evidence.

`graph --all` identifies resolved local libraries outside package URI space with `project:` paths. These paths stay relative to the selected project. Import and export targets outside configured roots appear as separate graph evidence. Conditional directives report their declared default and alternatives separately from active graph edges. A condition identifies its variable and whether it compares a value. The comparison value stays out of the report.

`impact AppClient` lists imports toward the symbol’s declaring library from within the configured index. Direct and indirect-only dependents are reported separately. Both import and re-export dependencies contribute to impact. If more than one symbol matches, supply the qualified ID from the reported candidates, for example `impact 'package:my_app/core/client.dart#AppClient'`. Use source references, affected test selection, and runtime evidence to confirm behavior outside the library graph.

`impact --git-diff` uses local staged, unstaged, and untracked paths with the scoped infrastructure graph, including resolved files with no public declarations. Direct and indirect-only dependents exclude all changed libraries. Removed and unindexed paths appear as explicit gaps and cause exit 4. An empty Git change set returns a clean result.

`impact --git-diff --base SHA` compares an exact local commit ID with `HEAD`. The changed paths come from those two commits and the dependency graph comes from the current worktree. A dirty project tree with a nonempty committed change set makes the result partial.

Both impact modes list indexed `*_test.dart` candidates under project `test/` or `integration_test/`. Include the test roots in `infrastructure_roots` to collect that evidence. Relationships indicate a changed library, a direct import, or an indirect-only import. These are candidates for later verification.

A custom generator can fill declared template variables using a public core contract. Configure an infrastructure role and add bindings for the generator:

```yaml
generator_role_bindings:
  command_receipt:
    client_type: {role: request_client, select: symbol}
    client_import: {role: request_client, select: import_uri}
```

Missing roles and ambiguous imports fail before writing. Specify a verified public `library_uri` when a symbol has several import paths. Bound values are assigned from the resolved contract, and manual overrides fail. Use the application's analyzer and tests to verify use of the contract.


## Local API and design fallback

Local OpenAPI 3.0/3.1 is supported. Import accepts a project-relative YAML or JSON file. Keep authentication examples and secrets out of the input. A generated list needs a GET with one successful JSON response containing an array of records and an operation-level `x-devkit-presentation` mapping with an explicitly selected `titleField` and optional `subtitleField`. Known sensitive fields are rejected. A form needs a POST, PUT, or PATCH with a flat, primitive JSON object. It supports an explicitly defined subset of scalar defaults, enums, lengths, required values and inclusive numeric bounds. String format selection may alter the keyboard without additional semantic validation. Unsupported schemas fail with a diagnostic. Remote references are never fetched. `api diff OLD NEW` compares stored contracts by method and path, follows reachable local references, and flags potential compatibility changes or unresolved references for review. It does not prove compatibility. The Flutter dropdown generated for string enums uses `initialValue`, requiring Flutter 3.35 or later.

Generated UI covers loading, empty, retry, and data states for lists, and validation, submission progress, success, and retry feedback for forms. A Flutter widget test checks these behaviors on the supported fixture. Neither OpenAPI import nor schema-based presentation fetches design assets.

For `api diff`, an operation overrides an inherited path parameter when both declare the same name and location. DevKit follows local references to identify those matches. If a reference cannot be resolved within the document, the report retains the inherited parameter for review.

Use `api operations CONTRACT` to inspect effective path, query, header and cookie parameter names, locations and required flags. Unsupported parameter references and malformed declarations produce diagnostics and a partial exit. The inventory keeps parameter values and examples outside the output.

With an explicit `--to` version, `upgrade flutter` compares the declared Flutter range against that release. A unique, matching-architecture archive record or an exact SDK cache match supplies the bundled Dart version for the corresponding Dart range check. Findings describe declared constraints. Dependency resolution and supported platform builds stay pending until checked with the actual target SDK.

For the reviewed Flutter 3.50.1 target, the plan reports Android Gradle wrapper and application plugin literals against the pinned Flutter checker. It reads conventional stable wrapper URLs and simple settings declarations. Other settings syntax, plugin resolution, and native toolchains need separate evidence.

## Synthetic fixtures

`devkit mock generate FILE --seed 17 --scenario success --json` emits a synthetic JSON fixture from an explicitly selected project-relative YAML or JSON Schema Object. The seed and schema determine the result. Supported schemas cover flat scalar objects and arrays of those objects. Use `--scenario empty` where the schema permits an empty value. Fixture generation omits optional fields and rejects unsupported constraints or sensitive required fields. It requires no credentials, AI, examples or network access.

Use `devkit api model contract Item inventory_item --dry-run --json` to preview a typed model for an explicitly selected stored component. Run it again without the preview flag to create the model under `lib/devkit_generated/`. The selected schema must resolve to a JSON object. Fields may be strings, integers, numbers, booleans, nested objects or arrays of supported values. A reference must point to a schema component in the same document and have no sibling keywords. Nested model types are generated in the same file and named after their field paths. Required presence and nullability are checked independently. Optional nullable fields expose an explicit absent or present value. Closed objects reject unknown keys, and open objects project declared fields. The generator rejects recursive or external references, composition and unsupported validation constraints before writing.


## Feature specifications and handoffs

Run `feature plan SCOPE NAME [--max-bytes N]` to review the exact recorded feature, its acceptance and pending work, and effective accepted ADRs linked to it. Plans include the decisions’ rejected alternatives and provenance. Decision authority reflects the recorded local status. Planning leaves the project and MCP tool scope unchanged.

Features are stored at `.devkit/features/<scope>/<name>.yaml`. The V1 input requires lower_snake_case `scope`, `name`, and `type`, plus nonempty `requirements` and `acceptance` text lists. Optional `unknowns`, `design_refs`, and `pending_enhancements` preserve explicit gaps. A design reference has a Figma `url` and `role`. An enhancement has an `id`, `area`, `reason`, and optional `required_inputs`. Import records requirements and keeps verification pending.

Schema v2 adds the required `profile` and `profile_version` keys. Use a lowercase profile ID and an exact semantic version, or `null` for each unknown value. A known version requires a known profile ID. These fields record provenance independently of active project configuration. Validation, inspection and the nested feature in portable context expose the recorded values.

For v2 records, `feature plan` compares the recorded profile identity and exact version with effective project settings. Differences and unknown values add a pending profile review step. The output includes the comparison status and the recorded values.

Use `devkit feature spec migrate FILE OUTPUT --dry-run` in an initialized project to preview a v1-to-v2 migration. Choose a new project-relative output outside `.devkit/features`. Run the command without `--dry-run` to create the candidate. The candidate preserves the feature data and records both new profile fields as unknown.

Feature specifications have a 16 MiB encoded document limit. Expanded text, including repeated YAML aliases, is limited to 16,777,216 UTF-16 code units. Import and migration check the normalized document before creating a file.

`feature export` selects this spec's requirements, pending items and review checklist. It omits design URLs, other project files, and external calls. The byte limit applies to the compact UTF-8 JSON payload, including its manifest. A payload that does not fit reports an error so requirements remain intact. Review owner-authored free text before sharing a handoff.

Use `feature export SCOPE NAME --include-decisions` to include the effective accepted ADRs with an exact `links.features` entry for `scope/name`. Their selected fields pass through the same link redaction and byte budget as the feature specification. The manifest records the paths and fingerprints of the included decisions.

## Read-only workflows

Use a versioned manifest with named steps and explicit dependencies.

```yaml
schema_version: 1
steps:
  - id: configuration
    action: config.validate
  - id: architecture
    action: rules.validate
    depends_on: [configuration]
  - id: secret_scan
    action: security.secrets
    depends_on: [configuration]
```

The supported actions are `config.validate`, `rules.validate`, `security.secrets`, and `feature.inspect` (input keys `scope` and `name`). The graph validator rejects cycles or unknown actions. An unsuccessful prerequisite blocks its dependent steps. Independent work continues and is reflected in the result.

## Localization and MCP

Use `l10n audit lib/l10n/app_en.arb lib/l10n/app_es.arb` to compare explicit Flutter ARB catalogs. The report identifies missing entries, blank or source-identical translation candidates, obsolete keys, and mismatches between declared placeholders. ICU parsing and translation quality remain separate acceptance checks.

Use `devkit l10n missing` and `devkit l10n duplicates` to check existing
Flutter ARB catalogs configured by `l10n.yaml` or confirmed Flutter generation
defaults. Reports include read or inventory gaps. Duplicate results identify
repeated decoded keys and count nested duplicates. Both commands preserve
translation and source files.

Add `--include-values` to `devkit l10n duplicates` to see groups of keys
with exactly equal decoded message values within each catalog. Results omit
message values, metadata and blank strings. The groups are advisory.
Ambiguous and invalid catalogs report partial value coverage and preserve
their existing key diagnostics.

Use `devkit l10n validate` to check the supported strict Flutter ARB message
syntax and source-to-target placeholder compatibility. Unsupported forms and
incomplete catalog evidence require review. This command does not invoke
Flutter generation or change translations.

An MCP client can launch `devkit --project /path/to/project mcp serve` over stdio. This server supports protocol version 2025-11-25 and advertises `inspect_project`, `get_feature_spec` and `get_pending_tasks`. Choose the project boundary when launching the process. Connect clients you trust with the app's scoped requirements. The feature tools use the same sanitized data as the portable handoff. The client controls any subsequent use or sharing of returned data.

## Upgrade planning and exits

`devkit changes` inspects scoped staged, unstaged and untracked evidence. It reports the configured upstream and ahead/behind counts from local Git references, or reports that the upstream is gone. It does not fetch. Git inventory remains unavailable when the selected configuration contains executable content filters.

Use `devkit make TYPE NAME --journal` to record an opt-in create plan and successful file writes under `.devkit/transactions/`. A dry-run reports the planned outputs without recording a journal. Use `devkit transaction list` to find the returned transaction ID and `devkit transaction inspect ID` to compare the planned hashes with the current files. An interrupted operation can have outputs without a successful-write record. Inspection preserves all files and reports that uncertainty.

`devkit transaction plan-recovery ID` also checks current project protections and competing receipts. It identifies matching recorded files from an interrupted transaction as review candidates. The byte check verifies length and EOF on one open handle and compares surrounding path metadata. Confirm ownership independently before changing a candidate. Identical replacements can still produce the same byte evidence. The command only reads evidence and preserves completed, changed, protected, competing, unconfirmed, and unsafe files.

`devkit upgrade flutter --mode modernize --to 3.50.1` records a read-only plan using installed Flutter cache metadata, project constraints, Git state and platform presence. Modes are `safe`, `modernize`, and `full`. The plan remains partial pending release guidance, compatibility checks, and migration verification. It performs no installation or upgrade.

Use `devkit upgrade fetch-archive linux flutter-linux.json` to capture the official index and its UTC retrieval time and SHA-256. The CLI only creates new project-local JSON files. Preview with `--dry-run` and inspect the captured file later with `--offline`. The hash checks the original bytes recorded in the cache.

Use `devkit upgrade releases flutter-linux.json --from 3.44.0 --to 3.50.1 --offline --json` with a Linux archive snapshot saved inside the project. DevKit reports stable releases in the inclusive range and includes archive metadata, the bundled Dart version when available, and the local snapshot fingerprint. Use `--platform macos` or `--platform windows` with the matching official index, and `--arch arm64` to inspect ARM64 metadata. For an upgrade plan, use `--archive-platform` with the selected archive. Linux remains the default. Missing or ambiguous architecture evidence returns partial. The report links the verified series guides and pinned patch changelogs for Flutter 3.44, 3.47 and 3.50. Versions without a reviewed reference appear as gaps. The JSON `release_guidance` field shows classified findings for the reviewed Flutter 3.47.7–3.50.1 range and associated Dart releases, with dated source digests. It also shows which versions lack reviewed findings. Project applicability requires separate verification.

Use `devkit upgrade fetch-dart-archive dart-stable.json` to record the official independent stable Dart archive inventory. Pass `--dart-archive dart-stable.json` to release inspection or to an upgrade plan with `--release-archive`. The resulting Dart range lists archive directories between the exact bundled SDK endpoints, including independently released patches and versions without reviewed findings. Both read paths work offline.

Use `devkit upgrade fetch-guidance dart 3.14.0 dart-3.14.0.json` to record exact stable Dart VERSION metadata and its pinned changelog. Use the `flutter` selector for official Flutter release notes. Attach each local report by repeating `--guidance FILE` on inspection or planning. Reports show exact source sections, formally labeled changes and versions that still need review. [Flutter SDK archive](https://docs.flutter.dev/install/archive)

Use `devkit upgrade fetch-guidance flutter-android 3.50.1 android-3.50.1.json` to capture reviewed Gradle, Android Gradle Plugin, Gradle JVM Java and external Kotlin Gradle Plugin thresholds. Select the capture with `--guidance`. The range report requires an exact matching Flutter archive revision and shows missing coverage. A plan for a detected Android project compares local Gradle and AGP declarations. Java, external KGP applicability, effective tools and native build verification stay pending.

Use `devkit upgrade fetch-guidance flutter-xcode 3.50.1 xcode-3.50.1.json` for reviewed required and recommended Xcode versions. Select the capture with `--guidance`. Exact matching Flutter archive revisions bind the policy to the range. Plans include the selected target policy for detected Apple targets and leave installed Xcode, Apple SDK, signing and native build checks pending.

Use `devkit upgrade fetch-guidance flutter-cocoapods 3.50.1 pods-3.50.1.json` for reviewed CocoaPods requirements and recommendations. The plan checks whether detected Apple targets have regular Podfile and Podfile.lock entries. Installed versions, effective dependency manager selection and native builds stay pending.

Use `devkit upgrade fetch-guidance flutter-visual-studio 3.50.1 vs-3.50.1.json` for reviewed Flutter Windows Visual Studio selection. Select the capture with `--guidance` to see the minimum major version, workload and component IDs, CMake generator mappings and Windows SDK detection. Plans attach matching target policy for a detected Windows project and leave actual toolchain and build verification pending.

Use `devkit upgrade fetch-guidance flutter-linux-desktop 3.50.1 linux-3.50.1.json` for the stock Flutter Linux app template's CMake, C++ and GTK requirements. Select the capture with `--guidance`. A plan for a detected Linux target also reports whether `linux/CMakeLists.txt` is a regular file, absent or unavailable. Customized requirements, installed tools and native builds require separate verification.

Use `devkit upgrade fetch-guidance package:material_ui 1.1.0 material-ui.json` for a reviewed published package changelog. The current Flutter 3.50 transition catalog also includes `material_ui` 1.0.0 and `cupertino_ui` 1.0.0. Repeated `--guidance` inputs attach exact package versions to that migration range. The plan compares direct declarations with reviewed versions and separately observes exact recorded versions and source classes from a bounded `pubspec.lock` snapshot. Matching public entries can refer to selected reviewed captures. Future dependency resolution stays pending.

Use `devkit upgrade fetch-guidance pub-package:http 1.5.0 http-1.5.0.json` for an explicitly selected public package version. DevKit retains up to 2 MiB of original pub.dev listing bytes. Select the capture with `--guidance` to see the exact package, version, retraction state, canonical archive URL and publisher digest when available. The report leaves archive bytes, changelog and compatibility pending.

Use `devkit upgrade fetch-guidance pub-archive:http 1.5.0 http-1.5.0-archive.json` to also capture the original compressed archive, up to 8 MiB. Acquisition and offline replay match the published SHA-256. The scanner inspects up to 32 MiB of TAR data and 4,096 entries in memory. It reports the digest and size of a single regular root `CHANGELOG.md` up to 512 KiB, with case variants and one leading `./` accepted. Missing, ambiguous, unsupported and invalid input have explicit statuses. The report withholds changelog text and leaves project applicability and compatibility pending.

With `--guidance http-1.5.0-archive.json`, the upgrade plan compares the selected archive to the project-local `pubspec.lock`. A `matched` row means the recorded pub.dev package name, version and SHA-256 agree. The report distinguishes missing records, alternate sources, version differences and unavailable, invalid or conflicting digests. Target compatibility remains pending.

Archive reports include an `exact_section` result under `changelog` for a readable root changelog. It recognizes supported Markdown headings with the exact version, including build metadata. It reports source lines for explicitly labeled changes and a count of unclassified lines. Duplicate or unsupported version headings leave the exact section unresolved. Previously saved archive captures can replay this evidence offline.

Use `devkit --offline upgrade package-releases http-1.5.0.json --from 1.4.0 --to 1.6.0 --guidance http-1.5.0-archive.json` to inspect an inclusive observed pub.dev version interval. The listing must contain both endpoints. Repeat `--guidance` to attach archives for other versions of the same package. The report includes retractions, exact archive and changelog availability, and explicit guidance gaps. Target compatibility remains pending.

To attach that evidence to a Flutter plan, use `devkit --offline upgrade flutter --to 3.50.1 --package-listing http-1.5.0.json --package-from 1.5.0 --package-to 1.6.0 --package-guidance http-1.5.0-archive.json`. The assessment compares the baseline with project-local `pubspec.lock` by public source, exact version and published digest when available. It preserves intermediate evidence gaps and pending target resolution.

The release report includes exact source coverage and per-version review counts. Dart rows include stable versions observed in the independent archive even when Flutter did not bundle them. A source can be available with an exact section missing, with no publisher-labeled findings, or with unclassified content. Source coverage does not imply project compatibility.

Inspect `source_review` for reviewed finding IDs, the exact source digest and line numbers. The public list of unclassified ranges has a 32-range limit. A pinned review can cite additional verified coordinates while retaining the raw omission count. The report keeps reviewed findings, publisher labels and remaining unclassified lines separate.

Capture `flutter-guide:viewport-fit-cover-safe-area` at `3.50.0` with `upgrade fetch-guidance`, then select the cache using `--guidance` in an upgrade crossing Flutter 3.50.0. For a detected Web project, the plan checks static viewport metadata in `web/index.html`. A single `viewport-fit=cover` declaration requests review when the guide is captured. Ambiguous declarations and missing evidence remain explicit. Browser insets, dynamically added metadata and layout require separate verification.

Capture the reviewed official breaking-change index with `devkit upgrade fetch-guidance flutter-breaking-index 2026-11-30 breaking-index.json` and the exact announcement with `devkit upgrade fetch-guidance flutter-migration 3.50.0 migration.json`. Attach these files with `--guidance`. The report distinguishes indexed release series and package references from exact announcement findings.

Use `devkit upgrade fetch-guidance flutter-guide:widgetspan-rtl-bidi-order 3.50.0 widgetspan.json` to capture an individual reviewed SDK guide. The index lists the other guide IDs. Select each captured file with `--guidance`. A linked guide applies to its reviewed release and may still require platform or project verification.

The official 3.47.8 tag changelog lacks its own exact section. Capture the later pinned exact notes with `devkit upgrade fetch-guidance flutter-supplement 3.47.8 flutter-3.47.8-extra.json`. When both captures are attached, the original gap remains visible and the exact section is labeled supplemental.


To attach the snapshot to a plan, run `devkit upgrade flutter --to 3.50.1 --release-archive flutter-linux.json --offline --json`. DevKit uses the installed Flutter cache for the baseline. Use `--from 3.44.0` to supply an explicit baseline and `--arch arm64` to select the archive architecture. The plan reports the baseline source and any available cache mismatch evidence. A missing baseline blocks the archive attachment. Required migration guidance and compatibility checks remain pending. A range that crosses Flutter 3.50 also reports parsed legacy Material and Cupertino imports and exports, conditional alternatives, and current runtime dependency declarations. It identifies files to review for the standalone packages. It makes no edits and leaves compatibility pending. [Flutter migration guide](https://docs.flutter.dev/release/breaking-changes/material-ui-and-cupertino-ui)


| Code | Meaning |
| --- | --- |
| 0 | Requested operation completed. |
| 2 | Invalid input, configuration, or path conflict. |
| 3 | A supported validation or workflow check failed. |
| 4 | Partial results or required evidence pending. |
| 5 | Requested capability or source unavailable. |
| 6 | Filesystem or process failure. |
| 7 | Explicit review or approval evidence is required. |
| 130 | The operation was interrupted before completion. |

For `config edit --from PATH`, an apply with neither reviewed digest returns
`approval_required`. Use `--dry-run` to obtain the digests. Malformed,
incomplete, or stale evidence returns exit 2.

Run `devkit ai status --json` to read the versioned adapter inventory and active no-AI and offline flags. This build has an empty inventory. The status command reads no provider configuration, starts no processes and makes no requests. Use `--ai-required` when the absence of an available AI adapter should return exit 5.

An architecture decision can link an effective generator template with
`generator:ID` under `links.templates`. `decision inspect ID --verify-links`
reports logical inline, file-backed and compatible built-in template evidence.

Decision publication uses a project-local lock and stages a complete record before
creating its catalog entry. The publication filesystem must support hard links.
Keep the local lock and interrupted stages out of Git with the specific patterns
`.devkit/locks/decision-add.lock` and `.devkit/decisions/.publish-*` as appropriate.
