# Command registry

Existing CLI grammar is implemented in [cli.dart](../../packages/flutter_devkit/lib/src/cli.dart) and described in [the package usage guide](../../packages/flutter_devkit/doc/usage.md). T-000 inventories commands from those sources. Verification is pending the T-001 baseline.

| Capability | Current command groups | Evidence paths |
| --- | --- | --- |
| C01, E03, E21, E22 | `init`, `doctor`, `status`, `config show`, `config validate` | foundation and CLI workflow tests |
| C01.6 | `doctor` reports local Flutter SDK cache and project pin evidence alongside launcher discovery | `test/doctor_sdk_cli_test.dart`, `test/maintenance_test.dart` |
| C01.7 | `init` reports bounded pre-confirmation project discovery with separate advisory candidates | `test/init_cli_test.dart`, `test/project_discovery_test.dart` |
| C32.7 | `config show` redacts recognized credentials in human and JSON output | `test/foundation_test.dart`, `test/security_test.dart` |
| C01.8 | `--quiet`, `--verbose`, `--no-color` | `test/cli_output_test.dart`, Linux executable PTY check |
| C01.9 | Terminal `init` returns exit 130 for unconfirmed input | `test/init_cli_test.dart`, Linux executable PTY check |
| C01.11 | `config validate --file PATH` | `test/config_candidate_cli_test.dart`, `test/project_config_test.dart` |
| C01.12 | `config edit --from PATH --dry-run` | `test/config_edit_cli_test.dart`, `test/project_config_test.dart` |
| C01.15 | `config edit --from PATH` reports exit 7 without either reviewed digest | `test/config_edit_cli_test.dart` |
| C01.13 | Linux, macOS and Windows NTFS `config edit --from PATH --expect-baseline SHA --expect-candidate SHA` | `test/config_edit_cli_test.dart`, `test/config_edit_writer_test.dart` |
| C02, C11, E01, E02 | `profile list`, `profile inspect`, `profile import`, `generator list`, `make list`, `make TYPE NAME` | profile and generation tests |
| C11.6, C02.15 | `generator list`, `make list`, `make TYPE NAME` | Optional per-generator `required_dependencies` checks direct runtime declarations. See generation_test.dart and the Greenhouse Flutter workflow. |
| E02.3 | `generator inspect TYPE` | Effective custom definition metadata. Exit 4 for missing dependencies or template evidence and undeclared bindings. |
| E02.4 | `generator validate TYPE` | Exit 3 for definition errors, exit 4 for unavailable evidence. Does not render or write. |
| E02.5 | `generator create TYPE FILE --template PATH --output DIR --naming PATTERN [--input KEY] [--requires PACKAGE] [--dry-run]` | Create one inline generator definition. Verified by template_cli_test.dart. |
| E02.6 | `generator import FILE --dry-run`, `generator import FILE --expect-baseline SHA --expect-candidate SHA --expect-generator SHA` | Register a new name under project generators with exact source and configuration approval. |
| E02.7 | `generator inspect TYPE`, `generator validate TYPE`, `make TYPE NAME --var KEY=VALUE` | A required_when target needs a nonblank override on a match and uses its declared fallback otherwise. |
| E02.8 | `generator create TYPE FILE --template PATH --output DIR --naming PATTERN --template-version VERSION` | Package the captured text with an exact version and UTF-8 digest. Validation and make enforce pins. |
| E02.9 | `generator create ... --compatible-profile ID --require-platform PLATFORM` | Repeat for allowed profiles and required real platform directories. Import review reports compatibility. |
| E02.10 | `generator create ... --pre-check ID` | Repeat for required rule IDs. Validation reports outcomes. Rendering requires every selected check to pass. |
| E02.11 | `generator create ... --post-check ID` | Repeat for required rule IDs. Use make with --dry-run for actual staged output validation. |
| E02.12 | `make TYPE NAME`, `make list`, `make feature --spec FILE` | The type list is reserved. A feature draft supplies its own name. Repeated draft selectors are invalid. |
| E02.13 | `make TYPE NAME` | Preview and creation recheck exact regular template files and enforce the 16 MiB UTF-8 source limit with or without a pin. |
| E02.14 | `generator create ... --template-engine mason`, `make TYPE NAME --var FLAG=true` | Opt-in Mason source sections use declared boolean strings. No external hooks, lambdas or partials. |
| E02.15 | `make TYPE NAME [--journal] --expect-plan SHA`, `make feature --spec FILE --expect-plan SHA` | Supply the plan_sha256 from dry-run to require the same project, profile, command, draft identity, journal choice and formatted output manifest before writing. |
| E02.2 | `profile import FILE`, `profile validate ID VERSION` | Catalog admission and reload reject invalid inline sections, undeclared inputs, unsafe static patterns and generator hook directives. |
| E02.1, C11.3 | `make command_receipt logout`, `make desktop_panel settings` | Declarative definitions default to `{{name}}_TYPE.dart` only if naming is omitted. Portable creation requires an explicit pattern. |
| E02.1 | `generator create summary`, `generator import`, `generator validate summary`, `make summary logout_receipt` | See the complete version, review, rule and public binding arguments in flutter_smoke.dart --custom-only. |
| E01.3 | `make cubit NAME`, `make bloc NAME`, `make provider NAME`, `make notifier NAME` | Explicit reference profiles only. The minimal profile stays independent of state packages. |
| E01.4 | `make interceptor NAME` | The Delivery profile generates a request correlation wrapper using package:http. |
| E01.1, C11.2 | `make enum property_status --var values=active,archived`, `make feature profile`, `make test login` | The minimal profile accepts explicit enum values, creates a feature screen and leaves test assertions for the developer. |
| E01.2, E35.2 | `profile scaffold minimal [--journal] [--dry-run]` | Explicit create-only Flutter starter with a guide, tokens, token test and English ARB setup. |
| C52.3 | `profile inspect-bundle FILE` | `test/profile_bundle_cli_test.dart`. Checks the descriptor and exact project-scoped bundle member bytes. Exit 4 reports an occupied exact profile destination. |
| C52.4 | `profile export-bundle ID VERSION OUTPUT [--resource PATH ...] [--license ID] [--dry-run]` | `test/profile_bundle_cli_test.dart`. Exports a deterministic descriptor and byte-exact selected resources through protected create-only writes. |
| C52.5 | `profile install FILE --dry-run` | `test/profile_bundle_cli_test.dart`. Reports reviewed digests and version-scoped destinations. Exit 4 reports blocked destinations. |
| C52.6 | `profile install FILE --expect-descriptor SHA` | Installs an exact reviewed local bundle. The same descriptor digest resumes an interrupted publication or verifies an already installed copy. |
| C52.7 | `profile inspect-bundle FILE --from-commit SHA` | Inspects exact regular blobs from a full local Git commit ID, reporting object IDs and bundle digests. Collision still returns exit 4. |
| C52.8 | `profile install FILE --from-commit SHA [--dry-run or --expect-descriptor SHA]` | Reviews and installs immutable bundle blobs. Recovery requires the same commit, descriptor path and digest. Profile activation remains separately reviewed. |
| C52.9 | `profile verify-install FILE [--from-commit SHA] --expect-descriptor SHA` | Read-only receipt, catalog and member comparison. Exit 4 for drift, exit 2 for invalid reviewed inputs. |
| C52.10 | `profile inspect-bundle`, `profile install`, `profile verify-install` | Optional advisory profile.dart_sdk and profile.flutter_sdk evidence is evaluated on the selected manifest. |
| E04–E06, E08 | `core discover`, `core validate`, `core find`, `core index`, `core snapshots`, `core diff` | infrastructure and core snapshot tests |
| E06.3 | `core discover`, `core validate`, `make TYPE NAME` | Optional `infrastructure_roles.ROLE.source` filters by exact project-relative declaration path within configured discovery. |
| E06.5 | `core validate`, `generator validate`, `make`, `core index`, `core diff` | Optional role `required_methods` checks declared public instance names after identity resolution. Incompatible roles report missing names and cannot bind a generator. |
| E06.6 | `core validate`, `core index`, `core diff`, `make` | Typed `required_methods` entries check exact non-generic method shapes. `signature_mismatches` lists incompatible methods separately from missing names. |
| E06.7 | `profile import`, `profile export`, `profile inspect`, `profile use`, `profile diff` | Exact profiles support `infrastructure_roles`. Active inspection and pin previews report counts. Diffs report changed identifiers without method bodies. |
| E06.8 | core discover, core validate, make, core index, core diff | Competing imports require a public library_uri. Unresolved choices report ambiguous_import and import_candidates. Selected choices add selected_import. |
| E06.9 | `core validate`, `make`, `core diff` | required_static_fields maps public field names to exact analyzer types. Missing and mistyped static fields prevent binding. |
| E06.10 | `core validate`, `make`, `core diff` | required_variable_type checks a public top-level variable with exact type text. Wrong type or kind yields variable_type_mismatch. |
| E08.5 | `core index ID`, `core diff OLD NEW` | Captures selector metadata only. generator_impact reports affected_generators plus coverage on both sides. |
| E08.6 | `core index ID`, `core diff OLD NEW` | api_widget_impact reports affected_slots using captured list and form defaults. Missing historical evidence is distinct from an empty map. |
| E05.4 | `core inspect NAME_OR_ID --json` | Read-only signatures, public imports and associated role candidates. Exit 4 for ambiguous or incomplete evidence, 5 for missing declarations with complete scope. |
| E05.5 | `core usage NAME_OR_ID --json` | Read-only resolved references in configured roots. Usage locations are one-based. Ambiguous selections have no locations. Exit 4 for incomplete scope or ambiguity and 5 for absent symbols with complete scope. |
| C03, C04, C28, E34 | `skill list`, `rule list`, `rule validate`, `validate` | guidance and CLI workflow tests |
| C10, C26, C31, E29, E32 | `feature import`, `feature list`, `feature inspect`, `feature pending`, `feature export` | feature and handoff tests |
| C16, E24, E25 | `api import`, `api list`, `api operations`, `api diff`, `api generate list`, `api generate form` | contract tests and Flutter smoke fixture |
| E06.2, E07.2 | `api generate list NAME --contract ID --operation OP --loading-role ROLE` | Opt in to a compatible public no-argument Flutter loading widget. |
| E06.2, E07.4–5 | `api generate list NAME --contract ID --operation OP --empty-role ROLE` and `api generate form NAME --contract ID --operation OP --submitting-role ROLE` | Reuse public no-argument widgets for empty results and pending submissions. |
| E06.2, E07.6–7 | `api generate` with `--error-role ROLE` for lists or forms and `--success-role ROLE` for forms | Keep list retry and live form feedback. Widgets receive no error details. |
| E06.2, E07.8–9 | `api generate list` with `--retry-role ROLE` and `api generate form` with `--submit-role ROLE` | Require a shared action widget with a named String label and nullable no-argument void callback. |
| E06.11 | `profile import`, `profile diff`, `api generate` | Resolve api_widget_roles by slot. Project overrides the exact profile, then explicit flags override both. |
| E06.12 | `core validate --json` | Report configured widget roles and sorted slots separately from declaration status. Invalid selections return 3. |
| C16.7 | `api inspect FILE` | Reads an explicit local Swagger 2.0 JSON or YAML file. Reports source SHA-256, operation identities, response status codes and parameter evidence. Unresolved references and conflicting body declarations return exit 4. |
| C16.8 | `api import FILE`, `api list`, `api operations CONTRACT` | Imports a bounded Swagger 2 inventory projection with the original source digest. Replays captured operations from the catalog independently of the original file. |
| C16.9 | `api inspect FILE`, `api operations CONTRACT` | Resolves Swagger 2 references to local reusable response definitions with a 32-entry chain limit. Lists resolved status codes and retains diagnostics for unresolved responses. |
| C16.10 | `api diff OLD NEW` | Compares two stored Swagger 2 inventories by exact method and path. Reports changed parameters and response codes, potential breaking changes, unresolved evidence, and unverified schema compatibility. |
| C16.11 | `api inspect FILE` | Reports exact source SHA-256 and positional request metadata from an explicit Postman v2.1 collection. Templated URLs and incomplete declarations retain partial evidence. |
| C16.12 | `api import FILE`, `api list`, `api operations CONTRACT` | Imports a minimized Postman v2.1 request inventory and replays it offline with exact original source provenance. Incomplete declarations retain their diagnostics. |
| C16.13 | `api inspect FILE --example` | Reports exact source SHA-256 and observed JSON types and field presence. Empty arrays retain unknown item evidence. Schema compatibility stays unverified. |
| C16.14 | `api import FILE --example`, `api inspect CONTRACT --stored` | Stores bounded example structure and exact source provenance. Offline replay keeps example authority and unverified schema compatibility. |
| C16.15 | `api validate FILE` | Checks operation and parameter declarations in an explicit local OpenAPI 3 draft before import. Reports exact source provenance and path binding gaps. Schema validation stays unverified. |
| C16.16 | `api validate FILE` | Reports counts of reachable local targets and unresolved references in effective parameters, request bodies and responses. Literal examples stay outside reference traversal. |
| C16.17 | `api validate CONTRACT --stored` | Checks an exact OpenAPI, Swagger or Postman catalog record. Reports the stored SHA-256 and captured source SHA-256 when available, and keeps example observations in their own inspection workflow. |
| C16.18 | `api validate FILE`, `api validate CONTRACT --stored` | Reports declared OpenAPI request and response media types, including local reusable declarations and multipart. Unresolved content keeps the report partial. |
| C16.19 | `api inspect FILE`, `api operations CONTRACT`, `api validate CONTRACT --stored` | Reports effective Swagger 2 consumes and produces declarations with inherited or operation evidence. Preserves empty overrides, unresolved metadata and legacy inventories. |
| C16.20 | `api validate FILE`, `api validate CONTRACT --stored` | Reports OpenAPI security alternatives, inherited requirements, anonymous overrides and local scheme types. Enforcement remains unverified. |
| C16.21 | `api inspect FILE`, `api operations CONTRACT`, `api validate CONTRACT --stored` | Reports effective Swagger 2 security alternatives and scheme types from a minimized capture. Unresolved schemes and older records retain explicit evidence limits. |
| C16.22 | `api diff OLD NEW` | Compares two Postman captures by observed relative method and path. Reports one-sided declarations, ambiguous duplicates and incomplete requests with both source digests. |
| C16.23 | `api inspect FILE` | Inspects a version 1 `manual_api_contract` document. Each operation declares `id`, `method`, `path`, `parameters`, `request_media_types` and `responses`. Use `null` for unknown parameters, media or statuses and `[]` for a known empty declaration. |
| C16.24 | `api import FILE`, `api operations CONTRACT`, `api validate CONTRACT --stored` | Stores versioned manual declarations in the guarded catalog. Offline replay preserves explicit unknowns, original provenance, media observations and unverified schema status. |
| C16.25 | `api diff OLD NEW` | Compares two stored manual declarations by operation ID. Reports additions, removals, changed declared fields and unresolved operations with both source digests. Schema compatibility remains unverified. |
| C16.26 | `api validate FILE`, `api validate CONTRACT --stored` | Reports bounded declared OpenAPI payload types and type-level nullability by request and response media. Retains missing and unresolved shape evidence and unverified schema status. |
| C16.27 | `api validate FILE`, `api validate CONTRACT --stored` | Reports bounded immediate payload properties, explicitly declared requiredness, array item types and enum counts. Retains unresolved flags and counts withheld property names. |
| C16.28 | `api validate FILE`, `api validate CONTRACT --stored` | Traverses bounded nested OpenAPI payload objects and arrays. Preserves repeated local schema evidence, recursive gaps and explicit depth limits. |
| C16.29 | `api diff OLD NEW` | Reports declared OpenAPI payload root type, type-level nullability and media changes on matching changed operations. Preserves ambiguous and incomplete evidence with unverified schema compatibility. |
| C16.30 | `api diff OLD NEW` | Reports both exact stored catalog paths and SHA-256 digests. Preserves separately captured original source provenance for Swagger, Postman and manual declaration records. |
| C16.31 | `api diff OLD NEW` | Reports declared nested OpenAPI property additions, removals and requiredness changes on matched media. Preserves coordinates for array item properties and incomplete declarations. |
| C16.32 | `api diff OLD NEW` | Highlights narrowed declared request types, broadened declared response types, new request property requirements and removed response property guarantees. Schema compatibility remains unverified. |
| C16.33 | `api diff OLD NEW` | Compares effective OpenAPI security declarations on matching changed operations. Reports inherited and anonymous alternatives, safe scheme metadata and unverified scope identities and enforcement. |
| C16.34 | `api import FILE`, `api operations CONTRACT`, `api validate CONTRACT --stored`, `api diff OLD NEW` | Captures exact OpenAPI source provenance and preserves legacy catalog reads. Model and Flutter generation consume the normalized document. |
| C16.35 | `api import`, `api validate`, `api operations`, `api diff` | Reports OpenAPI `info.version` as an opaque author-declared label, independently of dialect and record version. |
| C16.36 | `api inspect`, `api import`, `api validate --stored`, `api operations`, `api diff` | Swagger 2 inventories report exact bounded API version labels when captured. Legacy records retain their previous output. |
| C16.37 | `api validate`, `api diff` | Reports OpenAPI request body requiredness, distinguishing optional defaults, absent bodies and unresolved or invalid declarations. |
| C16.38 | `api diff OLD NEW` | Compares bounded effective OpenAPI parameter names, locations and requiredness and reports unresolved evidence. |
| C16.39 | `api diff OLD NEW` | Flags newly required OpenAPI request bodies and effective parameters when prior evidence supports a directional finding. |
| C16.40 | `api validate FILE`, `api validate CONTRACT --stored` | Reports bounded schema types, nullability and enum counts for effective OpenAPI parameters. |
| C16.41 | `api validate FILE`, `api validate CONTRACT --stored` | Reports normalized media and types from single parameter content declarations with incomplete evidence for ambiguous forms. |
| C16.42 | `api diff OLD NEW` | Compares effective parameter schema declarations by name and location, with coverage gaps explicit. |
| C16.43 | `api diff OLD NEW` | Flags narrowed known parameter types and changed declared parameter media without asserting runtime compatibility. |
| C16.44 | `api validate FILE`, `api validate CONTRACT --stored` | Checks operation-level `x-devkit-pagination` with `mode` (cursor, offset or page), `position_parameter` and optional `size_parameter`. Runtime behavior remains unverified. |
| C16.45 | `api diff OLD NEW` | Compares explicit pagination modes and query bindings. Reports added and removed declarations and incomplete evidence. |
| C16.46 | `api validate FILE`, `api validate CONTRACT --stored` | Cursor pagination can declare `continuation` with `response_status`, `media_type` and `property`. Reports bounded observed schema and missing evidence. |
| C16.47 | `api diff OLD NEW` | Compares explicitly bound cursor continuation response properties with incomplete evidence visible. |
| C21.5 | `mock generate FILE` | Generates required nested objects and arrays with deterministic seeds, schema bounds and explicit refusal for unsupported inputs. |
| C21.6 | `mock generate FILE --scenario nullables` | Emits null for required fields declared nullable after checking supported schema constraints. |
| C21.7 | `mock generate FILE --scenario error` | Generates a synthetic fixture from an explicitly selected standalone error object schema. Fixture reports include exact schema path and SHA-256. |
| C21.8 | `mock generate CONTRACT --stored --scenario error --operation ID --status CODE --media TYPE` | Generates a fixture from a selected stored OpenAPI error response and reports exact capture provenance. |
| C21.9 | `mock generate CONTRACT --stored --scenario error --operation ID --status CODE --media TYPE` | Resolves bounded nested local schemas for required properties and array items from the same record. |
| C21.10 | `mock generate CONTRACT --stored --scenario success --operation ID --status CODE --media TYPE` | Generates synthetic data from a selected concrete 2xx response schema. |
| C21.11 | `mock generate CONTRACT --stored --scenario pagination --operation ID --status CODE --media TYPE --rows N` | Generates a caller-sized object list from a selected success response on an explicitly declared page or offset operation. Runtime is reported as unverified. |
| C21.12 | `mock generate FILE --scenario boundary --bound minimum\|maximum [--property NAME]` | Generates an explicit declared boundary for a standalone root object list or required top-level numeric property. |
| C21.13 | `mock generate FILE --scenario boundary --bound minimum\|maximum --property NAME` | Generates a declared length boundary for a required top-level string under the synthetic generation cap. |
| C21.14 | `preview SCOPE NAME --contract ID --operation ID --status CODE [--seed N]` | Generates a create-only development entrypoint for an active feature and stored OpenAPI JSON list. The returned path can be selected with `flutter run --target PATH`. |
| C21.15 | `preview SCOPE NAME --contract ID --operation ID --status CODE [--seed N]` | The generated list preview provides independent appearance and direction controls. |
| C21.16 | `preview SCOPE NAME --kind form --contract ID --operation ID` | Generates a create-only synthetic form entrypoint and reports exact stored request provenance and simulated submission. |
| C21.17 | `mock generate CONTRACT --stored --scenario pagination --operation ID --status CODE --media TYPE --rows N --items-property NAME` | Generates a bounded cursor envelope with a caller-sized object list and a synthetic required string continuation. |
| C21.18 | `mock generate CONTRACT --stored --scenario pagination --operation ID --status CODE --media TYPE --rows N --items-property NAME --null-continuation` | Emits JSON null for the selected declared nullable cursor continuation. |
| C21.19 | `preview SCOPE NAME --contract ID --operation ID --status CODE [--seed N]` | The generated list preview simulates refresh failure and retry with prior rows visible. |
| C21.2 | `mock generate FILE`, `mock generate CONTRACT --stored`, `preview SCOPE NAME` | Verified seeded fixture scenarios, isolated refresh and form validation, unknown assumptions, and exact local source provenance. |
| C21.20 | `mock generate FILE --scenario missing_optional --omit-property NAME` | Verifies the named optional property is absent in the generated standalone object fixture. |
| C21.21 | `mock generate FILE` | Generate deterministic numeric and boolean fixtures from bounded enums subject to declared types and numeric limits. |
| C21.22 | `mock generate FILE` | Generate deterministic string fixtures from authorized schema enums subject to declared lengths and credential filtering. |
| C21.23 | `mock generate FILE` | Generate fixtures from explicit single-scalar nullable OpenAPI 3.1 type unions with bounded enum intersection and exact source evidence. |
| C21.24 | `mock generate FILE` | Generate explicit null for supported standalone scalar enums when the schema admits null and no bounded nonnull witness is available. |
| C21.25 | `mock generate FILE` | Generate an explicit null-only cursor continuation from a selected stored response while preserving bounded seeded rows and exact provenance. |
| C21.26 | `preview SCOPE NAME --kind form --contract ID --operation ID` | Verify independent light and dark appearance and LTR and RTL direction at narrow and desktop widths while retaining entered form values. |
| C21.27 | `preview SCOPE NAME --kind form --contract ID --operation ID` | Preview bounded schema-declared string choices using ordinal synthetic labels, with original values and defaults withheld. |
| C21.28 | `preview SCOPE NAME --contract ID --operation ID` | Verify keyboard traversal and activation in the isolated Flutter list and form previews. |
| C21.29 | `mock generate CONTRACT --stored --feature SCOPE/NAME` | Associate a stored synthetic fixture with a caller-selected active feature and report exact feature and contract fingerprints. |
| C21.30 | `mock generate CONTRACT --stored --scenario empty --operation ID --status CODE --media TYPE` | Generate an explicitly selected stored success fixture as an empty object or list when the captured schema permits it. |
| C21.31 | `mock generate CONTRACT --stored --scenario nullables --operation ID --status CODE --media TYPE` | Generate nullable fixtures from explicitly selected stored response schemas with dialect-specific declarations, local references and enum constraints. |
| C21.32 | `mock generate CONTRACT --stored --scenario boundary --bound minimum\|maximum` | Generate declared numeric, string and root array boundary fixtures from exact stored success responses with local references. |
| C21.33 | `mock generate CONTRACT --stored --scenario missing_optional --omit-property NAME` | Generate a seeded stored success fixture with an explicitly selected optional property omitted while preserving required fields and exact provenance. |
| C22, C27, C32, C36, C37, C50 | `l10n audit`, `mcp serve`, `security secrets`, `changes`, `upgrade flutter`, `workflow validate`, `workflow run` | scoped package tests |
| C02 | `profile validate [ID VERSION]` | `test/profiles_test.dart`, `test/cli_workflow_test.dart` |
| C03, C04 | `skill inspect NAME`, `skill validate [NAME]`, `rule inspect ID` | `test/guidance_test.dart`, `test/cli_workflow_test.dart` |
| C06 | `decision add FILE`, `decision list`, `decision search QUERY`, `decision inspect ID` | `test/decisions_test.dart`, `test/decision_cli_test.dart` |
| C06.6–C06.9 | `decision inspect ID --verify-links` | `test/decision_cli_test.dart`. Reports metadata-only evidence for feature, ADR, rule, skill, and configured template links, with partial results and exit 4 for unresolved links. |
| C12.3 | `template list` | `test/template_cli_test.dart`. Lists effective custom generator templates and reports missing or invalid files with exit 4. |
| C12.4 | `template inspect GENERATOR`, `template validate GENERATOR` | `test/template_cli_test.dart`. Exact effective generator lookup, source checks and redacted diagnostics. |
| C12.5 | `template extract SOURCE OUTPUT --replace NAME=LITERAL` | `test/template_cli_test.dart`. Developer-guided extraction with dry-run parity and a golden `make` round trip. |
| C12.6 | `template create OUTPUT --from-skills NAME --example PATH --replace NAME=LITERAL` | `test/template_cli_test.dart`. Creates a template from one explicit active or exact-version skill example. |
| C12.7 | `template extract FEATURE [--root PARENT]` | Read-only ordered Dart inventory with source_sha256. Minimal defaults to lib/features. Other profiles supply a parent. |
| C12.8 | `template extract FEATURE --output DIR --replace NAME=LITERAL [--exclude FILE] (--dry-run or --expect-plan SHA)` | Exact exclusions are feature-relative. The full source set and output selection are bound to approval. Apply appends .tmpl and records a journal. |
| C12.10 | File and skill forms above accept `--expect-plan SHA` from `--dry-run`. | Optional approved apply checks source and destination fingerprints and journals the creation. The original direct forms remain available. |
| C04.4 | `rule explain ID` | `test/rule_explain_cli_test.dart`. Evaluates one exact effective rule and reports its evidence. |
| C04.5 | `rule add FILE` | `test/rule_catalog_cli_test.dart`. Creates a managed local rule version with optional dry-run evidence. |
| C04.6 | `rule inspect ID VERSION`, `rule list --versions` | `test/rule_catalog_cli_test.dart`. Checks one exact record or lists bounded managed metadata. |
| C04.7 | `config show`, `rule list`, `rule inspect ID`, `rule explain ID`, `rule validate` | `test/rule_catalog_cli_test.dart`. Normal effective commands honor explicit managed rule version pins. |
| C04.8 | `rule list`, `rule inspect ID`, `rule explain ID`, `decision inspect ID --verify-links` | `test/rule_catalog_cli_test.dart`. Active managed references report the exact selected version and manifest path. |
| C04.9 | `rule explain ID`, `rule validate` | `test/import_rule_cli_test.dart`. Checks configured exact direct and conditional Dart import URIs. |
| C04.10 | `rule explain ID`, `rule validate`, `validate --fast` | `test/import_rule_cli_test.dart`. Adds explicit `config.uri_prefixes` to the exact import validator. |
| C04.11, C28.4 | `validate --changed-only` | `test/changed_validation_cli_test.dart`. Runs fast checks from scoped local Git change evidence. |
| C04.12 | `rule explain ID`, `rule validate`, `validate --changed-only` | `test/import_rule_cli_test.dart`, `test/changed_validation_cli_test.dart`. Checks separate `forbidden_exports` declarations. |
| C04.13 | `rule explain ID`, `rule validate`, `validate --changed-only` | `test/inheritance_rule_cli_test.dart`, `test/changed_validation_cli_test.dart`. Checks exact type names in direct Dart inheritance clauses. |
| C10.3 | `feature spec validate FILE`, `feature spec validate SCOPE NAME` | `test/feature_spec_cli_test.dart`. Checks draft or exact recorded schema and reports identity and counts. |
| C10.4 | `feature import`, `feature inspect`, `feature spec validate`, `feature plan`, `feature export` | `test/feature_spec_cli_test.dart`, `test/handoff_test.dart` and `test/mcp_cli_test.dart`. Preserve v1 and carry recorded v2 profile provenance. |
| C10.5 | `feature spec migrate FILE OUTPUT` | `test/feature_spec_cli_test.dart`. Creates an explicit schema v2 candidate with unknown profile fields and preserves the input. |
| C10.6 | `feature plan SCOPE NAME` | `test/feature_plan_cli_test.dart`. Compares recorded v2 profile provenance with effective configuration and flags pending review. |
| C10.8 | `feature import`, `feature inspect`, `feature spec validate`, `feature plan`, `feature export` | Schema v3 requires `navigation` and `permissions`. Use `null` for unknown or `[]` for none. Navigation entries contain `id`, `kind` (`entry`, `transition`, or `post_success`) and `destination`. Permission entries contain `id` and `requirement`. Use `null` on a destination or requirement when its value is unknown. Validation reports counts and plan lists pending reviews. |
| C10.9 | `feature spec migrate FILE OUTPUT --to 3` | Creates a separate v3 candidate from v1 or v2. New sections are unknown, existing fields are preserved, and the default target remains v2. |
| C10.10 | `feature edit SCOPE NAME FILE --dry-run` | Previews a project-local candidate with the same active identity. Reports exact input SHA-256 digests and changed validated field names, and honors effective protections for the active path. Formatting changes can produce a new digest with an empty field list. |
| C10.11 | `feature edit SCOPE NAME FILE --expect-baseline SHA --expect-candidate SHA` | Applies both previewed digests, preserves the original in private recovery storage, and reports the backup path. Use that file as the candidate in a new preview and reviewed apply to restore it. |
| C10.12 | `feature spec validate FILE`, `feature plan SCOPE NAME`, `feature export SCOPE NAME` | Persist versioned stored OpenAPI binding intent with explicit unknown states and retain it in feature planning and bounded portable exports. |
| C10.13 | `feature spec migrate FILE OUTPUT --to 4` | Explicitly migrate supported older feature records to create-only v4 candidates, preserving recorded navigation, permissions and profile provenance and initializing API bindings as unknown. |
| C10.14 | `mock generate SCOPE/NAME --api-binding ID --status CODE --media TYPE` | Generate an explicitly selected stored response fixture through recorded feature API binding intent, reporting exact feature and contract fingerprints. |
| C10.15 | `preview SCOPE NAME --api-binding ID` | Generate an isolated Flutter list or form preview through a selected recorded API binding with exact feature and schema evidence. |
| C10.16 | `feature spec validate FILE`, `feature plan SCOPE NAME`, `feature export SCOPE NAME` | Retain typed business rules with explicit unknowns through feature validation, guarded edits, planning and portable export. |
| C10.17 | `feature spec migrate FILE OUTPUT --to 5` | Explicitly migrate older feature drafts to create-only v5 candidates with prior API bindings and typed sections preserved and business rules initialized as unknown. |
| C10.18 | `feature context SCOPE NAME [--max-bytes N]` | Build bounded read-only context from one exact active feature specification and its effective scoped decisions, retaining redacted typed evidence and both source and export fingerprints. |
| C10.19 | `feature prompt SCOPE NAME [--max-bytes N]` | Render a deterministic portable implementation prompt from a bounded exact recorded feature and scoped decision context without invoking a provider. |
| C10.20 | `feature resume SCOPE NAME [--expect-source SHA] [--max-bytes N]` | Refresh scoped feature context in a bounded read-only resume report and compare the exact current source with a caller-provided prior fingerprint. |
| C10.21 | `make feature --spec FILE` | Generate a create-only feature scaffold from an exact project-local feature specification using the effective generator and reported source provenance. |
| C10.22 | `feature spec validate FILE`, `feature plan SCOPE NAME`, `feature context SCOPE NAME` | Schema v6 requires `related_features`. Use `null` for unknown, `[]` for none, or entries with a unique `id` and `feature` set to an exact `SCOPE/NAME` or `null`. |
| C10.23 | `feature spec migrate FILE OUTPUT --to 6` | Explicitly migrate older feature drafts to create-only v6 candidates with earlier typed sections preserved and related features initialized as unknown. |
| C10.24 | `feature spec validate FILE`, `feature plan SCOPE NAME`, `feature context SCOPE NAME` | Schema v7 requires `tests`. Use `null` for unknown, `[]` for none, or entries with a unique `id` and a nonempty or `null` `requirement`. |
| C10.25 | `feature spec migrate FILE OUTPUT --to 7` | Explicitly migrate older feature drafts to create-only v7 candidates with earlier typed sections preserved and test requirements initialized as unknown. |
| C10.26 | `feature spec validate FILE`, `feature plan SCOPE NAME`, `feature context SCOPE NAME` | Schema v8 requires `skill_versions` and `rule_versions`. Use `null` for unknown, `[]` for none, or entries with a unique catalog-compatible `id` and an exact semantic or `null` `version`. |
| C10.27 | `feature spec migrate FILE OUTPUT --to 8` | Explicitly migrate older feature drafts to create-only v8 candidates with earlier typed sections preserved and skill and rule versions initialized as unknown. |
| C10.28 | `feature spec validate FILE`, `feature plan SCOPE NAME`, `feature context SCOPE NAME` | Schema v9 requires `presentation`. Use `null` for unknown or a mapping with a nullable `type`, optional `title_field`, `subtitle_field`, `image_field` and per-property `fields`. Field options record `format`, `component` and `visible`. |
| C10.29 | `feature spec migrate FILE OUTPUT --to 9` | Explicitly migrate older feature drafts to create-only v9 candidates with earlier typed sections preserved and presentation initialized as unknown. |
| C10.30 | `preview SCOPE NAME --api-binding ID --status CODE --feature-presentation` | Select the recorded v9 list title and optional subtitle using a recorded binding or explicit contract and operation. The selected fields must satisfy the stored response and display safety checks. The report contains the feature, contract and selected fields. |
| C10.31 | `feature spec validate FILE`, `feature plan SCOPE NAME`, `feature context SCOPE NAME` | Schema v10 requires `role_bindings`. Use `null` for unknown, `[]` for none, or entries with a unique `id` and nullable `role` and `contract_id`. Use exact `package:` or `project:` Dart contract identities. |
| C10.32 | `feature spec migrate FILE OUTPUT --to 10` | Explicitly migrate older feature drafts to create-only v10 candidates with earlier typed sections preserved and role bindings initialized as unknown. |
| C10.33 | `feature spec validate FILE`, `feature plan SCOPE NAME`, `feature context SCOPE NAME` | Schema v11 requires `pagination`, `cache` and `forms`. Use `null` for unknown or `[]` for none. Pagination entries have a unique `id`, nullable `mode` and nullable `api_binding`. Cache and form entries have a unique `id` and nullable `requirement`. |
| C10.34 | `feature spec migrate FILE OUTPUT --to 11` | Explicitly migrate older feature drafts to create-only v11 candidates with earlier typed sections preserved and pagination, cache and form requirements initialized as unknown. |
| C10.35 | `feature spec validate FILE`, `feature plan SCOPE NAME`, `feature context SCOPE NAME` | Schema v12 requires `design_requirements` and `pending_implementation`. Use `null` for unknown or `[]` for none. Design entries have a unique `id`, nullable `role` and nullable `requirement`. Pending implementation entries have a unique `id` and nullable `requirement`. |
| C10.36 | `feature spec migrate FILE OUTPUT --to 12` | Explicitly migrate older feature drafts to create-only v12 candidates with earlier typed sections and local design references preserved and new sections initialized as unknown. |
| C06, C14, E32 | `feature export SCOPE NAME --include-decisions` | `test/handoff_test.dart`, `test/cli_workflow_test.dart`, `test/mcp_cli_test.dart` |
| C32, C36 | `make TYPE NAME --journal`, `transaction list`, `transaction inspect ID` | `test/create_journal_test.dart`, `test/journal_cli_test.dart` |
| C01, E03 | Terminal `init`, `init --non-interactive`, `doctor` infrastructure candidates | `test/project_discovery_test.dart`, `test/init_cli_test.dart` |
| C25, C36 | `transaction plan-recovery ID` | `test/create_journal_test.dart`, `test/journal_cli_test.dart` |
| C36.8 | `transaction recovery-report` | Read-only JSON export for incomplete creates with competing claims and protections. Exit 4 requires review. Limits are 1024 journals, 4096 planned paths, 1 Mi UTF-16 path units, 65536 claim references and 64 MiB of observed outputs. Oversized files remain unsafe. |
| C21 | `mock generate FILE [--seed N] [--scenario success\|empty]` | `test/mock_data_test.dart`, `test/mock_cli_test.dart` |
| C05 | `architecture discover` | `test/architecture_test.dart`, `test/cli_workflow_test.dart` |
| C17 | `core graph`, `graph --all`, `graph --cycles` | `test/dependency_graph_test.dart`, `test/cli_workflow_test.dart` |

Requested commands and flags absent from the current supported grammar remain tracked in the corresponding capability and specification.
- `make TYPE NAME` supports explicitly configured public core-role variables through `generator_role_bindings`. The command rejects ambiguous or unavailable public imports before creating files.
- `upgrade releases FILE --from VERSION --to VERSION [--arch ARCH] [--platform HOST]` reads an inclusive stable range from a local Flutter archive snapshot or cache. Linux is the default. Incomplete or conflicting architecture evidence returns exit 4. The release guidance field reports classified reviewed findings and exact known gaps separately from archive availability.
- `upgrade fetch-archive HOST OUTPUT [--dry-run]` explicitly captures the official host index in a create-only project-local JSON cache. Dry runs and offline mode skip requests. Offline acquisition returns exit 5.
- `upgrade fetch-dart-archive OUTPUT [--dry-run]` explicitly captures the independent stable Dart archive inventory. Use `--dart-archive FILE` with `upgrade releases` or with an upgrade plan that selects a Flutter archive. The report flags expected versions without reviewed guidance.
- `upgrade fetch-guidance SOURCE VERSION OUTPUT [--dry-run]` captures exact official release note sources. Repeated `--guidance FILE` flags attach local captures to an inspection or upgrade plan. It reports labeled publisher changes and missing review separately.
- `impact SYMBOL` finds reverse library importers for an exact name or qualified ID. Ambiguous or incompletely indexed evidence exits 4. A missing symbol in the index exits 5.
- `upgrade flutter --to VERSION --release-archive FILE [--from VERSION] [--arch ARCH]` attaches the local stable release range. The plan stays partial pending release guidance and compatibility verification.
- Archive-backed upgrade reports include dated series references, pinned patch changelogs and explicit reference gaps for other versions. Compatibility remains separate.
- `api model CONTRACT COMPONENT NAME` renders a root Dart model and any nested model types from stored OpenAPI 3.0/3.1 metadata. Reviewed document-local component references and arrays of supported values are accepted. Create-only, protected-path, and dry-run rules apply.
- Archive-backed `upgrade flutter` plans crossing 3.50 include a read-only Material/Cupertino import assessment when the indexed release range includes the 3.50.0 transition.
- `ai status` reports the versioned local adapter inventory and the no-AI and offline modes. The current inventory is empty.
- `upgrade flutter --to VERSION` checks declared Flutter and Dart ranges. The Dart result needs an exact compatible archive row or a matching SDK cache. The command does not run the dependency solver.
- `upgrade flutter --to 3.50.1` reports static Android Gradle wrapper and AGP findings when an Android target is present. Effective configuration and builds stay pending.
- `skill inspect NAME --resources` returns sorted skill-relative support paths and skipped counts. Partial inventory exits 4.
- `skill diff BEFORE AFTER` compares exact project-local skill directories or manifests. Incomplete evidence exits 4.
- `skill add SOURCE [--dry-run]` installs a local manifest and conventional support files. The report includes destination paths and whether configured skill discovery includes the installation.
- `skill add SOURCE --versioned` stores an exact managed version. `skill inspect NAME VERSION [--resources]` opens that record with identity validation.
- `skill list --versions` lists managed catalog records and explicit configuration selection. `skill validate NAME VERSION` validates one managed record.
- `skill sync SOURCE [--dry-run]` reconciles a managed version. Identical installed bytes return unchanged and version conflicts are rejected.
- `feature plan SCOPE NAME [--max-bytes N]` reports recorded requirements, effective linked decisions, pending steps and verification context.
- `impact --git-diff` reports local changed paths, changed declaring libraries, direct and indirect importers, and incomplete graph coverage. Verified by `test/dependency_git_impact_cli_test.dart`.
- `impact SYMBOL` and `impact --git-diff` include `test_evidence` for scoped indexed test candidates and state when no test index was available.
- `core graph`, `graph --all`, and `impact --git-diff` cover configured resolved Dart files without public declarations.
- `core graph` and `graph --all` report separate resolved export edges. Both impact modes traverse export and import dependencies.
- `graph --all` and both impact modes include resolved project-relative local import dependencies.
- `core graph` and `graph --all` include scoped conditional directive declarations separately from resolved edges.
- `impact --git-diff --base SHA` compares local committed paths and uses the current graph with explicit dirty-worktree evidence.
- `core index ID --include-graph` records resolved graph units. `core graph --snapshot ID` reads the stored graph, digest and captured conditional declarations when available. `core diff` accepts both contract snapshot versions.
- `core index ID --include-graph` records observed Git HEAD and scoped worktree state when available. `core graph --snapshot ID` displays captured provenance.

- `impact --git-diff --base SHA --base-snapshot ID` attaches historical evidence for removed and old rename paths using the selected clean exact-base graph. Historical and current statuses are independent. Missing or partial requested evidence preserves the current report and yields exit 4.

- `impact --git-diff --include-declarations` adds public declaration candidates on exact current changed paths. It reports indexed empty files, partial coverage, and unavailable Git evidence separately.

- `core graph --snapshot ID --check-current` compares captured clean Git provenance to the current scoped observation. The stored graph remains available for inspection when the Git comparison yields exit 4.

- `core diff OLD NEW --include-graph` attaches node, source membership, import and export deltas, plus conditional declaration shapes with independent evidence status. Scope differences, findings and missing graph snapshots produce exit 4 with the contract comparison intact.

- `index --changed-only` reports bounded SHA-256 for scoped Git-visible Dart files and removed paths. It has no write path. Partial or unavailable scope yields exit 4.

- `index --changed-only` also reports exact Git-visible project input changes independently of Dart fingerprints. Missing active configuration yields a partial source scope and retains input evidence.

- `index` enumerates and fingerprints configured Dart source paths outside Git, with separate scope findings and bounded traversal.

- `index --snapshot ID` saves immutable initial source fingerprints and scope coverage using the guarded create pipeline. `index inspect ID` validates and displays the saved baseline.

- `index diff ID` compares the exact baseline with current scoped source fingerprints and reports coverage separately from observed digest changes.

- `index diff ID --changed-only` compares only Git-visible scoped candidates to the selected baseline. It carries the Git change set and invalidation inputs.

- `index --snapshot ID --include-git` records observed scoped Git state. `index inspect ID` returns that evidence for version 2 source baselines.

- `index diff ID --committed` compares exact committed candidates from an observed clean source baseline. It labels provenance, current worktree observations and unavailable scope.

- `index refresh ID` previews a clean committed refresh with separate observed and carried hashes. Configuration invalidation, partial comparison and the file-count bound remain explicit.

- `index refresh BASE --snapshot ID` persists an eligible refresh outcome through guarded creation. `index inspect-refresh ID` validates and reports the immutable record.

- `inspect project` reports compact configured resolved scope, counts and grouped coverage findings.

- `inspect symbol NAME_OR_ID [--snapshot ID]` and `inspect class NAME_OR_ID [--snapshot ID]` report compact scoped matches and coverage. The optional exact record ID selects captured graph evidence and returns the snapshot digest.

- `inspect feature NAME_OR_SCOPE/NAME` queries exact recorded features and their compact scope and requirement metadata. It reports ambiguity and catalog coverage independently.

- `index --rebuild` resolves the configured project scope. `index --rebuild --snapshot ID` optionally saves the equivalent guarded core graph snapshot.

- `inspect file PROJECT_RELATIVE_PATH [--snapshot ID]` reports exact resolved unit membership, library identities and compact public declarations from configured roots or an explicit graph.

- `index plan-resolved-refresh REFRESH_ID GRAPH_ID` reports known affected libraries and import or export dependents from a persisted source refresh and compatible base graph. Partial or incompatible evidence produces exit 4.

- `index reanalyze REFRESH_ID GRAPH_ID [--preview-graph]` resolves selected affected Dart files from an eligible plan. The optional graph preview uses a bounded live inventory to check exact scoped membership and fingerprints, retains per-unit provenance and removes retired evidence. When the base graph has captured analyzer inputs, preview and save check those observations and carry them into the saved record.

- `index reanalyze REFRESH_ID GRAPH_ID --snapshot ID` saves an eligible preview through a guarded create and supports `--dry-run`. `index inspect-resolved-refresh ID` validates and reads the exact saved graph independently of active configuration.

- `index --rebuild --snapshot ID --source-baseline BASE` binds a graph capture to the exact complete source baseline after checking current Git, membership, scoped fingerprints and the five exact known root analyzer input paths and bounded local analysis options includes around resolution. `core graph --snapshot ID` reports the recorded binding and any captured `analyzer_inputs`.

- `core graph --snapshot ID --check-analyzer-inputs` and `index inspect-resolved-refresh ID --check-analyzer-inputs` compare captured root inputs and reachable local options includes with current files. They report name-only deltas and return exit 4 on drift or missing evidence. `core graph` supports combining input and Git checks.

- `index inspect-resolved-refresh ID --check-baseline BASE` verifies a candidate baseline against the saved graph and exact referenced source refresh. It reports availability, scope, revision and fingerprint differences.

- `index plan-resolved-refresh REFRESH_ID --resolved-base ID` selects an exact saved incremental graph and verifies baseline compatibility before mapping known affected libraries.

- `index reanalyze REFRESH_ID --resolved-base ID [--preview-graph | --snapshot OUTPUT]` runs or saves a subsequent refresh against a compatible saved graph. The record carries the immediate predecessor ID, digest and revision.

- A resolved refresh plan includes eligible new Dart source candidates from the recorded committed range. Reanalysis checks those paths with changed sources and known dependents.
| C02.12 | profile create ID VERSION OUTPUT [--dry-run] | profile creation and catalog round-trip in profiles_test.dart |
| C02.13 | profile export ID VERSION OUTPUT [--dry-run] | exact export and separate-project import in profiles_test.dart |
| C22.3–C22.5 | l10n missing, l10n duplicates | Configured Flutter ARB discovery and key checks in localization_test.dart |
| C22.34 | l10n validate | Report structural placeholder role changes as advisories when declared types remain compatible, while preserving hard type errors and stable warning evidence. |
| C22.35 | l10n audit --adapter easy-localization-json SOURCE TARGET [TARGET...] | Compare declared JSON string leaves using standard Easy Localization nested and exact dotted lookup. Reports bounded missing, blank, source-identical and extra-key evidence, with exact catalog digests and no writes. |
| C22.36 | l10n audit --adapter easy-localization-json --check-placeholders SOURCE TARGET [TARGET...] | Compare counts of {} and sets of simple {name} tokens in shared nonblank strings. Differences require review and leave coverage errors intact. |
| C22.37 | l10n duplicates --adapter easy-localization-json [--include-values] FILE [FILE...] | Locate repeated keys at zero-based UTF-16 offsets in decoded text. Report exact nonblank value groups by key only on request. Repeated keys invalidate value comparisons for that asset. |
| C22.9 | l10n duplicates --include-values | Bounded advisory key groups for exact decoded values in each catalog. See localization_test.dart. |
| C22.10 | l10n unused --path FILE [--path FILE ...] | Reports advisory unused candidates from matched generated accessors in explicit Dart files. Incomplete evidence returns exit 4. |
| C22.16, C22.30 | l10n extract KEY OUTPUT --path FILE --line N --column N --dry-run | Previews a local ARB addition draft from one exact resolved literal. Report coordinates, String placeholder names and approval digests. Configured use-escaping supports literal braces and apostrophes in representable strings. Use the reviewed `--expect-plan SHA` to create the JSON draft and its receipt. |
| C22.17 | l10n scaffold TARGET OUTPUT --dry-run | Preview a JSON draft for one exact configured target ARB. Repeat with `--expect-plan SHA` to create the draft and a receipt. Every entry is untranslated with a null value. No catalog is updated. |
| C22.25 | l10n review-translation TARGET KEY FILE [--expect-plan SHA] | Review exactly one supplied nonblank string in a project-local JSON object for the selected missing or blank target key. Bind exact configuration, source, target and candidate digests. Reports metadata and fingerprints, including the proposed ARB for missing or blank slots. Matching plan replay stays read-only. |
| C22.26–C22.27 | l10n apply-translation TARGET KEY FILE --expect-plan SHA | Insert one missing entry or replace exactly one blank string with exact approval and a private original. Refuse nonblank entries, plan drift and protected paths. `--dry-run` performs read-only review. |
| C22.18 | l10n generate --preview --from-transaction ID --flutter-sdk DIR | Compare an exact completed create receipt and unchanged local outputs with fresh isolated generation. Reports prior and candidate hashes and changed paths. Read-only. |
| C22.19 | l10n generate --expect-plan SHA --from-transaction ID --flutter-sdk DIR | Review the matching preview first. Applies exactly one changed generated locale, preserves its original and reports the successor transaction ID. An incomplete transaction requires manual inspection. |
| C22.32 | l10n generate --from-transaction ID and l10n inspect-refresh ID | A configured untranslated report participates in exact baseline and sibling evidence. Preview lists changed reports. Apply permits one changed locale while the recorded report remains byte-identical. |
| C22.38 | l10n generate --from-transaction ID --only-locale-file PATH --flutter-sdk DIR with --preview or --expect-plan SHA | Select one changed generated locale from an exact file set with stable entrypoint and report. Review generated_files, successor files and remaining_files. Compare again against each new transaction. |
| C22.20 | l10n inspect-refresh ID | Read the recorded manifest and compare configured files and the backup. Exit 4 indicates incomplete or mismatched evidence requiring manual review. No SDK invocation or changes. |
| C22.23 | l10n missing --include-inherited [--include-untranslated] | Trace keys absent from a regional or script catalog to the closest nonblank parent. A nearer blank override blocks a more distant parent. Raw missing counts and exit 3 remain. Ambiguous relationships stay partial. |
| C22.15 | l10n hardcoded --path FILE [--path FILE ...] | Reports redacted source locations for direct literals bound to selected resolved Flutter Text and TextSpan arguments and SDK or standalone Material Tooltip and InputDecoration arguments. Candidates and coverage gaps return exit 4. |
| C22.11 | l10n missing --include-untranslated | Reports blank and source-identical key candidates for review (exit 4). Absent keys and invalid catalogs retain exit 3. Includes per-target evidence bounds and coverage gaps. |
| C22.13 | l10n generate --preview --flutter-sdk DIR | Runs a prepared Flutter SDK on bounded copies of configured base-language, script and regional ARB files. Reports projected file names, input fingerprints and exact staged output digests. Supports a bounded ARB-relative header-file and reports only its path and digest. Production files remain intact. Incomplete catalogs return exit 4 and an unavailable SDK returns 5. |
| C22.31 | l10n generate --preview or --expect-plan SHA --flutter-sdk DIR | Include a configured project-relative untranslated-messages-file in staged output fingerprints and reviewed create-only publication. The original project stays untouched in preview. |
| C22.14 | l10n generate --expect-plan SHA --flutter-sdk DIR | Regenerates isolated output for the approved plan, rechecks inputs and protections, and publishes exact bytes to new files with a creation receipt. Existing files require a separate update workflow. |
| C22.12 | l10n add KEY FILE --dry-run | Reviews one message from a bounded project-local JSON object containing the selected string key and optional `@KEY` metadata. Reports exact configuration, source, draft and replacement digests. |
| C22.12 | l10n add KEY FILE --expect-configuration SHA --expect-baseline SHA --expect-candidate SHA | Applies an approved source-only addition and retains a private original. Missing approval returns exit 7. Stale or invalid inputs and protected destinations are refused. Generation and translation remain explicit separate operations. |

The guidance source selector also supports `flutter-breaking-index 2026-11-30` and `flutter-migration 3.50.0`. Attach the pinned captures to the same read-only range with `--guidance`.

Use `upgrade fetch-guidance flutter-guide:ID 3.50.0 OUTPUT` for one of the six indexed Flutter SDK guide bodies. Guide evidence attaches to the exact reviewed release only.

| Requirement | Command | Verification |
| --- | --- | --- |
| C22.6–C22.7 | `l10n validate` | Configured ARB grammar and placeholder checks in localization_test.dart |

Use `upgrade fetch-guidance flutter-supplement 3.47.8 OUTPUT` to capture supplemental exact hotfix notes. Select the original tag and supplemental files independently.

Use `upgrade fetch-guidance flutter-xcode VERSION OUTPUT` to capture reviewed Xcode thresholds. The archive must match the pinned framework revision before `--guidance` applies it to the reported range. Upgrade planning attaches the target policy to detected iOS and macOS targets.

Use `upgrade fetch-guidance flutter-cocoapods VERSION OUTPUT` to capture reviewed CocoaPods thresholds. The matching target plan shows the exact Podfile and Podfile.lock presence evidence. Effective dependency manager selection and installed tools stay pending.

Use `upgrade fetch-guidance flutter-visual-studio VERSION OUTPUT` to capture the pinned Flutter Visual Studio selection policy. A matching target plan reports this evidence for a detected Windows target with actual tool versions and native builds pending.

Use `upgrade fetch-guidance flutter-linux-desktop VERSION OUTPUT` to capture reviewed stock Linux application template requirements. A matching target plan reports scoped CMake file presence. Effective requirements and tools remain pending.

Use `upgrade fetch-guidance pub-package:NAME VERSION OUTPUT` to save bounded official pub.dev package listing bytes and select the exact version. Repeated `--guidance` inputs expose the exact metadata in offline release inspection and planning. Archive bytes and package compatibility stay pending.

Use `upgrade fetch-guidance pub-archive:NAME VERSION OUTPUT` to save the exact listing and original archive bytes. Both `upgrade releases` and `upgrade flutter` report archive integrity and root changelog evidence when the cache is supplied with `--guidance`. The published digest is required. Compatibility and project applicability require separate evidence.

With an archive capture, `upgrade flutter` reports the lockfile snapshot and per-package association status under `migration_assessments`. A pub.dev source, exact version and matching SHA-256 are required to associate the changelog with that recorded package. Target resolution remains pending.

Both release and plan output include `changelog.exact_section` for supported verified root changelogs. It reports exact section status, source line references for explicit categories and a count of unclassified lines. Existing archive captures replay the section evidence offline.

Use `upgrade package-releases FILE --from VERSION --to VERSION [--guidance FILE ...]` to inspect the inclusive observed version interval from a pub.dev listing capture. Select same-package archive captures to attach exact changelog evidence. The command reports retracted releases and missing or conflicting evidence per version and returns a partial result when guidance remains open.

Add `--package-listing FILE --package-from VERSION --package-to VERSION [--package-guidance FILE ...]` to `upgrade flutter --to VERSION` to attach a reviewed interval and compare its baseline with the observed lockfile. The assessment includes the matching scope and leaves target resolution pending. Add `--candidate-lockfile FILE` with the same interval to compare a project-relative lockfile with the target endpoint. The report identifies baseline and candidate matches and their file digests separately, and keeps target execution and runtime compatibility pending.

Use `upgrade package-locks FILE` to compare the current `pubspec.lock` with a project-relative candidate before selecting a package interval. The offline report covers up to 1,024 distinct package names and gives baseline and candidate file digests, recorded changes and remaining evidence gaps. Invalid entries and alternate sources stay explicit. The CLI returns exit 4 for incomplete comparison evidence. When `upgrade flutter` receives a candidate lockfile and one selected interval, its assessment includes the comparison. Only the public package change with matching observed endpoints gains selected interval evidence.

Use `upgrade flutter --to VERSION --package-intervals FILE [--candidate-lockfile FILE]` to review several intervals. The project-relative YAML manifest accepts `schema_version: 1` and an `intervals` list. Each entry requires `listing`, `from` and `to`, with an optional `guidance` list of archive captures. Paths are relative to the project root. The manifest accepts one row per public package, up to 16 intervals, 64 guidance files and 64 KiB. Choose either the manifest or the single-interval flags. The plan records the manifest digest, reports intervals in declaration order and associates each independently with the matching package row in the shared candidate comparison.

For a downgrade recorded in the candidate lockfile, provide the higher package version as `from` and the lower version as `to` in either Flutter plan selection. The report marks the direction and orders source evidence from the baseline through the target. Publisher findings describe the releases that originally introduced the changes. Upgrade resolution and runtime compatibility remain pending. Standalone `upgrade package-releases` continues to require a forward interval.

Reviewed `collection` 1.19.0–1.19.1, `http` 1.5.0–1.6.0, `flutter_svg` 2.2.3–2.2.4 and `meta` 1.17.0–1.18.0 archive sections include `reviewed_coverage` when the public package identity, version, archive digest, root changelog digest and exact source coordinates match. The scan still reports the lines the publisher did not explicitly classify. The separate coverage record gives the classified findings, structural lines and remaining unclassified count. It also preserves the coordinates and classification source of publisher-labeled changes.

Each selected Flutter plan interval reports the target package's declared Dart range and a `target_dart_constraint_check`. The check uses the exact bundled Dart version from the selected release archive row or a matching Flutter SDK cache. Missing, invalid, conflicting and unresolved evidence have distinct statuses. Resolver and runtime verification remain pending.

The same interval reports the target package's Flutter declaration and a `target_flutter_constraint_check`. For a dependency, the pinned Pub policy preserves a parsed range's lower bound and omits its upper bound. The report gives the effective constraint, explicit Flutter target and policy source. SDK availability, root rules and actual solver behavior require separate evidence.

Selected Flutter plan intervals also report `lockfile_sdk_constraints` once for the baseline and optional candidate lockfiles. The report compares the recorded Dart and Flutter bounds independently from each selected package's declaration. Each record carries its lockfile digest and identifies `sdks` or the historical Dart `sdk` field as the source. Missing or malformed declarations remain explicit. SDK-owned packages still require verified SDK origin.

Exact SDK source reviews in `upgrade releases` and `upgrade flutter` include the selected source URL, digest, version heading line and up to 32 contiguous ranges of unclassified material. An omitted-line count describes coordinates beyond the cap.

Add `--guidance-directory DIR` to either command with a local Flutter release archive. Populate the project-relative directory with `flutter-VERSION.json` and `dart-VERSION.json` files from `upgrade fetch-guidance`. Selection uses the exact Flutter archive range and bundled Dart versions. With `--dart-archive FILE`, it also selects inventory-only Dart versions between known endpoints. It selects applicable cataloged Flutter supplements, migration and index sources, guides and native policies. Use the expected filename from the report. Guide filenames replace the source kind's colon with a hyphen. Native policies require an unambiguous matching archive revision. Explicit `--guidance` files take precedence. Directory selection considers only expected paths and has a 64-source bound. The archive and publisher coverage statuses remain independent.

Use `upgrade fetch-guidance-range FILE --from VERSION --to VERSION --guidance-directory DIR` to acquire missing exact captures. It accepts the release inspection options and `--dry-run`. Preview reports eligible files without making requests or writes. An offline request with eligible missing captures returns exit 5. Existing files stay intact, including malformed and mismatched captures. Partial acquisition returns exit 4 with individual statuses and successfully created file digests. Retry fills eligible gaps while preserving completed captures. The same directory replays offline through `upgrade releases` and `upgrade flutter`.

With an exact captured Linux target policy, `upgrade flutter` reports `linux_desktop_toolchain.project_declarations` from a bounded `linux/CMakeLists.txt` snapshot. It compares literal CMake minimum, C++ standard and GTK module declarations with the reviewed stock requirements. The result includes SHA-256 and line coordinates. Dynamic, ambiguous and missing observations remain explicit, while effective configuration and installed tools stay pending.

Reviewed Flutter and Dart patch rows add `patch_line_review` with the source digest, matching finding IDs, categories, line references and remaining material. Publisher classifications and the original source status remain visible.

The Dart 3.14.0 and Flutter 3.50.0 rows include a `minor_line_review`. If a reviewed classification agrees with a publisher label, the report records that publisher line and leaves it outside the count of newly covered unclassified lines.

For matching pinned minor notes, the exact section also reports verified review coordinates omitted from the raw 32-range view. The raw omission count remains visible alongside the reviewed result.

An offline `upgrade flutter` plan crossing Flutter 3.50.0 can attach `flutter_3_50_0_web_safe_area` for a detected Web project. Pass the verified `flutter-guide:viewport-fit-cover-safe-area` capture with `--guidance`. The assessment fingerprints bounded static viewport evidence and requests review for an observed `viewport-fit=cover` declaration. Browser/layout verification remains pending.

The Android target assessment reports scoped Kotlin plugin and built-in Kotlin declarations under `kotlin_gradle_plugin`. The comparison uses the reviewed target checker. The `app_application` observation accepts literal `libs.plugins` aliases in the conventional `android/gradle/libs.versions.toml` and reports the app and catalog digests. Custom catalog scopes and dynamic declarations remain unresolved. `app_comparison` reports policy for the exact app catalog version separately from the settings comparison. Disabled application, built-in Kotlin and unknown applicability leave the app version comparison unresolved or inapplicable. Actual Gradle resolution and builds require separate evidence.

`android_application_plugin` reports the scoped app AGP alias and compares its declared version with the reviewed target policy. The settings AGP check remains available in `checks`. Effective AGP and Kotlin resolution remain open until actual Gradle verification.

An `upgrade flutter` plan crossing to the exact Flutter 3.50.2 archive revision can report `flutter_3_50_2_localization_delegates`. Supply the captured 3.50.2 patch notes. The plan matches direct standalone dependencies and `flutter.generate` and reports the expected generated import and delegate spread. A missing capture or mismatched archive revision leaves the prediction absent.

`upgrade flutter --to VERSION --candidate-lockfile FILE` can compare the two locks before selecting package intervals. It reports the bounded change and source inventory and recorded SDK constraints. Public version transitions retain their interval-review requirement until the appropriate source evidence is attached. Solver and runtime results remain pending.

Add `--package-guidance-directory DIR` with `--candidate-lockfile FILE` and an explicit `--to VERSION` to select existing package evidence. Store listings at `DIR/pub-package-NAME.json` and archives at `DIR/pub-archive-NAME-VERSION.json`. The plan selects up to 16 observed hosted transitions and tries up to 64 exact archive paths from their listings. Source or digest mismatches stay explicit, and automatic association requires matching published archive digests at both endpoints. Directory selection is an alternative to explicit package intervals.

Use `upgrade fetch-package-guidance-range FILE --package-guidance-directory DIR` with a project-local candidate lockfile to acquire missing package evidence. A preview lists missing listings and already known archive paths without requesting or writing files. A live run loads listings first to discover the remaining archive paths. Offline acquisition returns exit 5 for eligible missing captures. Protected paths, malformed existing captures and partial failures are reported per source. Retry preserves completed captures, and the same directory is available for offline Flutter planning.
