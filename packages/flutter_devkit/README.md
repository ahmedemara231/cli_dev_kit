# Flutter DevKit

DevKit is a local Dart CLI for generating and checking code in Flutter and Dart projects. The minimal profile includes Dart and Flutter generators. You can also supply project-local templates. The commands run without an AI account or provider.

This is a development release. See the supported commands below and [supported inputs and limits](doc/usage.md).

## Install and try it

Use Dart 3.13 or newer. From the checkout, activate the executable and then run it from your project.

```sh
dart pub get
dart pub global activate --source=path .
devkit --version
devkit --project /path/to/your/project init --non-interactive
devkit --project /path/to/your/project make model user --dry-run --json
devkit --project /path/to/your/project make model user
```

If your shell cannot find `devkit`, use `dart pub global run flutter_devkit:devkit`. DevKit uses the nearest ancestor with a `devkit.yaml` or `pubspec.yaml` when `--project` is omitted.

## Local commands

| Command | Use |
| --- | --- |
| `init [--core-root PATH] [--protect PATH] [--profile ID] [--profile-version VERSION]` | Create versioned settings and confirm any infrastructure paths. |
| `doctor`, `status`, `config show\|validate` | Inspect the toolchain or project settings. |
| `profile list\|inspect [ID VERSION]`, `profile validate [ID VERSION]`, `profile import FILE` | Inspect, check or install local profile versions. |
| `profile scaffold minimal [--journal] [--dry-run]` | Create Flutter layout tokens, an English ARB catalog, a test and a setup guide. |
| `generator list`, `make list` | Inspect compatible generator types. |
| `generator create TYPE FILE --template PATH --output DIR --naming PATTERN` | Package a local template as a portable, create-only YAML or JSON definition. |
| `generator import FILE --dry-run` | Review a single portable generator for registration in the active project. |
| `generator inspect TYPE` | Inspect a custom generator’s origin, template reference, output patterns, inputs, core selectors and direct package requirements. |
| `generator validate TYPE` | Check a definition and resolve its public core bindings without rendering or writing files. |
| `template list` | List effective custom generator template sources. Missing and invalid paths yield partial output and exit code 4. |
| `template inspect GENERATOR`, `template validate GENERATOR` | Inspect an exact effective custom template and check nonempty UTF-8 source and declared placeholders. Validation covers up to 16 MiB of source. |
| `template extract FEATURE [--root PARENT]` | Review the Dart source set for guided extraction without writing files. |
| `template extract SOURCE OUTPUT --replace NAME=LITERAL` | Extract a template from one selected Dart file using exact literal replacements. `--dry-run` previews the create-only output. |
| `template create OUTPUT --from-skills NAME --example PATH [--skill-version VERSION] --replace NAME=LITERAL` | Create a template from one selected Dart example in an active or exact-version local skill. |
| `make TYPE NAME [--var KEY=VALUE] [--journal]` | Generate from a built-in or configured Dart template. |
| `api import FILE`, `api list`, `api operations ID`, `api diff OLD NEW` | Import and compare local OpenAPI operations. |
| `api model CONTRACT COMPONENT NAME` | Generate a typed Dart model from a supported OpenAPI component. |
| `api generate list\|form NAME --contract ID --operation OP` | Generate Flutter UI from a supported local schema. |
| `mock generate FILE [--seed N] [--scenario success\|empty]` | Produce deterministic synthetic JSON from a supported local schema. |
| `skill list\|inspect NAME\|validate [NAME]`, `rule list\|inspect ID\|validate`, `validate [--fast\|--deep]` | Inspect local guidance and check manifests, deterministic rules and evidence gaps. |
| `rule explain ID` | Evaluate one exact effective rule and report its definition, findings and evidence status. |
| `rule add FILE` | Install a validated exact local rule version. `--dry-run` previews create-only output. |
| `rule inspect ID VERSION`, `rule list --versions` | Inspect one installed rule or list bounded managed metadata. |
| `decision add FILE\|list\|search QUERY\|inspect ID` | Record and query local architecture decisions and supersession. |
| `decision inspect ID --verify-links` | Check exact local links to features, related decisions, effective rules, active skill manifests and configured template files. A partial report exits with code 4. |
| `feature import FILE`, `feature list\|pending`, `feature inspect SCOPE NAME` | Record feature requirements and pending enhancements. |
| `feature spec validate FILE`, `feature spec validate SCOPE NAME` | Check a draft or exact stored feature schema and report identity and counts. |
| `feature spec migrate FILE OUTPUT` | Create a v2 migration candidate outside the active catalog. Use `--dry-run` to preview the output and digest. |
| `feature export SCOPE NAME [--max-bytes N] [--include-decisions]` | Write a portable, scoped handoff to stdout. |
| `core inspect NAME_OR_ID --json` | Read public signatures, imports, protection and matching role evidence from current configured roots. Use a qualified identity such as `package:demo/src/model.dart#Model` to resolve duplicate names. Ambiguity or incomplete coverage exits 4. A missing declaration with complete coverage exits 5. |
| `core usage NAME_OR_ID --json` | Locate explicit Dart references by resolved identity within configured infrastructure roots. Returns project-relative files and one-based line and column numbers. Ambiguous matches return no locations. Partial results exit 4. |
| `core discover\|validate`, `core find SYMBOL` | Resolve local declarations and configured infrastructure roles. |
| `architecture discover` | Report local architecture observations and unresolved evidence. |
| `inspect project` | Summarize scoped resolved libraries, source files, public declarations, roles, and coverage. |
| `inspect symbol NAME_OR_ID [--snapshot ID]`, `inspect class NAME_OR_ID [--snapshot ID]` | Query compact resolved declaration evidence and disambiguate by qualified identity. Select a saved graph to query historical evidence independently of current source and configuration. |
| `inspect file PROJECT_RELATIVE_PATH [--snapshot ID]` | Query exact resolved file membership, library identities, and compact declarations. |
| `inspect feature NAME_OR_SCOPE/NAME` | Query compact recorded feature evidence and disambiguate by scope. |
| `index [--changed-only]` | Fingerprint Dart sources in configured roots, optionally limited to local Git changes. |
| `index --rebuild [--snapshot ID]` | Rebuild configured resolved evidence and optionally save a core graph snapshot. |
| `core index ID`, `core snapshots`, `core diff OLD NEW` | Save and compare immutable local core snapshots. The `generator_impact` section lists direct consumers of changed roles and generators with changed bindings. The `api_widget_impact` section lists affected list and form slots from saved defaults. One-off command overrides and actual generated file usage are outside that scope. Older captures without binding records have partial or unavailable evidence. |
| `core graph`, `graph --all`, `graph --cycles` | Inspect dependencies and cycles within configured resolved libraries. |
| `impact SYMBOL` | Report potential direct and indirect library importers of a resolved declaration. |
| `impact --git-diff [--base SHA [--base-snapshot ID]]` | Report current Git change impact and optional historical impact for removed paths. |
| `l10n audit SOURCE TARGET [TARGET...]` | Audit Flutter ARB translation coverage. |
| `l10n audit --adapter easy-localization-json SOURCE TARGET [TARGET...]` | Audit string coverage in explicitly selected Easy Localization JSON assets. Add `--check-placeholders` to compare positional counts and named identifiers. |
| `l10n duplicates --adapter easy-localization-json FILE [FILE...]` | Locate repeated JSON keys by UTF-16 offset. Add `--include-values` to review identical nonblank strings within each unambiguous catalog. |
| `mcp serve` | Serve scoped read-only MCP tools over stdio. |
| `workflow validate\|run FILE` | Validate or execute an allowlisted, read-only dependency graph. |
| `security secrets [--path PATH]` | Check supported files for known credential shapes. |
| `changes`, `upgrade flutter [--mode MODE] [--to VERSION]` | Report Git changes and prepare a read-only SDK migration plan. |
| `upgrade releases FILE --from VERSION --to VERSION [--arch ARCH]` | Inspect stable Flutter Linux releases from a local archive snapshot. |
| `transaction list\|inspect ID\|plan-recovery ID` | Inspect recorded creates and assess recovery evidence. |
| `transaction recovery-report` | Export incomplete create operations, current protections and competing receipts to stdout. Use `--json` for machine-readable evidence. Exit 4 requires review. |

Create-only commands refuse an existing target. Reviewed edits require explicit approval digests. For make, feature import, and API writes, the dry-run result records paths and SHA-256 of the formatted bytes. Use `--json` to receive one structured result, including on errors. Use `--offline --no-ai` to make these local modes explicit.

For an existing Flutter ARB project, use `l10n missing --include-untranslated`
to review missing, blank and identical messages. To prepare a translation
worksheet for one target, run the following from the project root.

```sh
devkit --offline --no-ai --json l10n scaffold lib/l10n/app_ar.arb drafts/ar.json --dry-run
devkit --offline --no-ai --json l10n scaffold lib/l10n/app_ar.arb drafts/ar.json --expect-plan SHA
```

Replace `SHA` with the reviewed `data.plan_sha256`. The new JSON file lists
only missing and blank keys, with null values and source placeholder names,
types and roles. Identical nonblank messages can be intentional. The command
leaves both catalogs untouched. A worksheet is for human review and cannot
be passed to Flutter as a translated ARB file.

To review a supplied translation for a missing or blank key, put exactly one
key and its translated string in a project-local JSON file, such as
`{"welcome": "أهلًا، {name}!"}`. Use the key and placeholders from the
configured source ARB.

```sh
devkit --offline --no-ai --json l10n review-translation lib/l10n/app_ar.arb welcome drafts/welcome_ar.json
```

The command checks the target slot and placeholder roles, reports the
fingerprints of the exact inputs, and leaves the project untouched. Repeat
with `--expect-plan SHA` to check the same inputs against the previous review.

The review also reports the proposed ARB fingerprint.
Use that review's `data.plan_sha256` to approve the exact change.

```sh
devkit --offline --no-ai --json l10n apply-translation lib/l10n/app_ar.arb welcome drafts/welcome_ar.json --expect-plan SHA
```

The result records the private original in `data.backup`. Applying can insert
a missing key or replace the string of a blank key on Linux, macOS and Windows.

For generated Flutter accessors, review the `files` and `plan_sha256` from
`l10n generate --flutter-sdk DIR --preview` with a trusted prepared SDK.
Repeat with `--expect-plan SHA` in place of `--preview` to publish new
files. Save the returned `transaction_id`.

When one locale changes, compare the current files with the completed
publication and fresh SDK output before approving a replacement.

```sh
devkit --json l10n generate --flutter-sdk DIR --from-transaction ID --preview
devkit --json l10n generate --flutter-sdk DIR --from-transaction ID --expect-plan SHA
```

Use the new preview digest for `SHA`. This update accepts exactly one
changed locale with the same file set and unchanged entrypoint. It refuses
local edits. Keep the returned backup path and use the new transaction ID
for the next comparison. Run `devkit --json l10n inspect-refresh ID` to
compare the current output, backup and sibling files with that refresh.
Exit 4 requests manual review. If there is no recorded refresh manifest,
use `devkit --json transaction inspect ID` to check journal evidence.
Both inspections are read-only.

When several locale files change, add `--only-locale-file PATH` to both the
preview and the matching approval. Use the exact project-relative Dart path
from the comparison. The entrypoint and any untranslated report must match
the publication. Review `generated_files` for the complete SDK output,
`files` for the selected update and `remaining_files` for deferred changes.
Repeat the comparison with the new transaction ID after each update.
An empty `changed_files` in a fresh, unfiltered comparison confirms the
published files match the current SDK output.

Use `--quiet` to suppress successful human summaries and `--verbose` to report
operation start and completion on stderr. `--no-color` disables ANSI error
coloring on supported terminals. JSON results and required prompts remain available.

`doctor` reports the Flutter launcher found on the path separately from
`flutter_sdk`, which describes bounded local SDK cache and project pin evidence.
The check runs offline and leaves runtime compatibility and native build
readiness unverified.

`config show` displays the effective configuration with recognized
credential values redacted. Environment reference names stay visible.
Use `profile diff ID BEFORE AFTER` to see which fields, generators and rules
changed between exact local versions. The comparison leaves the active profile
and project files intact. Use `profile use ID VERSION --dry-run` to preview
that exact pin and the effective generator, rule and protection changes.
Apply with the reviewed `--expect-baseline`, `--expect-candidate` and
`--expect-profile` SHA-256 values. The edit preserves unrelated configuration
values and reports a local backup. Use `profile update ID VERSION --dry-run`
to compare a newer exact installed version of the active pinned profile.
Apply that update with its three reviewed digests.

### Choose a generator and a name

`make TYPE NAME` uses the first positional argument as the generator type
and the second as the literal lower_snake_case name. With a configured
`read` generator, `make read feature` names the output `feature`, and
`make read properties` names it `properties`. Likewise `make model user`
selects the model generator. Neither argument changes the active profile.

`make list` takes no name. The type `list` is reserved, but `make read list`
can still name an output `list`. Use `make feature --spec FILE` for a
specification-driven scaffold. Its name comes from the draft. Supply
exactly one file and omit the positional name. Other types reject
`--spec`. Each `--var KEY=VALUE` key may appear once.

For a reviewed create, run `devkit --json make model user --journal --dry-run`
and inspect the proposed paths and SHA-256 values. Supply the returned
`data.plan_sha256` on apply with
`devkit make model user --journal --expect-plan SHA`. The digest binds the
resolved project, profile and version, generator type, name, journal choice,
output paths and formatted bytes. A feature draft also binds its path and
exact bytes. An approval mismatch stops before any journal or output.
The digest covers the requested effects. A template edit that leaves those
effects unchanged may still match. Use a template pin to bind source bytes.
Existing create-only invocations without an approval remain available.

In a declarative generator, omit `naming` to use the name followed by the
generator type and `.dart`. This project configuration shows both forms.

```yaml
schema_version: 1
profile: minimal
generators:
  command_receipt:
    template: templates/command_receipt
    output: "{{feature_path}}/data/models"
    naming: "{{name}}_receipt.dart"
  desktop_panel:
    template: templates/desktop_panel
    output: "{{feature_path}}/presentation/widgets"
```

`devkit make command_receipt logout` writes
`lib/features/logout/data/models/logout_receipt.dart` using the explicit pattern.
`devkit make desktop_panel settings` writes
`lib/features/settings/presentation/widgets/settings_desktop_panel.dart`.
Both template paths point to regular files. See the runnable examples in
`integration_test/fixtures/custom` and use
`dart run integration_test/flutter_smoke.dart --custom-only` with Flutter
on PATH to analyze and test the generated files.

The same test then adopts the receipt directory as protected infrastructure
with `summary_config.yaml`. It creates and imports a versioned `summary`
generator using an explicit `--naming` pattern, as required for portable
creation. The project binds the receipt type and its public import to the
existing `LogoutReceipt` class. After removing the temporary draft and
source template, the test runs `make summary logout_receipt` and exercises
the generated summary with both receipt outcomes.

If more than one library declares a symbol, narrow the role in
`devkit.yaml` to its exact project-relative Dart declaration. For example,

```yaml
infrastructure_roots: [lib/src]
infrastructure_roles:
  request_client:
    symbol: RequestClient
    source: lib/src/client.dart
    library_uri: package:demo/demo.dart
    required_methods: [send]
```

An exact pinned profile can supply the same `infrastructure_roles` mapping.
Keep `infrastructure_roots` in the project. Only those directories supply
declarations, even when a profile names a specific source. A project role
with the same name replaces the profile symbol and both selectors. It keeps
the profile's method and static field requirements. Each can be replaced
independently by supplying its own complete list or map. For example,
`required_static_fields: {zones: 'List<String>'}` requires a declared public
static field with that exact analyzer type. Instance fields, getters and
inherited members do not satisfy this requirement. Check
`missing_static_fields` and `static_field_mismatches` in `core validate`.
For a top-level variable, use `required_variable_type: 'List<String>'`
instead of member requirements. The match requires a variable declaration
and exact type text. A same-named getter or function fails this check.
An explicit project override may replace the inherited type.
Use `profile diff ID OLD_VERSION NEW_VERSION` to compare role names and
`core validate` to check them against the selected project.

The source and library selectors are optional. When supplied they must
agree. For a declaration
in a Dart part, use the part path as `source`. This filter cannot add a root
or authorize a private import. Use a public `library_uri` to choose between
multiple exports. When a declaration has multiple public imports, `core validate`
reports `ambiguous_import` and the verified `import_candidates` until you
choose one. The selected URI is recorded in `selected_import` so changes
are visible in `core diff`. A failed analysis unit in a discovered declaring or
exporting library prevents that library from supplying a verified import.
A clean declaration can still appear in discovery results. Check
`devkit core validate` before generation and analyze the generated project
to cover dependencies outside the configured scan.

Use the optional `required_methods` list to require one or more distinct
public instance methods on the selected declaration after identity and export
resolution. A string checks the name only. A missing, static or inherited
method, field or getter leaves the role `incompatible`. Ordinary extensions
cannot supply methods for a role. Check `missing_methods` in
`core validate --json`. No generator can use this binding until it passes.
To check a specific call shape as well, describe the exact signature alongside
any simple names. For example, this role requires a public `clear` method and
a `String? fetch(int key, {bool refresh = false})` method.

```yaml
infrastructure_roles:
  catalog:
    symbol: Catalog
    required_methods:
      - clear
      - name: fetch
        return_type: 'String?'
        parameters:
          - {type: int, named: false, required: true}
          - {name: refresh, type: bool, named: true, required: false}
```

Supply every parameter, using `[]` for a method without parameters. Keep
positional parameters in order and omit their names. Named parameters may
appear in any order after positional ones. Use the resolved type strings
from `core discover`. Exact checks compare nullability and requiredness.
Generic methods fail an exact check. `signature_mismatches` identifies
methods whose shapes differ. Verify type identity across libraries, default
values, subtype compatibility and behavior separately.

Create a portable generator from a project template with
`devkit generator create label drafts/label.json --template templates/label --output lib/labels --naming '{{name}}_label.dart' --input value --dry-run`.
Repeat `--input` for each required custom placeholder and `--requires` for
each runtime package. Omit `--dry-run` to create the file. It embeds the
template text, so review it before sharing. Creation leaves the active project
configuration unchanged.

Review the file with `devkit generator import drafts/label.json --dry-run`.
Check the generator name, missing packages and proposed configuration change.
Apply to the same project with the reviewed digests.

```sh
devkit generator import drafts/label.json \
  --expect-baseline "$BASELINE_SHA" --expect-candidate "$CANDIDATE_SHA" \
  --expect-generator "$GENERATOR_SHA"
devkit generator validate label
devkit make label book --var value=Reading --dry-run
```

The import registers one inline definition, retains a backup and refuses to
replace project, installed profile or built-in generators. It does not add Pub
dependencies. Review and install any missing packages before using the new type.

Validation and generation both limit template sources to 16 MiB of UTF-8.
Match the exact spelling and case of each directory and file in the project.
Symlinked components are rejected. Each preview and write reads the source
again, even when no template version is set.

#### Review a feature before extraction

Run `devkit --json template extract login` to review `lib/features/login`
in the minimal profile. With another layout, supply the parent explicitly,
for example `devkit template extract login --root modules` for `modules/login`.
The result lists sorted project-relative Dart paths with byte sizes and
SHA-256 hashes. `source_sha256` covers that ordered list. No source bodies
are printed, no template is published and non-Dart files are not read.

This local review is limited to 128 Dart files, 16 MiB combined, 32 path
components and 4,096 directory entries including ancestor checks.
Use exact spelling. Links, hidden directory trees, invalid UTF-8, existing
template markers and recognized credentials block review. Check for private
business data yourself before sharing a template. The existing
`template extract SOURCE OUTPUT --replace NAME=LITERAL` form still creates
one explicitly selected template. File and skill extraction screen for
recognized credentials, including URLs with user information or sensitive
query values. Choose an ordinary output outside hidden directories and
project configuration. Supply each skill selector once. Replacement names
use lowercase snake case, like `class_name` or `item_label`.

For one Dart file or skill example, add `--json --dry-run` to preview
the template. Review the source and destination, then repeat with
`--expect-plan SHA` instead of `--dry-run`, using `data.plan_sha256`.
This binds the project, profile, selected source path and raw bytes,
skill selectors when present, and the destination and output digest.
Even changing only the UTF-8 byte-order mark invalidates the review.
Reviewed creation writes a transaction receipt. The original one-step
commands remain create-only without a journal or a prior approval check.

To extract multiple templates, select literal replacements and a separate
output directory. For a login feature with `LoginReceipt`, `login_view.dart`
and a business-specific file that should stay local, preview with

```sh
devkit --json template extract login --output templates/login \
  --replace class_name=Login --replace name=login \
  --exclude business.dart --dry-run
```

Check every listed path, replacement and exclusion. Repeat the command
with `--expect-plan SHA` in place of `--dry-run`, using `data.plan_sha256`.
Approval covers the project, profile, all reviewed source hashes (including
excluded files), and every destination and template hash. Each selected file
must contain a replacement, and each literal must match at least once.
The longest match wins. Exclusions are exact paths relative to the feature
directory. All source safety checks still apply to excluded files.

The command keeps subdirectories and appends `.tmpl`, for example
`templates/login/data/login_receipt.dart.tmpl`. It creates a journal
and refuses existing files. Use `transaction inspect ID` and
`transaction plan-recovery ID` after an interruption. Multiple creates
can be interrupted between files. Register each output as a generator
template and check imports and business rules before reusing it.

#### Conditional source with Mason

Set `template_engine: mason` on a generator or pass `--template-engine mason`
to `generator create`. For example, this definition switches the generated
field type and permits a null value only in the optional variant.

```yaml
generators:
  field:
    template_engine: mason
    output: lib/fields
    variables:
      optional: 'false'
    content: |
      final class {{class_name}}Field {
        const {{class_name}}Field(this.value);
        final String{{#optional}}?{{/optional}} value;
      }
```

Run `devkit make field email --var optional=true --dry-run` to preview a
nullable field. Omit the override for a required string. Use
`{{^optional}}...{{/optional}}` for the false branch. Selectors are
declared inputs with exact string values `true` or `false`. Declare a
selector as null to require it at invocation. All inputs and tags must be
valid even in an inactive branch. Sections apply to source only. Paths
and names use ordinary placeholders.

The adapter accepts up to 8,192 tags, 32 levels of nesting and 16 MiB
of rendered UTF-8. It preserves literal Dart and substitutes values once.
It does not load bricks, hooks, lambdas or partials. Profile imports and
subsequent catalog reads check inline templates, including inactive
sections, path patterns and declared placeholders. Existing generators
without an engine keep their ordinary placeholder syntax.

To pin the template, pass `--template-version 1.2.3` to `generator create`.
The portable generator stores that exact semantic version in
`template_version` and the lowercase SHA-256 of its inline UTF-8 content in
`template_sha256`. A local definition using a `template` file instead must
hash its exact bytes, including a byte-order mark and line endings. Set
both fields or omit both. Template versions are independent of profile
versions.

`generator inspect TYPE` and `template inspect TYPE` report the declared
pair. Use `generator validate TYPE` or `template validate TYPE` to check
the digest. A mismatch fails validation and prevents previews and writes.
`make` rechecks the bytes it renders. Portable import and local profile
installation reject mismatched inline content. Review the definition and
its source before trusting a new pair. A matching digest alone cannot
establish authorship.

Use `generator inspect TYPE` to see which generator definition wins when the
project overrides a pinned profile. Input names are sorted and labeled
`required`, `default`, `conditional` or `core_role`. Values and template bodies are
omitted. Missing dependencies or templates and undeclared bindings produce
exit 4. Run `generator validate TYPE` to check the template source, declared
placeholders, static output patterns and actual public role bindings. Exit 3
reports a failed definition check. Exit 4 reports incomplete evidence, such
as an unavailable package, template file or public role. The command omits
resolved values. Use `make TYPE NAME --dry-run` for the concrete path and
rendered output checks.

A generator can require a variable only for one value of another input.
For example, the following definition can be used in a project or saved as
a portable file for `generator import`.

```yaml
schema_version: 1
generators:
  receipt:
    output: lib/receipts
    naming: "{{name}}.dart"
    content: "typedef {{class_name}}Receipt = {{payload_type}};"
    variables:
      mode: plain
      payload_type: String
    required_when:
      payload_type: {input: mode, equals: detailed}
```

`make receipt logout` uses the String fallback. With
`make receipt order --var mode=detailed --var payload_type=int`, the type
is required explicitly. Comparisons are exact and case-sensitive after
defaults and bindings resolve. An inactive input rejects overrides. Every
conditional target needs a string fallback and cannot also be bound to a
core role. Selectors must be declared, unconditional inputs. Comparisons
accept nonblank strings. Inspection reports only the selector name.
Review the generated Dart and imports before use.

Use `compatible_profiles: [minimal, team-app]` to allow either exact profile
ID. Use `required_platforms: [linux, web]` to require both project directories.
Supported directory names are android, ios, linux, macos, web and windows.
A link or ordinary file cannot satisfy a directory requirement. Presence
alone does not establish SDK or build compatibility.

Both constraints are optional. To include them in a portable definition,
repeat `--compatible-profile ID` and `--require-platform PLATFORM` on
`generator create`. Import previews show any unmet constraints. The definition
can still be registered. Incompatible entries stay hidden from generator
lists, and `make` refuses to use them or substitute a shadowed built-in.
Inspect or validate the generator to see what is missing.

Use `pre_checks: [PATH-001]` to require an existing project rule to pass
before rendering. To package a generator with checks, repeat
`--pre-check ID` on `generator create`. Each ID refers to a rule in the
effective project configuration, including selected managed rule versions.
No commands or script paths are accepted.

Import review and inspection resolve IDs without evaluating project files.
Generator validation reports rule outcomes by ID. Both `make --dry-run` and
`make` evaluate the selected rules again. A failed or unavailable rule
blocks generation regardless of severity. Manual, semantic and behavioral
reviews remain pending and also block a required check. Use
`rule explain ID` for local details.

To check the generated Dart, add `post_checks: [NAMING-001]` or repeat
`--post-check ID` on `generator create`. Inspection and generator validation
resolve these IDs. Run `make TYPE NAME --dry-run` to evaluate them on
the formatted files in an isolated directory. The directory contains
only this generation's outputs. Use pre-checks for required paths in
the existing project. Rules needing Git history or manual review remain
pending. Any failed or incomplete required check blocks both preview and
creation before a journal or project file is written.

A custom generator may declare `required_dependencies` alongside `output` and
`naming`. Use a list of 1–128 distinct lowercase Pub package names (up to 255
characters each). For example, the Greenhouse panel declares
`required_dependencies: [flutter, flutter_riverpod, material_ui, riverpod]`.
Both generator lists hide the entry if a direct runtime declaration is missing.
Generation explains what to add, even when the custom generator shadows a
built-in. A development dependency, override or transitive package alone
cannot satisfy the check. Flutter requires `sdk: flutter`. Use Pub and analysis
to check actual version compatibility and imports.

When reviewing a bundle with `profile inspect-bundle FILE` or
`profile install FILE --dry-run`, look under `profile.dart_sdk` and
`profile.flutter_sdk` for declared constraints. These advisory checks use
the running Dart version and the cached Flutter version without launching
Flutter. An absent constraint produces no field. A missing Flutter cache
produces `unavailable`. Even on a catalog collision the evidence describes
the selected bundle, including when read from a pinned Git commit.

To check an installed profile without changing it, use
`devkit profile verify-install FILE --expect-descriptor SHA` with the reviewed
bundle descriptor and its SHA-256 digest. For a Git installation, include
`--from-commit SHA` with the original full commit ID and descriptor path.
The command compares the receipt, normalized catalog entry and each declared
resource against the source. Exit 4 reports drift, including missing or
unavailable paths. Exit 2 indicates invalid input such as a changed source
digest. The check leaves extra files alone and cannot establish publisher
trust or runtime compatibility.

### Start a minimal Flutter project

Use this optional step in an initialized Flutter package with the built-in
minimal profile and the Flutter SDK dependencies `flutter` and
`flutter_test` in dependencies and dev_dependencies respectively.

```sh
devkit profile scaffold minimal --dry-run --journal
devkit profile scaffold minimal --journal
```

Review the five destinations and SHA-256 digests before creation.
`DEVKIT_STARTER.md` explains how to use the responsive spacing and radius
tokens in `lib/design/app_tokens.dart`, run `test/app_tokens_test.dart`
and enable Flutter localization with `l10n.yaml` and `lib/l10n/app_en.arb`.
The command leaves dependencies, app code and navigation unchanged.
An English source alone reports `target_catalogs_missing` (exit 4) in
`l10n validate`. Add a translated catalog when ready.

Use your existing design and localization conventions if present. The
starter rejects occupied or protected outputs, common design and locale
directories and recognized competing localization packages. It cannot
detect every custom layout. The optional journal records each creation
for review if a later file fails. Use `transaction inspect ID` to check it.

Run `dart run integration_test/flutter_smoke.dart --starter-only` to test
English and Arabic in a disposable configured Flutter app. Flutter 3.50.1
emits two deprecations in its own localization output. The harness reports
them and rejects other diagnostics.

### Run the architecture examples

From this package, run
`dart run integration_test/flutter_smoke.dart --profiles-only` with Flutter on
PATH. Use `--roles-only` for the Cubit and Riverpod role checks. The
Reading Room fixture changes a method signature after preview, checks that
the CLI refuses the approved write and restores the temporary source. The
Greenhouse profile supplies the controller selector and method contract.
Omit the flag to include localization, or use `--build-web` for the
full run with production and preview Web builds. The test copies the public
fixtures into temporary projects
and removes the final `.txt` suffix from Dart sources and package manifests.
Pub may download packages. A single compiled CLI runs offline with AI disabled.
The run checks each app's generator catalog, package manifest and resolved
state packages. Each collection uses the state mechanism selected by the app.

| Project under `integration_test/fixtures` | Generation | Checks |
| --- | --- | --- |
| `openapi` | 21 minimal generators, OpenAPI list and form | File previews, conflict refusal, data conversion, validation, navigation and default UI behavior |
| `reading_room` | Import the Cubit profile, review and pin it, then run `make feature --spec feature.yaml --journal` | Custom `curated_collection` type, public shelf export, skill, naming rules, receipt, book removal, controller replacement and pending ordering |
| `greenhouse` | Import the Riverpod profile, load its pinned configuration and run `make panel watering` | Missing package and protected settings refusal, service import rule, provider updates and isolated overrides |
| `delivery` | Pin the HTTP profile and run `make interceptor trace` | Caller-supplied request IDs, response status and body preservation, malformed ID refusal and client cleanup |

With the minimal profile, use `make list` to see the types available in
the project. Preview with `make model inventory --dry-run`. Most generators
write `lib/TYPE/NAME_TYPE.dart`. Use `make feature profile` for
`lib/features/profile/profile_screen.dart` and `make test login` for
`test/login_test.dart`. The test is explicitly skipped until you supply
acceptance assertions. Provide business values for an enum, for example
`make enum property_status --var values=active,archived`. An extension
can infer a core type from its name, as in `make extension string`.

Use `dart run integration_test/flutter_smoke.dart --http-only` for the
standalone Dart interceptor example. Pub resolves `http` in the temporary
project. The test uses a loopback server and sends no credentials.

The two Flutter state examples also provide package-specific generators.
Reading Room uses `make cubit reading_progress` for bounded page navigation and
`make bloc chapter_history` for immutable navigation history. Greenhouse uses
`make provider settings` for a derived list of queued zones and
`make notifier dashboard` for the selected zone. Run these in projects using
the corresponding fixture profile. The smoke test checks each preview against
the generated file and rejects missing packages, repeated writes and
generators meant for the other state library.

Initialization can observe explicit local Pub workspace members and bounded
`prefix/*` declarations. This evidence does not select a workspace root or
alter the generated configuration. It also reports existing local skill, rule,
API contract, design and localization locations without reading their contents.
The running Dart version and any valid local Dart SDK constraint are reported
as advisory compatibility evidence. Init also shows available exact local
profile versions and keeps the profile choice explicit.

Slow asynchronous commands report activity on terminal stderr. JSON, quiet and
non-interactive invocations omit these updates.

Use `config validate --file PATH` to check an explicit project-local candidate
against the same configuration, profile and rule validation as the active file.
Use `config edit --from PATH --dry-run` to preview replacing an existing
configuration. It checks the exact captured files and current protections,
then reports both SHA-256 digests and whether the bytes differ.
On Linux with GNU `cp` and `stat`, on macOS with the system BSD tools, and
on Windows with NTFS, use `config edit --from PATH
--expect-baseline SHA --expect-candidate SHA` with the two reviewed digests to
apply the edit. The result reports the retained prior file in local backup
storage. Keep that backup private. macOS apply requires basic owner, group and
mode permissions and refuses extended ACLs and BSD file flags. Windows apply
checks owner, group and the discretionary ACL and uses an individually private
backup file. The macOS and Windows native tests are in the GitHub Actions matrix.

For historical impact, capture a graph with `core index ID --include-graph` while
the project's Git scope is clean at the intended base. Then run
`impact --git-diff --base SHA --base-snapshot ID` after committing the changes to
compare. The `historical_impact` result covers deletions and old rename paths in
the captured roots. Its provenance records observed Git state. The current
graph and its status are reported independently.

Add `--include-declarations` to a Git impact query to list public declarations
on exact current changed paths. An indexed file can have an empty declaration
list. The evidence describes declarations on changed files. Individual edits
and references require separate analysis.

Use `core graph --snapshot ID --check-current` to compare the capture's
recorded Git state with the current project. The report distinguishes an exact
clean revision match, uncommitted changes, a different HEAD, and unavailable
evidence. The command reads the saved graph and checks Git. Ignored files and
analyzer inputs remain outside that comparison.

Use `index plan-resolved-refresh REFRESH_ID GRAPH_ID` to identify affected
libraries from a saved source refresh. The command checks its source baseline
digest, clean base revision and matching graph roots. The plan reports broader
analysis requirements for unindexed or partially covered base files. Eligible
committed additions enter scoped reanalysis.
Use `index reanalyze REFRESH_ID GRAPH_ID` to resolve the eligible affected
paths and report scoped coverage after verifying the current revision and
source fingerprints.
Add `--preview-graph` to check exact live scoped membership and recorded
source fingerprints and preview the graph with per-unit provenance.
Use `--snapshot ID` to save an eligible result, or use `--dry-run` with
that option to preview its digest. Read a saved result with
`index inspect-resolved-refresh ID`.
Add `--check-baseline BASE` to check whether a recorded source baseline
matches the graph’s captured source refresh for a subsequent cycle.
Use `index plan-resolved-refresh REFRESH_ID --resolved-base ID` to plan that
cycle from the compatible saved graph.
The same `--resolved-base ID` selector works with `index reanalyze` for
guarded analysis, preview and save.
When the base graph records analyzer inputs, a preview or save requires
those exact observations to match the live inputs around resolution.
Saved graphs carry the evidence forward, and `index inspect-resolved-refresh`
reads it independently of the current project files.

Use `index --rebuild --snapshot ID --source-baseline BASE` to link a new
resolved graph to a complete source baseline at the same clean Git revision.
Capture verifies scoped source membership and fingerprints around analysis.
Before and after analysis it checks five project paths,
`.dart_tool/package_config.json`, `analysis_options.yaml`,
`devkit.yaml`, `pubspec.lock`, and `pubspec.yaml`. Capture refuses to save
if these observations change or any of the paths cannot be safely read.
`core graph --snapshot ID` reports recorded absence or the observed byte
count and SHA-256 for each input. Relative YAML includes are resolved from
the including file and recorded once per project path. Missing, cyclic,
linked or escaping includes block capture. Up to 32 local includes and
16 MiB of combined options files are supported. Package URIs, workspace
ancestors and SDK inputs are outside the local include check.
Add `--check-analyzer-inputs` to `core graph --snapshot ID` or
`index inspect-resolved-refresh ID` to compare those records with the live
project. The comparison reports added, removed, changed, and unavailable
paths. It returns exit 4 if the inputs differ or the evidence is unavailable.
`core graph` can also report Git evidence via `--check-current` in the same call.

Saved graphs report conditional import and export declarations when captured.
Older graph records report this evidence as unavailable.

Add `--include-graph` to `core diff OLD NEW` to compare conditional declaration
shapes alongside captured library nodes,
source membership, imports, and exports alongside the contract diff. Indexed
and outside-scope edges have separate deltas. Differences in capture scope or
analysis findings yield partial graph evidence.

The changed-only index inventory uses staged, unstaged, and untracked Git
paths. It reads current worktree bytes, up to 128 candidates and 1 MiB per
file. It reports unsafe paths and candidates above either bound without
updating a stored index. It also lists changes to Git-visible project inputs
that can invalidate an index, including dependency manifests, the lockfile,
DevKit and analyzer configuration, and tracked package configuration. The
report retains those changes if the current DevKit configuration is unreadable.
The initial `index` inventory scans configured roots without Git and reports
incomplete traversal when traversal would exceed the 4,096-entry limit. Both modes return
observed fingerprints and leave project files unchanged.

Use `index --snapshot ID --dry-run` to preview an immutable source baseline
and `index --snapshot ID` to save it. Then `index inspect ID` reads the saved
fingerprints, coverage, and digest independently of the current source files
and configuration. A partial capture keeps its findings and returns exit 4.
Add `--include-git` to record the observed scoped Git revision and worktree
state in the saved baseline. Inspection remains compatible with earlier records.
`index diff ID` compares the baseline against current scoped fingerprints.
It reports additions and removals when both inventories cover the same roots
without gaps, and retains known digest comparisons when coverage is partial.
Add `--changed-only` to compare only Git-visible changed candidates and report
dependency and configuration inputs independently.
Use `index diff ID --committed` to compare paths between the baseline's
recorded clean Git revision and current HEAD. Digests describe observed
worktree bytes. A dirty or unstable current observation keeps membership
evidence partial.
`index refresh ID` previews an incremental refresh from a clean recorded
revision. It labels newly read and carried hashes. Configuration changes,
incomplete comparison evidence, or a file count above the baseline limit
produce a partial preview.
Add `--snapshot ID` to save an eligible refresh as a new immutable record.
`index inspect-refresh ID` validates the record and displays its baseline
digest, Git revisions, and observed and carried entries.

## No-AI Flutter workflow

The synthetic OpenAPI fixture contains a reviewed projection for a GET list and a separate JSON request schema for a form. Copy [contract.yaml](integration_test/fixtures/openapi/contract.yaml) to the root of an existing Flutter project, then run:

```sh
devkit init
devkit api import contract.yaml
devkit api generate list item --contract contract --operation listItems
devkit api generate form edit_item --contract contract --operation addItem
devkit validate --fast
```

Use `--loading-role busy_state` and/or `--empty-role empty_state` on
`api generate list` to select shared loading and empty widgets. Use
`--submitting-role sending_state` on `api generate form` to replace the
progress indicator. Both commands accept `--error-role failure_state`.
Forms also accept `--success-role saved_state`. A custom failure widget
receives no exception details. The list retains its Retry button and the
form announces feedback through a live region. Each argument names a project or pinned profile
infrastructure role. Configure discovery roots and public exports first.
Each role must resolve to one concrete, non-generic Flutter widget with
an unnamed constructor callable without arguments. The CLI resolves all
selected roles together and imports each library once. A missing, ambiguous
or incompatible selection stops generation before writing. Omitted roles keep
the standard indicators, empty state, retry and submission protections.

Use `--retry-role` on lists and `--submit-role` on forms to reuse an action
button. Its unnamed constructor must accept named `String label` and
`void Function()? onPressed` parameters with no other required arguments.
The nullable callback disables submission while the request is pending.
Use separate logical roles for actions and status widgets.

Declare defaults in a pinned profile or `devkit.yaml` to reuse shared
widgets without repeating flags. Each entry names an infrastructure role.
Run `core validate --json` to check all configured defaults without writing
files. The `api_widget_roles` result lists each role, its slots and the
consumer check. An undeclared role is `unconfigured`. A resolved class
that cannot fill its slots is `incompatible`. Role discovery keeps its own
status so ambiguous declarations and exports remain visible.

The project overrides individual profile entries and command flags override
the corresponding project or profile entry. The selected roles must resolve
in the project's discovery roots. A missing selection stops generation.

```yaml
api_widget_roles:
  list: {loading: busy_state, empty: empty_state, error: failure_state, retry: inventory_action}
  form: {submitting: sending_state, error: failure_state, success: saved_state, submit: inventory_action}
```

Import the generated files under `lib/devkit_generated/`. Pass a loading callback to the list and a submission callback to the form. Your application owns transport, auth, pagination, localization, navigation, and business behavior.

The [Flutter smoke test](integration_test/flutter_smoke.dart) exercises these commands with real Flutter analysis and widget tests. Run `dart run integration_test/flutter_smoke.dart` with Flutter 3.50.1 on your path. Add `--build-web` to compile the generated fixture for Web.

Exit codes, configuration examples, and verification limits are in [the usage guide](doc/usage.md). File access and trust boundaries are in [SECURITY.md](SECURITY.md).
