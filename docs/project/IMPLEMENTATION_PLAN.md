# Implementation plan

The maintained package is `packages/flutter_devkit`. The [registry](CAPABILITY_REGISTRY.yaml) contains per-capability dependencies. Use [next tasks](NEXT_TASKS.md) for the current executable order and split each subsequent unit against the actual source and baseline.

## Capability closure

Use the [closure audit](CAPABILITY_CLOSURE_AUDIT.md) to select a batch. Rank partial capabilities by remaining acceptance gaps, executable dependencies, and access to required verification. Scoped test counts and the number of verified slices are supporting evidence. Reconcile the audit against implementation, the registry and authoritative specifications after each batch before marking any capability verified.

For each batch, record stable task and requirement IDs, dependencies, outputs, acceptance tests, and the gate for fully verified status. Expand section-wide placeholders into independently traceable requirements as their acceptance becomes concrete. Retain canonical section links and record denominator changes with each checkpoint. Keep parent workstreams outside actionable task totals. When native, live, or approval evidence is unavailable, record the exact limitation and take a dependency-ready batch using the required evidence sources.

The first closure batch verified C06 after the catalog lookup, conflict handling, planning and cross-platform publication gates passed. T-002r completed independently during CI. The next ranked batch is C38, starting with T-009a. The Phase 3 §38 fixture scenarios passed the acceptance audit. C10 is the current Phase 2 implementation batch while C16, C21 and C38 retain open gates. The C10 closure gate still requires the remaining typed §23 content and end-to-end feature consumption after guarded edits and legacy migration were verified.

| ID | Scope and prerequisite | Deliverable and acceptance | Status |
| --- | --- | --- | --- |
| T-003aa | C06, T-003k | Resolve explicit logical generator template IDs and existing file links in the same effective catalog. Verify inline and file-backed definitions, compatible built-ins, missing definitions, unsafe paths, and inactive catalog behavior. | Local verified |
| T-003ab | C06, T-003g, T-003aa | Connect scoped catalog discrepancies and recorded rejected alternatives to pending review in normal feature planning. Test missing, unavailable, and resolved links and preserve portable export contracts. | Local verified |
| T-003ac | C06, T-003a, C01.13 | Serialize durable ADR publication and recheck the recorded supersession graph in the write boundary. Verify actual competing processes, protected paths and dry-run behavior on CI. | Native verified |
| T-003ad | C06, T-003aa–ac | Reconcile every applicable requirement in §§61 and 87, test end-to-end planning and provenance, and close C06 only when the complete acceptance gate passes. | Verified |

## Next actionable slices for parent workstreams

These tasks extend decomposition of the 11 parent workstreams. Readiness follows the listed prerequisites and the closure ranking. The parent workstreams still contain additional scope.

| ID | Parent and prerequisite | Deliverable and acceptance | Status |
| --- | --- | --- | --- |
| T-002s | T-002, C02, T-002r | Preview and export an exact local profile as an importable declarative manifest. Verify deterministic round-trip, protected destination refusal, and explicit selection. | Local verified |
| T-003ae | T-003, C10.8–.9, T-003r | Add typed feature navigation and permission requirements through validation, migration and plan evidence. Verify explicit unknowns and roundtrip. | Complete for schema v3 requirements and explicit create-only migration. |
| T-003af | T-003, C10.10, T-003ae | Preview a reviewed active feature edit from an exact scoped record and explicit local candidate. Bind both inputs, protect the active path, report metadata-only changes and verify read-only operation. | Complete for bounded read-only review and exact digests. |
| T-003ah | T-003, C10.1, C10.2, T-003ag | Record versioned stored API binding intent with explicit unknowns and carry it through feature validation, migration, planning and portable export. | Complete for recorded API intent and explicit v4 migration. |
| T-003ai | T-003, C10.1, T-003ah, C21.29 | Resolve an explicitly selected recorded API binding to a stored response fixture with exact active feature and contract evidence. | Complete for explicit recorded binding selection. |
| T-003aj | T-003, C10.1, T-003ai, C21.1 | Resolve an explicitly selected recorded API binding into isolated Flutter list and form previews with exact feature and schema evidence. | Complete for explicit recorded binding selection. |
| T-003ak | T-003, C10.1, T-003aj | Record typed feature business rules with explicit unknowns and retain them through guarded feature edits, planning and portable export. | Complete for typed rules, explicit v5 migration and Linux reviewed apply. |
| T-003al | T-003, C10.1, T-003ak | Expose exact active feature requirements and scoped decision evidence through a bounded feature context command. | Complete for exact bounded local feature evidence. |
| T-003am | T-003, C10.1, T-003al | Render a deterministic portable implementation prompt from exact scoped feature context with redaction, byte limits and no provider call. | Complete for exact bounded local feature evidence. |
| T-003an | T-003, C10.1, T-003am | Prepare a read-only feature resume report with exact current source evidence and recorded pending requirements. | Complete for exact bounded local feature evidence. |
| T-003ao | T-003, C10.1, T-003an | Generate a create-only feature scaffold from an explicit validated specification through the existing profile-aware generator. | Complete for exact bounded local feature evidence. |
| T-003ap | T-003, C10.1, T-003ao | Record typed related feature identities with explicit unknowns and preserve them through feature planning and context. | Complete for typed related features and explicit v6 migration. |
| T-003aq | T-003, C10.1, T-003ap | Record typed test requirements with explicit unknowns and preserve them through feature planning and context. | Complete for typed test intent and explicit v7 migration. |
| T-003ar | T-003, C10.1, T-003aq | Record exact skill and rule version intent with explicit unknowns and preserve it through feature planning and context. | Ready |
| T-003ag | T-003, C10.1, C10.2, T-003af, C01 reviewed native replacement | Apply an exact reviewed feature edit with stale-input rejection, effective protection, native atomic replacement and a recoverable original. Verify ordinary CLI and supported host behavior. | Native host matrix verified. |
| T-004f | T-004, C16.7, T-004e | Normalize an explicit Swagger 2 local contract into bounded operation inventory. Verify source provenance and unsupported or malformed constructs. | Complete for explicitly selected offline inspection. |
| T-004g | T-004, C16.1, T-004f | Import a selected Swagger 2 contract into the project catalog with exact source provenance and bounded offline inventory replay. Verify create-only and protected paths and preserve the existing OpenAPI workflow. | Complete for bounded local inventory import and replay. |
| T-004h | T-004, C16.1, T-004g | Resolve bounded Swagger 2 document-local response references during inspection and stored replay. Preserve external, cyclic and malformed reference evidence. | Complete for bounded response identity and offline replay. |
| T-004i | T-004, C16.1, T-004h | Compare two imported Swagger 2 operation inventories. Report observed route, parameter and status changes and preserve unresolved evidence and schema compatibility gaps. | Complete for read-only operation inventory comparison. |
| T-004j | T-004, C16.1, T-004i | Inspect explicit Postman v2.1 collection request declarations in a bounded local traversal. Verify folder scope, request identity, redacted URL metadata, no execution and partial declarations. | Complete for bounded local read-only request inspection. |
| T-004k | T-004, C16.1, T-004j | Import a Postman v2.1 collection as bounded request evidence with exact source provenance. Verify protected create-only publication and offline replay without the original collection. | Complete for bounded request evidence import and replay. |
| T-004l | T-004, C16.1, T-004k | Inspect explicitly selected local JSON examples with bounded structural evidence and exact provenance. Keep property presence, types and observed nulls separate from unverified API contract requirements. | Complete for scoped read-only example inspection. |
| T-004m | T-004, C16.1, T-004l | Import explicitly selected JSON example evidence without sample values. Verify bounded catalog replay and preserve its example authority and unverified schema. | Complete for protected example import and offline replay. |
| T-004n | T-004, C16.1, T-004m | Validate an explicit local OpenAPI 3 document before import with exact source provenance, operation and parameter evidence, and explicit schema coverage limits. | Complete for scoped local draft preflight. |
| T-004o | T-004, C16.1, T-004n | Inspect bounded reachable OpenAPI operation references in draft preflight. Verify local provenance, preserve unresolved external or dynamic references and keep schema validation pending. | Complete for bounded local reference evidence. |
| T-004p | T-004, C16.1, T-004o | Validate exact stored API catalog records through their supported read-only checks. Bind stored bytes, preserve recorded source provenance and exclude examples from authoritative contract validation. | Complete for scoped read-only catalog validation. |
| T-004q | T-004, C16.1, T-004p | Report bounded declared OpenAPI request and response media types during preflight. Verify local reusable declarations, multipart media and unavailable evidence without payload examples. | Complete for bounded declared media metadata. |
| T-004r | T-004, C16.1, T-004q | Capture effective Swagger 2 consumes and produces declarations, including operation overrides, explicit empty declarations, bounded replay and legacy record compatibility. | Complete for declared media inventory and legacy replay. |
| T-004s | T-004, C16.1, T-004r | Report bounded OpenAPI operation security requirements with inherited and explicit overrides. Verify local scheme metadata and unresolved declarations without emitting credentials or inferring enforcement. | Complete for scoped declarative security evidence. |
| T-004t | T-004, C16.1, T-004s | Capture effective Swagger 2 security requirements and replay bounded scheme evidence with preserved older records. Verify overrides and withheld authorization metadata. | Complete for bounded declarations and legacy replay. |
| T-004u | T-004, C16.1, T-004t | Compare two captured Postman request inventories by observed relative method and path. Report differences, ambiguous matches, partial requests and unverified API compatibility. | Complete for scoped observed request differences. |
| T-004v | T-004, C16.1, T-004u | Inspect explicit versioned manual API operation declarations. Verify stated method, path and response metadata, retained unknowns, bounded input and original provenance. | Complete for scoped read-only declaration inspection. |
| T-004w | T-004, C16.1, T-004v | Import versioned manual API declarations with exact provenance and guarded offline replay. Preserve explicit unknowns, media evidence and unverified schema status. | Complete for protected local import and offline replay. |
| T-004x | T-004, C16.1, T-004w | Compare two captured manual API declarations by explicit operation ID. Verify both source digests, changed routes and declared metadata, explicit unknown fields and scoped review findings. | Complete for scoped offline comparisons. |
| T-004y | T-004, C16.1, T-004o, T-004q, T-004x | Report bounded OpenAPI request and response payload schema declarations by media, including error responses and safely resolved local components. Verify declared root types and nullability evidence, missing schemas and unsupported shapes. | Complete for bounded root shape evidence and stored replay. |
| T-004z | T-004, C16.1, T-004y | Extend OpenAPI payload evidence with bounded immediate object properties, declared requiredness, array item types and enum counts. Verify safe property names, missing or unresolved declarations and withheld literal values. | Complete for bounded immediate declaration evidence. |
| T-004aa | T-004, C16.1, T-004z | Extend bounded OpenAPI payload evidence to nested objects and arrays. Verify nested local components, recursive and dynamic gaps, redacted literal values, depth limits and shared observation budgets. | Complete for bounded nested declaration evidence. |
| T-004ab | T-004, C16.1, T-004aa | Compare bounded OpenAPI request and response payload declarations by matched operation and media. Preserve structural change reporting, scope the declared type and nullability differences, and report partial or ambiguous evidence. | Complete for scoped offline payload comparisons. |
| T-004ac | T-004, C16.1, T-004p, T-004ab | Bind supported API catalog comparisons to exact stored record bytes on both sides. Verify fingerprints and selected record paths, preserve existing original source provenance and compare offline without writes. | Complete for all four supported comparison formats. |
| T-004ad | T-004, C16.1, T-004aa, T-004ac | Compare bounded OpenAPI payload property declarations on matched media. Verify declared requiredness changes, nested property coordinates, incomplete evidence and withheld literal values. | Complete for bounded offline property comparisons. |
| T-004ae | T-004, C16.1, T-004ab, T-004ad | Identify directional potential compatibility changes from known OpenAPI payload declarations. Verify request requiredness and response property guarantees, root type narrowing or broadening and explicit unknowns. | Complete for scoped directional review findings. |
| T-004af | T-004, C16.1, T-004s, T-004ac | Compare bounded effective OpenAPI security declarations on matching changed operations. Verify inherited and explicit anonymous alternatives, minimized scheme observations and retained enforcement and scope uncertainty. | Complete for scoped offline security declaration comparisons. |
| T-004ag | T-004, C16.1, T-004p, T-004ac, T-004af | Store exact original OpenAPI import provenance in a versioned record while preserving normalized document behavior, legacy catalog reads and create-only protections. Verify stored validation, comparison and model or Flutter generation entry points. | Complete for guarded versioned import and legacy replay. |
| T-004ah | T-004, C16.1, T-004ag | Report bounded author-declared OpenAPI API version evidence independently of the OpenAPI dialect and catalog record version. Verify exact labels, partial or absent declarations, and version changes in comparison. | Complete for bounded declared version evidence. |
| T-004ai | T-004, C16.1, T-004ag, T-004ah | Preserve and compare bounded author-declared Swagger 2 API versions with legacy catalog compatibility. | Complete for bounded labels and legacy replay. |
| T-004aj | T-004, C16.1, T-004q, T-004ae | Observe and compare declared OpenAPI request body requiredness, including local references, optional defaults and unresolved declarations. | Complete for bounded request body evidence and comparison. |
| T-004ak | T-004, C16.1, T-004a, T-004aj | Compare bounded effective OpenAPI parameter declarations on matching operations. Verify inheritance, requiredness changes and unresolved identities. | Complete for bounded effective declaration comparison. |
| T-004al | T-004, C16.1, T-004ae, T-004aj, T-004ak | Flag directional request body and effective parameter requirements that need compatibility review. Preserve unresolved evidence and distinguish declarations from runtime guarantees. | Complete for scoped directional input findings. |
| T-004am | T-004, C16.1, T-004o, T-004aa, T-004ak | Report bounded schema declarations for effective OpenAPI parameters with local references, type and nullability evidence and explicit uncertainty. | Complete for scoped effective parameter schemas. |
| T-004an | T-004, C16.1, T-004am | Report schemas and normalized media for effective OpenAPI parameters that use a single content declaration. Verify malformed content and withheld values. | Complete for bounded single-content parameter schemas. |
| T-004ao | T-004, C16.1, T-004ak, T-004am, T-004an | Compare known effective OpenAPI parameter root types, nullability and declared content media. Preserve incomplete schema evidence and structural compatibility findings. | Complete for bounded parameter schema comparison. |
| T-004ap | T-004, C16.1, T-004ae, T-004ao | Flag known OpenAPI parameter type narrowing and changes to declared content media for review. Preserve unresolved schema evidence and unverified compatibility. | Complete for scoped type and media review findings. |
| T-004aq | T-004, C16.1, T-004am, T-004ap | Observe explicit OpenAPI pagination declarations. Verify declared modes and effective query parameter identities with bounded diagnostics and unverified runtime behavior. | Complete for explicit bounded pagination evidence. |
| T-004ar | T-004, C16.1, T-004aq | Compare declared OpenAPI pagination modes and effective query bindings. Verify additions, removals and bounded incomplete evidence. | Complete for scoped offline pagination comparison. |
| T-004as | T-004, C16.1, T-004aa, T-004aq, T-004ar | Observe explicit OpenAPI cursor continuation response bindings on selected status and media. Verify declared fields and retain missing or unresolved schema evidence. | Complete for bounded cursor response evidence. |
| T-004at | T-004, C16.1, T-004ar, T-004as | Compare explicitly selected OpenAPI cursor continuation response properties, including changed known types, nullability and unresolved bindings. | Complete for scoped cursor continuation comparison. |
| T-004au | T-004, C21.2, T-004c, T-004at | Generate deterministic synthetic required nested objects and arrays from supported standalone schemas. Verify bounded assembly, safe refusals and existing flat fixture behavior. | Complete for bounded nested required fixtures. |
| T-004av | T-004, C21.2, T-004au | Generate an explicit nullables scenario for supported required nested fields with known nullable annotations. Verify supported constraints and stable legacy outputs. | Complete for explicit nullable fixture values. |
| T-004aw | T-004, C21.2, T-004au, T-004av | Generate error fixtures from a caller-selected standalone error object schema and capture exact schema provenance. Verify bounded valid output and unchanged legacy scenarios. | Complete for standalone error fixtures and exact provenance. |
| T-004ax | T-004, C21.2, T-004ag, T-004aw | Generate synthetic fixtures from an explicitly selected stored OpenAPI error status and media. Verify scoped schema resolution, exact record provenance and safe unsupported-schema refusal. | Complete for explicitly selected error fixtures and exact provenance. |
| T-004ay | T-004, C21.2, T-004ax | Resolve bounded nested local schema references in stored OpenAPI error fixtures. Verify recursive and unavailable references are refused. | Complete for required nested properties and array items. |
| T-004az | T-004, C21.2, T-004ay | Generate deterministic success fixtures for explicitly selected stored OpenAPI success responses, including bounded list roots. Verify exact capture provenance and status selection. | Complete for object and bounded object-list success responses. |
| T-004ba | T-004, C21.2, T-004aq, T-004az | Generate a caller-sized synthetic response for an explicitly declared stored OpenAPI page or offset operation. Verify row constraints, observed query bindings and unverified runtime. | Complete for caller-sized object-list payloads. |
| T-004bb | T-004, C21.2, T-004au | Generate explicit minimum and maximum boundary fixtures for supported standalone schemas. Verify declared constraints and refuse unavailable requested limits. | Complete for root object-list counts and required top-level numeric properties. |
| T-004bc | T-004, C21.2, T-004bb | Generate explicit declared length boundaries for selected required string properties in standalone fixture schemas. Verify the generation cap and untouched sibling values. | Complete for required top-level strings. |
| T-004bd | T-004, C21.1, C21.3, T-004az | Generate a development-only Flutter list preview from an active feature and caller-selected stored OpenAPI success response. Verify synthetic interaction on real Flutter, guarded publication and unchanged production sources. | Complete for the standalone OpenAPI list preview. |
| T-004be | T-004, C21.1, T-004bd | Add independently selectable light and dark appearance and LTR and RTL direction to the development-only Flutter list preview. Verify the combinations at desktop and narrow viewports. | Complete for independent appearance and direction controls. |
| T-004bf | T-004, C21.1, C21.2, T-004bd | Generate an isolated form preview for an active feature and explicitly selected stored OpenAPI write request. Verify generated form validation and simulated submission without transport. | Complete for supported primitive request properties and local retry. |
| T-004bg | T-004, C21.2, T-004as, T-004ba | Generate a caller-sized cursor pagination fixture for a selected stored success response with an explicitly bound continuation and item array. Verify exact evidence, constraints and unverified runtime. | Complete for required object lists and string continuations. |
| T-004bh | T-004, C21.2, T-004bg | Generate explicit null cursor continuation when the selected response schema declares it nullable. Verify exact binding, stable seeded rows and unverified runtime. | Complete for explicit null on a required nullable string continuation. |
| T-004bi | T-004, C21.1, C21.2, T-004be | Exercise synthetic refresh failure and retry in the isolated Flutter list preview. Verify the pending and failed refresh retain previously visible seeded rows. | Complete for the isolated list preview. |
| T-004bj | T-004, C21.2, T-004c | Generate a standalone missing-optional fixture with an explicitly selected declared optional property. Verify its omission, deterministic required fields and exact source bytes. | Complete for explicitly selected optional properties of standalone object schemas. |
| T-004bk | T-004, C21.2, T-004bb | Generate seeded numeric and boolean fixture values from bounded schema enums. Verify effective constraints and preserve prior non-enum fixture behavior. | Complete for supported fixture values. |
| T-004bl | T-004, C21.2, T-004bk | Generate bounded string enum fixtures with declared length constraints and credential filtering. | Complete for supported fixture values. |
| T-004bm | T-004, C21.2, T-004bl | Generate stored OpenAPI 3.1 scalar fixtures with explicit nullable type unions. Verify enum intersections and exact capture provenance. | Complete for supported fixture values. |
| T-004bn | T-004, C21.2, T-004bm | Generate a declared null-only fixture when schema constraints admit no nonnull witness. | Complete for supported fixture values. |
| T-004bo | T-004, C21.2, T-004bn | Generate explicit null-only stored cursor continuations while preserving row constraints and exact capture provenance. | Complete for supported fixture values. |
| T-004bp | T-004, C21.1, T-004bo | Verify independent light and dark appearance and LTR and RTL direction in the isolated Flutter form preview. | Complete for supported fixture values. |
| T-004bq | T-004, C21.2, T-004bp | Preview bounded schema-declared string choices with input validation and simulated submission. | Complete for supported fixture values. |
| T-004br | T-004, C21.1, T-004bq | Verify keyboard traversal and activation in the isolated Flutter previews. | Complete for supported fixture values. |
| T-004bs | T-004, C21.2, T-004br | Associate a stored fixture report with an explicitly selected active feature and exact OpenAPI response evidence. | Complete for supported fixture values. |
| T-004bt | T-004, C21.2, T-004bs | Generate an explicitly selected stored empty response fixture when its schema permits empty output. | Complete for supported fixture values. |
| T-004bu | T-004, C21.2, T-004bt | Generate stored nullable response fixtures respecting dialect-specific nullability and reusable schema declarations. | Complete for supported fixture values. |
| T-004bv | T-004, C21.2, T-004bu | Generate declared boundary fixtures for explicitly selected stored OpenAPI success responses. | Complete for supported fixture values. |
| T-004bw | T-004, C21.2, T-004bv | Generate a selected stored fixture with an explicitly named optional property omitted. | Complete for supported fixture values. |
| T-004bx | T-004, C21.2, T-004bw | Report unknown fixture assumptions and audit deterministic scenarios and exact source evidence against the canonical fixture acceptance gate. | Verified for §38. |
| T-005av | T-005, C13, T-005au | Capture bounded in-project analyzer options includes in graph evidence. Verify indirect drift, unsafe links and absent or cyclic includes. | Queued |
| T-006e | T-006, C22, T-001 | Detect existing ARB localization configuration and report missing and duplicate keys. Verify scoped catalogs and preserved translations. | Local verified |
| T-006f | C22.1, C22.3–.4, T-006e | Validate configured Flutter ARB message syntax and placeholder compatibility via the local adapter. Verify ICU plural/select shapes, malformed inputs and intact translations. | Local verified |
| T-006g | §§39, 49, C22.8, T-006f | Run the configured l10n CLI against a public synthetic Flutter fixture and verify actual localization generation, locale formatting, placeholders and LTR/RTL widget behavior with unchanged ARB files. | Local and GitHub Flutter runtime verified |
| T-006h | §39, C22.9, T-006e | Identify exact decoded duplicate values within each configured Flutter ARB catalog. Report advisory groups of message keys without values, exclude metadata and blank placeholders, retain existing duplicate key findings and verify byte preservation and incomplete inventory evidence. | Scoped Linux CLI gate verified |
| T-006i | §39, C22.1, T-006g, C13 resolved analyzer evidence | Report unused message candidates based on explicitly selected Dart scope and verified generated localization accessor references. Verify out-of-scope and dynamic-use caveats, stable evidence and unchanged files. | Complete for explicitly selected files and configured Flutter accessors. |
| T-007c | T-007, C23, T-007b | Validate selected provider configuration against a scoped adapter contract. Verify unavailable behavior and controlled authentication fixtures. | Queued |
| T-008g | T-008, C18, C10 | Inspect an explicit local design fixture and its node identities. Verify bounded input and unavailable live evidence. | Queued |
| T-009a | T-009, C38, T-008d | Compare reviewed official Flutter archive metadata across host snapshots. Verify source fingerprint, exact range and unavailable architecture distinctions. | Local verified |
| T-009b | C38.3, T-009a | Explicitly retrieve a bounded official host archive and store replayable local evidence with source, retrieval time and verified digest. Exercise offline refusal, malformed content, bounded failure and create-only scope. | Local verified |
| T-009c1 | C38.4, T-009b | Match reviewed official Flutter and Dart guidance over the exact Flutter 3.47.7–3.50.1 window using dated, fingerprinted sources and classification. Verify bundled and independent Dart entries and exact gaps. | Local verified |
| T-009c2a | C38.6, T-009c1 | Acquire and replay the independent stable Dart archive inventory and distinguish exact range gaps and unreviewed releases. Verify official pagination, safe cache writes and CLI replay. | Local verified |
| T-009c2b | C38.7, T-009c2a | Acquire exact official Flutter and Dart change sources for an explicit version and attach reviewable findings with provenance and coverage checks. Verify out-of-corpus source handling, missing sources and offline replay. | Local verified |
| T-009d1 | C38.5, C38.8, T-009c2b | Capture exact Android Gradle and AGP rules with a verified digest and offline replay. Verify all five reviewed Flutter versions, exact revision association, gaps and read-only target checks. | Live source and local verified |
| T-009d2 | C38.5, C38.9, T-009d1 | Attach reviewed exact standalone design package changelogs. Verify capture, offline replay, missing captures, and declared dependency constraint evidence around the Flutter 3.50 transition. | Live source and local verified |
| T-009e1 | C38.4, T-009d1–d2 | Reconcile each observed Flutter and Dart release with exact captures and reviewed findings. Show absent sources, sections, classified findings and unclassified notes independently; include Dart inventory-only versions. Verify complete and incomplete evidence paths without changing archive availability semantics. | Live source and local verified |
| T-009e2 | C38.4, C38.11, T-009e1 | Capture and replay the official Flutter breaking-change index and exact 3.50.0 announcement. Verify series index coverage, independent package context, source classifications and unknown patch coverage. | Live source and local verified |
| T-009e3 | C38.4, T-009e2 | Capture and replay the individual reviewed Flutter 3.50 indexed migration guides. Verify exact source pins, release and platform scope and missing linked guide evidence. | Live source and local verified |
| T-009e4 | C38.4, T-009e1 | Attach a revision-pinned supplemental Flutter 3.47.8 note from the later official 3.47.9 changelog. Preserve the original tag section gap, distinguish supplemental provenance and reject other-version replay. | Live source and local verified |
| T-009e5 | C38.5, T-009d1, T-009e4 | Capture and replay exact Xcode requirements for iOS and macOS across the reviewed Flutter versions. Verify revision checks, planned platform applicability and runtime evidence remaining pending. | Live source and local verified |
| T-009e6 | C38.5, T-009e5 | Capture exact reviewed CocoaPods requirements and recommendations with revision matching and scoped Apple plan attachment. Preserve explicit gaps for activation, installed CocoaPods and native builds. | Live source and local verified |
| T-009e7 | C38.16, T-009e6 | Capture the exact Flutter Windows Visual Studio selection policy and replay matching archive revisions. Attach the target source only to a detected Windows project. Verify declared compiler and CMake requirements, missing or mismatched evidence and pending actual Windows build verification. | Live source and local verified |
| T-009e8 | C38.17, T-009e7 | Verify exact stock Flutter Linux app template CMake, C++ and GTK declarations for the reviewed releases. Capture and replay matching archive revisions and attach the source to detected Linux project targets. Verify missing or mismatched evidence and preserve project customization and installed tool checks as pending. | Live source and local verified |
| T-009e9 | C38.18, T-009d1, T-009e8 | Extract reviewed Java and external Kotlin Gradle Plugin thresholds and exact applicability from the five already pinned Flutter Android checker sources. Attach plan evidence with actual Gradle JVM, KGP and built-in Kotlin applicability pending. Verify legacy cache replay and unchanged project files. | Live source and local verified |
| T-009e10 | C38.19, T-009d2, T-009e9 | Distinguish observed exact `pubspec.lock` package entries, source type and known reviewed changelog coverage from direct declarations and future target resolution. Verify matching, unsupported, missing, linked, malformed and unchanged lockfiles. | Actual Flutter Pub and local CLI verified |
| T-009e11 | C38.20, T-009e10 | Acquire bounded official pub.dev metadata for an explicitly selected package and exact version beyond the curated design catalog. Verify exact registry identity, official artifact URL, published archive digest, omitted or invalid metadata and offline cache replay with no package code execution. Keep changelog and compatibility evidence explicitly pending until acquisition. | Live public sources and offline replay verified |
| T-009e12 | C38.21, T-009e11 | Capture an explicitly selected public package archive with the published compressed-byte digest, then read the bounded regular root changelog without extracting package files or running package code. Verify original-byte replay, digest drift, archive and parser bounds and missing changelog evidence. | Live public sources and offline replay verified |
| T-009e13 | C38.22, T-009e10, T-009e12 | Associate verified public package archives and changelog availability with exact observed `pubspec.lock` entries in the offline upgrade plan. Verify package identity, source, version and recorded artifact digest, reporting missing or conflicting evidence and pending target resolution. | Actual Dart Pub and offline CLI verified |
| T-009e14 | C38.23, T-009e12–e13 | Locate an unambiguous exact publisher version heading in a verified package changelog. Report explicitly labeled changes and separate unsupported or unclassified material without assigning project applicability or selecting nearby versions. Verify recent and build-suffixed public versions, misleading headings and offline replay. | Live source and offline replay verified |
| T-009e15 | C38.24, T-009e11, T-009e14 | Inspect one explicitly selected public package interval from captured registry listing bytes. Include all observed intervening exact releases, preserve build suffixes and retraction, and distinguish missing metadata and unavailable exact archive guidance per version. Verify required endpoints and offline no-write replay. | Live public sources and offline replay verified |
| T-009e16 | C38.25, T-009e13–e15 | Attach an explicitly reviewed package interval to offline Flutter upgrade planning. Verify baseline compatibility with observed lockfile version and source, exact per-version evidence and pending target resolution. Preserve both scoped plans and file bytes. | Actual Dart Pub and offline CLI verified |
| T-009e17 | C38.26, T-009e1, T-009e4 | Expose source-line ranges for remaining unclassified material in exact official Flutter and Dart sections to support review. Bind ranges to the selected source and SHA-256, enforce bounded evidence and report omitted coordinates explicitly. Verify representative exact sections in acquisition, release inspection and planning while retaining unresolved source and coverage gaps. | Live sources and offline replay verified |
| T-009e18 | C38.27, T-009e17 | Review the exact Flutter 3.47.8 supplemental and 3.50.1 tagged patch notes. Bind reviewed classifications to original source lines and immutable digest or revision evidence. Verify applied classifications, mismatched bytes, remaining unclassified notes and preserved primary source gaps. | Live sources and offline replay verified |
| T-009e19 | C38.4, C38.27, T-009e18 | Review exact tagged Flutter 3.47.7 and 3.47.9 patch sections, reconcile existing categories against original source lines and extend bounded patch coverage for both releases with the same integrity and replay gate. | Live sources and offline replay verified |
| T-009e20 | C38.28, T-009e17–e19 | Review revision-pinned exact Dart 3.13.5–3.13.7 patch sections. Bind observed source lines to reviewed findings or verified structural lines and verify missing, mismatched and complete line evidence. | Live sources and offline replay verified |
| T-009e21 | C38.29, T-009e20 | Reconcile the currently reviewed Dart 3.14.0 minor-release findings with exact pinned section lines. Distinguish publisher-classified material, verified reviewed coordinates, structural material and unresolved content. Verify capped evidence and offline parity before expanding classification. | Live sources and offline replay verified |
| T-009e22 | C38.29, T-009e21 | Review the remaining Dart 3.14.0 library notes from the same exact source. Classify each supported change from the publisher's wording, identify structural material separately, and verify exact lines and remaining non-library or unresolved evidence. | Live source and offline replay verified |
| T-009e23 | C38.29, T-009e22 | Reconcile the exact Dart 3.14.0 tools and compiler notes, including reviewed coordinates beyond the public range cap. Verify source-bound coverage and keep raw truncation and unresolved project applicability explicit. | Live source and offline replay verified |
| T-009e24 | C38.30, T-009e2–e3, T-009e23 | Reconcile the exact Flutter 3.50.0 minor release-note source and reviewed migration guide evidence. Verify the source identity, headings, reviewed change coordinates and explicit remaining gaps in inspection and planning. | Live sources and offline replay verified |
| T-009e25 | C38.30, T-009e24 | Review the remaining exact Flutter 3.50.0 Android release-note lines. Classify applicable build, compatibility, native configuration and toolchain changes from authoritative notes and linked evidence, keeping internal or uncertain material explicit. | Live sources and offline replay verified |
| T-009e26 | C38.30, T-009e25 | Review exact Flutter 3.50.0 Windows and Linux minor release-note sections. Verify source-grounded compatibility, toolchain and configuration findings, scope internal work explicitly and preserve unresolved native build evidence. | Live sources and offline replay verified |
| T-009e27 | C38.30, T-009e26 | Reconcile the exact Flutter 3.50.0 Web release-note section. Verify source-grounded browser, rendering, interop and build changes and identify internal or applicability gaps separately. | Live sources and offline replay verified |
| T-009e28 | C38.31, T-009e3, T-009e27 | Attach the verified Web safe-area migration guide to an upgrade crossing Flutter 3.50.0 and assess bounded static viewport declarations in a detected project. Verify explicit cover, ordinary viewport, ambiguous and unavailable inputs while leaving browser and layout behavior open. | Live source and offline CLI verified |
| T-009e29 | C38.30, T-009e24–e28 | Reconcile the exact Flutter 3.50.0 iOS release-note section and distinguish app, engine, toolchain and internal scopes. Verify cross-checks with pinned Xcode and dependency-manager policy while preserving pending native checks. | Live sources and offline replay verified |
| T-009e30 | C38.4, C38.30, T-009e24–e29 | Reconcile the Flutter 3.50.0 Material release-note section with exact source coordinates. Preserve the existing standalone design-package migration evidence and distinguish UI behavior changes, deprecations and internal work. | Live sources and offline replay verified |
| T-009e31 | C38.4, C38.30, T-009e24–e30 | Reconcile exact Flutter 3.50.0 documentation changes and publisher contributor credits. Verify digest-bound raw coordinates, distinguish documentation from runtime requirements and preserve the wider classification gap. | Live source and offline replay verified |
| T-009e32 | C38.4, C38.30, T-009e24–e31 | Review the first Flutter 3.50.0 Tooling range, lines 574–616. Distinguish shipped CLI behavior and host checks from repository maintenance, reversions and applicability that remains unverified. Verify exact source binding and matching offline release and plan output. | Official source and offline replay verified |
| T-009e33 | C38.4, C38.30, T-009e24–e32 | Review Flutter 3.50.0 Tooling lines 617–655. Distinguish user-facing switches and workspace behavior from native tool requirements and repository-only changes. Verify exact coordinates and unchanged inputs in offline release inspection and planning. | Official source and offline replay verified |
| T-009e34 | C38.4, C38.30, T-009e24–e33 | Review Flutter 3.50.0 Tooling lines 656–695. Cross-check analyzer option migration, locale inheritance, Flutter run flag deprecation and changes to source resolution, assets and workspace reuse. Verify exact coordinates and identical offline inspection and plan reports. | Official source and offline replay verified |
| T-009e35 | C38.4, C38.30, T-009e24–e34 | Review Flutter 3.50.0 Tooling lines 696–735. Cross-check shipped ADB logging flags, build output directory, Android license detection, plugin selection and the Windows test revert and reland. Verify exact coordinates and identical offline inspection and plan reports. | Official source and offline replay verified |
| T-009e36 | C38.4, C38.30, T-009e24–e35 | Review Flutter 3.50.0 Tooling lines 736–775. Corroborate shipped Web bootstrap and content-hash behavior, native asset deployment scope, create platform declarations and localization placeholder validation. Verify exact coordinates and identical offline inspection and plan reports. | Official source and offline replay verified |
| T-009e37 | C38.4, C38.30, T-009e24–e36 | Finish Flutter 3.50.0 Tooling lines 776–851. Reuse prior coverage of line 800, verify final reversions and platform behavior against pinned sources, and confirm all 278 Tooling lines are covered in offline release inspection and planning. | Official source and offline replay verified |
| T-009e38 | C38.4, C38.30, T-009e24–e37 | Review Flutter 3.50.0 Framework lines 13–62. Verify API additions, desktop windowing scope and gesture/scrolling behavior and record repository-only changes separately. Check exact offline release and plan coverage. | Official source and offline replay verified |
| T-009e39 | C38.4, C38.30, T-009e24–e38 | Review Flutter 3.50.0 Framework lines 63–112. Verify scope for rendering, accessibility, keyboard and input behavior against tagged code and compare offline release inspection and planning. | Official source and offline replay verified |
| T-009e40 | C38.4, C38.30, T-009e24–e39 | Review Flutter 3.50.0 Framework lines 113–162. Verify scoped rendering and windowing reversions, route type checks and retired semantics parameters. Check exact coordinates and offline release and plan parity. | Official source and offline replay verified |
| T-009e41 | C38.4, C38.30, T-009e24–e40 | Review Flutter 3.50.0 Framework lines 163–212. Corroborate accessibility, keyboard and tooltip relands and Web hashing. Reuse exact safe-area line 209 and verify matching offline release and plan output. | Official source and offline replay verified |
| T-009e42 | C38.4, C38.30, T-009e24–e41 | Review Flutter 3.50.0 Framework lines 213–262. Verify renderer and semantics reversions, Android input and framework layout effects against the shipped revision. Check exact coordinates and offline release and plan parity. | Official source and offline replay verified |
| T-009e43 | C38.4, C38.30, T-009e24–e42 | Finish Framework lines 263–285 and verify all 273 source lines across both offline entry points. Corroborate the test invariant reland, focus and autofill, semantics geometry and experimental satellite windows. Run the combined Flutter, Dart, package and native-policy replay. | Official source and combined offline replay verified |
| T-009e44 | C38.4, C38.30, T-009e24–e43 | Review Flutter 3.50.0 Other changes lines 869–918. Corroborate shipped engine and rendering behavior and distinguish internal CI and dependency rolls. Verify exact coordinates and offline release and plan parity. | Official source and offline replay verified |
| T-009e45 | C38.4, C38.30, T-009e24–e44 | Review Flutter 3.50.0 Other changes lines 919–968. Verify shipped renderer and native changes, scope CI worker/test history, and check exact offline release and plan coverage. | Official source and offline replay verified |
| T-009e46 | C38.4, C38.30, T-009e24–e45 | Review Flutter 3.50.0 Other changes lines 969–1018. Cross-check shipped engine changes, the Gradle CI cache revert and reland, and dependency and test scope. Verify exact offline release and plan parity. | Official source and offline replay verified |
| T-009e47 | C38.4, C38.30, T-009e24–e46 | Review Flutter 3.50.0 Other changes lines 1019–1068. Preserve the publisher deprecation at line 1060 and corroborate renderer revisions and released native and repository scope. Verify exact offline release and plan parity. | Official source and offline replay verified |
| T-009e48 | C38.4, C38.30, T-009e24–e47 | Review Flutter 3.50.0 Other changes lines 1069–1118. Check shipped renderer and embedder changes, the gradient reland and benchmark cleanup history. Verify exact offline release and plan parity. | Official source and offline replay verified |
| T-009e49 | C38.4, C38.30, T-009e24–e48 | Review Flutter 3.50.0 Other changes lines 1119–1168. Corroborate the renderer and native embedder changes, square-corner revert and tool and test dependencies. Verify exact offline release and plan parity. | Official source and offline replay verified |
| T-009e50 | C38.4, C38.30, T-009e24–e49 | Finish Other changes lines 1169–1222, corroborate tagged engine and bundled Dart revisions, and verify complete Flutter 3.50.0 source coverage with the combined offline release-range gate. Record applicability, source and capability gaps still open. | Official sources and combined offline replay verified |
| T-009e51 | C38.32, C38.5, C38.25, T-009e16 | Allow a scoped, explicitly selected candidate lockfile to corroborate the target version of a reviewed public package interval. Verify independent baseline and candidate source, version, digest and file provenance, unsafe or missing inputs, default compatibility and zero writes. Keep actual target resolution and runtime compatibility pending. | Real Dart Pub locks and offline CLI verified |
| T-009e52 | C38.33, C38.5, C38.32, T-009e51 | Compare bounded observed baseline and candidate package inventories. Report relevant recorded version and source changes and identify intervals that require evidence. Verify deterministic order and read-only behavior, invalid entries, alternate source redaction and output bounds. | Real Dart Pub locks and offline CLI verified |
| T-009e53 | C38.34, C38.5, C38.32–.33, T-009e51–e52 | Attach bounded observed lockfile changes to an opt-in Flutter upgrade plan. Associate the selected verified public package interval with matching source, version and digest at both endpoints. Keep unrelated package source gaps and actual migration compatibility explicit. Verify default plans, read-only behavior and scoped evidence. | Real Dart Pub locks and offline CLI verified |
| T-009e54 | C38.35, C38.5, C38.32–.34, T-009e53 | Allow an explicitly selected bounded set of reviewed package intervals in Flutter planning. Verify independent endpoint matches and incompatible or duplicate selections, preserve single-interval behavior and keep unmatched evidence separate. | Complete for the explicit manifest. Tested with real Pub lockfiles, live archive acquisition and offline replay. |
| T-009e55 | C38.36, C38.5, C38.32–.35, T-009e54 | Attach reviewed evidence for a descending package transition observed in a Flutter plan. Preserve baseline and candidate roles, review every intervening version and preserve the standalone forward range contract. | Complete for explicit plans. Actual Pub locks verified mixed changes and the focused fixture verified intervening evidence. |
| T-009e56 | C38.37, C38.5, C38.36, T-009e54–e55 | Classify the exact collection 1.19.0 and 1.19.1 publisher changelog sections using the existing verified archives. Bind review findings to source coordinates and digests, retain incomplete evidence for other sources and verify offline in both observed directions. | Complete for these archives. Standalone and both Flutter plan directions passed against the official archives and observed Pub locks. |
| T-009e57 | C38.38, C38.5, C38.37, T-009e51, T-009e56 | Reconcile each published version in the exact http 1.5.0–1.6.0 package interval. Review released changelog and source evidence, preserve unsupported lines explicitly and verify the resulting combined interval against the actual Flutter plan locks. | Complete for these archives. Both selected public intervals have complete evidence in real Pub lockfile replay. |
| T-009e58 | C38.39, C38.5, C38.38, C37.3, T-009e57 | Read the selected public package target Dart constraint from verified package-version metadata and compare it with the exact Dart version bundled in the selected Flutter target. Distinguish supporting, excluding, absent, conflicting and unresolved evidence. Keep solver results and runtime compatibility pending. | Complete for selected public package targets. Both actual package ranges were checked against allowing, excluding and unresolved bundled Dart versions. |
| T-009e59 | C38.40, C38.5, C38.39, T-009e58 | Compare selected public package Flutter environment declarations with exact Flutter target evidence. Verify the applicable SDK constraint behavior from official Pub and Flutter sources and replay an actual public Flutter package capture against representative targets. | Complete for selected public dependencies. Official flutter_svg archives and target release rows replayed offline. |
| T-009e60 | C38.41, C38.5, C38.38, C38.40, T-009e59 | Reconcile exact flutter_svg 2.2.3 and 2.2.4 changelog sections and verify their combined package and SDK evidence offline. Reuse official archive captures and preserve the status of actual dependency resolution. | Complete for both official archives and three exact Flutter target cases. |
| T-009e61 | C38.5, C38.41, C37.3, T-009e60 | Generate real Flutter Pub baseline and candidate locks for the reviewed flutter_svg transition in independent fixtures on the pinned target. Compare archived release, package changelog, matching lockfile digests and declared SDKs in the compiled plan. Record actual resolver and scope limits. | Complete for the isolated Linux Flutter fixture and compiled offline replay. |
| T-009e62 | C38.42, C38.5, C38.39–.41, T-009e61 | Report recorded Flutter and Dart constraints from the bounded baseline and candidate lockfiles and compare them with exact requested target evidence. Retain unverified SDK-owned package origin and make missing or malformed lockfile declarations explicit. | Complete for explicitly selected package plans. Actual Flutter locks verified allowing, excluding and unresolved target evidence. |
| T-009e63 | C38.1, C38.4–.5, C38.42, T-009e50, T-009e61–e62 | Refresh the combined §68 offline gate over the reviewed Flutter and Dart window using actual Flutter Pub locks, selected archive/package guidance and all available supported native source captures. Reconcile the capability closure audit against actual missing sources and project applicability. | Combined gate complete for the selected window and fixtures. Capability closure remains open. |
| T-009e64 | C38.43, C38.4, C38.3, C38.10, T-009e63 | Derive a bounded exact Flutter and Dart guidance selection from verified release inventories and replay available capture files directly from an explicit project-local directory. Report each missing or conflicting expected source and preserve explicit selection and offline behavior. Verify a real distinct release range and retain uncataloged guide and classification gaps. | Complete for primary SDK capture selection. Official Flutter 3.41.4–3.44.1 and independent Dart inventory replay passed. |
| T-009e65 | C38.44, C38.4, C38.5, C38.43, T-009e64 | Include known revision-pinned Flutter supplements, migration guides and platform policies in the same directory selection. Attach only catalog matches relevant to the observed release versions and revisions. Verify automatic replay and incomplete source handling over the reviewed Flutter 3.47.7–3.50.1 range. | Complete for the reviewed catalog and range. All 43 selected captures replayed and an explicit source restored an omitted target policy. |
| T-009e66 | C38.45, C38.4, C38.44, C38.3, T-009e65 | Use the same bounded source selection to explicitly acquire missing SDK directory captures. Reuse authorized capture and create-only protection, preview without downloads, enforce offline policy, preserve existing files and report individual failures and successful checkpoint files. | Complete for the explicit bounded operation. Official Dart acquisition and offline replay passed alongside protected, partial and concurrent fixture cases. |
| T-009e67 | C38.46, C38.5, C38.44, T-009e63 | Assess bounded Linux desktop CMake and native dependency declarations against the exact captured Flutter target policy. Verify a generated Linux project and report missing, dynamic or unsupported declarations independently from the installed toolchain and native builds. | Complete for scoped literal declarations. Generated and modified fixtures replayed without invoking native tools. |
| T-009e68 | C38.5, C38.44, T-009e63, T-009e67 | Observe literal external Kotlin Gradle Plugin declarations and verified built-in Kotlin applicability in scoped Android inputs. Compare a meaningful external version with captured Flutter policy. Preserve dynamic Gradle inputs and installed JVM, actual Gradle resolution and builds as separate evidence. | Complete for scoped declarations and captured policy. |
| T-009e69 | C38.5, C38.47, T-009e68 | Observe literal app-level Kotlin plugin application independently from the settings version declaration. Verify the generated Android scaffold and preserve alias and runtime gaps. | Complete for literal plugin blocks. |
| T-009e70 | C38.5, C38.48, T-009e69 | Resolve scoped Kotlin plugin aliases using the conventional Android version catalog. Verify catalog and source identity and preserve unsupported scopes. | Complete for conventional Android catalogs and scoped app declarations. |
| T-009e71 | C38.5, C38.47, C38.49, T-009e70 | Compare the reviewed app catalog version with the captured Flutter KGP requirement only when external Kotlin policy applies and the app declares application. Verify independently of the settings declaration and preserve dynamic, built-in and runtime gaps. | Complete for conventional app Kotlin aliases and the reviewed Flutter policy. |
| T-009e72 | C38.5, C38.49, C38.50, T-009e71 | Observe the Android application plugin declared by a conventional app catalog alias and compare it independently with the exact target AGP policy. Preserve settings evidence, alias application controls, unsupported scopes and independent runtime gaps. | Complete for conventional app AGP aliases. |
| T-009e73 | §68, C38.1, C38.4, T-009e24, T-009e65, T-009e66 | Extend the reviewed stable patch range to the official Flutter 3.50.2 and Dart 3.14.1–3.14.2 sources. Verify exact archive revisions, digest-bound line review, complete observed range replay and explicit publisher and applicability gaps. | Complete for the identified Flutter and Dart patches. |
| T-009e74 | §68, C38.5, C38.52, T-009e65, T-009e73 | Acquire and verify exact 3.50.2 native publisher policies. Verify revision, digest and target project-plan attachment for all five supported source kinds. Include mismatched revision, missing capture and pending runtime evidence. | Complete for exact native policy sources and static planning. |
| T-009e75 | §68, C38.5, C38.52, C22.10, T-009e73 | Observe applicability of the 3.50.2 generated localization delegate fix to scoped standalone design package declarations. Verify real Flutter generator output across the patch and preserve project resolution and runtime limits. | Complete for the reviewed patch and direct dependency layouts. |
| T-009e76 | §68, C38.1, C38.4, C38.5, T-009e63, T-009e73–75 | Replay the selected combined official release, native, package and project applicability range against Flutter 3.50.2 and independently generated Pub locks. Verify the full corpus and record remaining C38 acceptance limitations. | Complete for the expanded verified corpus and scoped project gate. |
| T-009e77 | §68, C38.5, C38.33, C38.42, T-009e76 | Allow an explicitly selected candidate Pub lockfile in a Flutter upgrade plan before choosing package intervals. Reuse bounded comparison and target SDK constraint evidence. Verify explicit target requirements, changed-package evidence gaps, and no writes. | Complete for independent candidate lockfile planning. |
| T-009e78 | §68, C38.5, C38.35, C38.55, T-009e77 | Select bounded, project-local official package evidence for observed hosted version transitions in actual paired lockfiles. Verify exact association, incomplete or unrelated captures, and read-only operation. | Complete for bounded directory selection and published digest binding. |
| T-009e79 | §68, C38.5, C38.56, T-009e78 | Use the observed package capture selection to acquire missing official listings and available exact archive endpoints into a protected directory. Verify no-write preview, offline refusal, partial acquisition, no overwrite and retry. | Complete for bounded acquisition, protected partial retry and offline replay. |
| T-009e | C38.1, C38.4, C38.5, T-009e3–e54 and applicable dependency and native source evidence | Resolve required release guidance across the selected range, preserve classification and verify the combined end-to-end source coverage, applicability and unknowns. Run scoped regression and record the full C38 acceptance decision. | Combined replay passed, source and classification gaps still open |
| T-010a | T-010, C36, T-003e | Export a read-only ownership and conflict report for interrupted journal operations. Verify competing receipts and current protections. | Queued |
| T-011a | T-011, C52.3, T-002s | Inspect a normalized local profile bundle before installation. Verify the exact version, member digests, project scope, occupied destination and read-only behavior. | Scoped Linux CLI gate verified |
| T-011b | T-011, C52.4, T-011a | Export one exact installed profile and explicitly selected local resources as a versioned descriptor and byte-exact members. Verify deterministic output and an independent inspection round trip, reject protected or occupied paths, and publish the descriptor only after its members. | Scoped Linux CLI gate verified |
| T-011c | T-011, C52.1, C52.2, T-011b | Preview the planned installation of an exact local bundle by reporting reviewed descriptor and member digests, normalized catalog destination, scoped resource destinations, effective protections and trust gaps. Verify protected, occupied, unsafe and invalid inputs and zero writes. | Complete for read-only local preview. |
| T-011d | T-011, C02, C52.1, C52.2, C52.5, T-011c | Apply one reviewed local bundle using exact current input digests and destination preconditions. Publish the compatible immutable catalog record after version-scoped resources. Verify competing writers, drift, interrupted recovery and unchanged active selection. | Complete for guarded local publication and Linux interruption recovery. |
| T-011e | T-011, §82, C52.2, C52.6, T-011d | Inspect a normalized bundle descriptor and exact members from a full commit ID in the project repository. Verify immutable source selection, bounded regular blobs, conflicts and no checkout or writes. | Complete for SHA-1 and SHA-256 project Git repositories. |
| T-011f | T-011, §82, C52.2, C52.6, C52.7, T-011e | Review and install a bundle from a full project Git commit by publishing captured blobs through the local receipt-first pipeline. Bind exact Git source provenance, preserve existing local receipts and verify reviewed update only after installation. | Complete for pinned Git publication and reviewed update in the selected project repository. |
| T-012c | T-012, §90 B, C02, E06 | Run a synthetic no-AI profile through real shared contract reuse, generation and validation. Record executed and unresolved acceptance evidence. | Queued |

## Roadmap and implementation slices

| ID | Scope and prerequisite | Deliverable and acceptance | Status |
| --- | --- | --- | --- |
| T-000 | Continuity, existing branch and owner publication approval | Exact source specification, owner execution instructions, 88 IDs, clean scoped commit and verified remote branch | Verified on branch |
| T-001 | C01, C32, C36, E21, T-000 | Reproduce tests and static analysis. Report local Git upstream state and preserve filter policy with regression tests. | Local verified |
| T-001b | C11, E25, T-001 | Fix generated form analysis with semantics preserved. Run local Flutter smoke and review CI at T-001c. | Scoped Dart fix verified. Later Flutter gate verified in T-001e. |
| T-002 | C02, C03, C04, E03, T-001 | Fill narrow profile, guidance and infrastructure configuration gaps with independent tests. | Planned |
| T-003 | C05, C08–C12, E01–E07, E09, T-002 | Resolve source roles and wire safe profile, spec, template and wizard behavior through normal CLI entry points. | Planned |
| T-004 | C16, C21, E22–E27, E29, E35, T-003 | Extend contracts and deterministic UI/form/workflow behavior. Run generated Flutter behavior tests. | Planned |
| T-005 | C13–C15, C17, C19, E08, E31, T-003 | Incremental resolved indexing, affected consumers and safe bounded context. | Planned |
| T-006 | C06, C22, C25, C28–C31, C50, E34, T-001, T-004 | Evidence-based validation, workflow execution, lifecycle and acceptance. | Planned |
| T-007 | C23, C24, C26, E14–E20, E32, E33, T-005, T-006 | Bound provider actions with policy, capability checks and recoverable handoffs. | Planned |
| T-008 | C18, C20, E10–E13, E28, E30, T-004, T-005 | Design adapters, preview and scope-safe enhancement with supported render evidence. | Planned |
| T-009 | C07, C37–C44, T-001, T-006 | Supported release intelligence, rehearsed migration and recoverable verified changes. | Planned |
| T-010 | C33–C36, C45–C48, T-004, T-005, T-006 | Safe maintenance, bootstrap, CI/release preparation and observable limits. | Planned |
| T-011 | C27, C49, C51–C53, T-006 | Compatible shared services, supported extensions and local/Git distribution. | Planned |
| T-012 | §90–§99, T-004 through T-011 | Test scenario matrix, cross-platform CI, activation outside checkout, distribution review and per-ID reconciliation. | Planned |

| T-002r | C02.1, §11, T-002a | Create explicitly requested local profile manifests through the project create-only pipeline. Verify the normal profile catalog accepts the generated manifest, dry-run matches, and protected and existing files are refused. | Local verified |

| T-002q | C02.1, C02.2, §§11 and 86, T-002p, T-001f | Validate optional profile Flutter SDK compatibility constraints and compare against bounded observed SDK evidence. Verify compatible, incompatible and unavailable cases and preserve explicit pin behavior. | Local verified |

| T-002p | C02.1, C02.2, §§11 and 86, T-002a | Add local profile Dart SDK compatibility constraints with explicit schema validation and advisory comparison in profile validation and selection. Check existing profiles, malformed constraints, compatible and incompatible tooling, and unchanged pin behavior. | Local verified |

| T-002o | C02.1, C02.7, §§11, 86, 88, T-002m, T-002n | Apply an exact reviewed update with active ID and newer-version checks repeated under the configuration lock. Verify stale evidence, same-precedence refusal, no app source edit and original backup. | Native scoped verified |

| T-002n | C02.1, §§11 and 86, T-002m | Preview an explicit update of the active pinned profile to a newer exact installed version of the same ID. Report effective configuration comparison and override effects, with downgrade and version ambiguity refusal. | Local verified |

| T-002m | C02.1, C01.13, §§11, 86, 88, T-002l | Generate exact profile pin candidate bytes while preserving other configuration values, and bind review to baseline/candidate digests. Verify write scope, stale evidence and retained backup on each supported native runner. | Native scoped verified |

| T-002l | C02.1, §§11 and 86, T-002k, T-001m | Preview explicit local profile selection after validating the exact target and its effective rules, generators and protections. Report proposed pin and override effects without writing configuration or application code. | Local verified |

| T-002k | C02, §11, T-002a | Compare two exact installed versions of one local profile. Use its validated manifests, report field and named generator and rule deltas without content, and preserve active configuration. | Local verified |

| T-002a | C02, T-001 | Validate active and exact installed profiles using the existing catalog. | Local verified |

| T-004a | C16, T-001 | Respect operation override and local-reference semantics in API contract diffing. | Local verified |

| T-001c | E25, C36, T-001b, T-004a | Record actual cross-platform CI and generated fixture results. | CI verified |

| T-003b | C32, C36, T-001 | Reject case-folded parent aliases within an entire create plan. | Local verified |

| T-002b | C03, C04, T-001 | Inspect exact definitions and validate local skill front matter without executing scripts. | Local verified |

| T-001d | C11, E25, §§90/98, T-001c | Compile Web fixture and require expected artifacts through the existing smoke flag. | Verified in T-001e |

| T-003a | C06, T-001 | Store versioned local ADRs and query effective supersession via CLI and Dart. | Local verified, planning integration pending |

| T-001e | C11, E25, §§90/98, T-001d | Verify actual Web output from the fixed smoke runner, in CI and locally. | Verified |

| T-003d | C06, C14, E32, T-003a | Include effective, exact-linked ADRs in explicitly requested handoffs, with provenance and redaction. | Local verified |

| T-002c | C03, C14, T-002b | Bound metadata reads without decoding the skill body or leaking malformed YAML fragments. | Local verified |

| T-003c | C32, C36, T-003b | Persist opt-in owned-create plans and receipts with read-only inspection. | Local verified, recovery pending |

| T-004b | C16, T-004a | Inspect effective parameter descriptors and partial metadata with safe local pointer resolution. | Local verified |

| T-002d | E03, C01, T-001 | Prompt in terminal init and protect only explicitly selected scoped roots. | Local verified |

| T-003e | C36, C25, T-003c | Plan interrupted-create recovery from verified metadata, current protections and conflict evidence. | Local verified, apply open |

| T-004c | C21, C16, T-004b | Generate deterministic local success and empty fixtures with authoritative scalar constraints. | Local verified, broader scenarios open |

| T-005a | C05, E04, T-002d | Report verified observations and tentative conventions from scoped configured source. | Local verified, project-wide extraction open |

| T-012a | §96, T-004c, T-005a | Verify Linux path activation outside checkout and clean 184-test regression. | Local verified |

| T-012b | §90:A, T-012a | Run the whole activated offline no-AI Flutter scenario. | Linux verified |

| T-005b | C17, E04, T-005a | Report scoped resolved graph and cycles from configured public declaration evidence. | Local verified, broader index and impact open |

| T-004e | C11.5, C16.5–C16.6, T-004d | Generate nested typed codecs from supported finite local component graphs. Run full Dart gates and the generated Flutter CI fixture. | Verified |

| T-007b | C23.5, E22.3, T-001 | Add versioned adapter descriptions, observed readiness and deterministic read-only preflight. Verify schema, policy and MCP scope. | Local verified |

| T-008e | C37.3, C41.2, T-008d | Assess declared target constraints and rehearse target resolution and platform checks in an isolated checkout. | Local verified |

| T-008f | C42.2, T-008e | Assess static Android declarations against the pinned Flutter 3.50.1 Gradle checker. Report dynamic or missing evidence and keep execution pending. Verify Kotlin and Groovy fixtures. | Local verified |

| T-002e | C03.5, C14, T-002c | Add opt-in inventory of scoped local skill references, assets and scripts with deterministic ordering and explicit bounds. Verify output, path handling and default metadata-only behavior in service and CLI tests. | Local verified |

| T-002f | C03.6, T-002e | Compare two exact project-local skill copies. Report changed metadata fields, instructions and reviewed resource files without exposing contents. Verify binary resources, malformed manifests, bounded reads and protected paths. | Local verified |

| T-002g | C03.7, C32, T-002f | Install an explicit project-local skill bundle with bounded binary copies, protected-path and conflict preflight. Verify dry-run, binary preservation, registry discovery and manifest publication ordering. | Local verified |

| T-002h | C03.8, T-002g | Store explicit versioned local bundles in a separate catalog with exact inspection and concurrent version coexistence. Preserve active configuration and create-only protection. Verify scope, version metadata, duplicates and malformed inputs. | Local verified |

| T-002i | C03.9, T-002h | List and validate managed skill versions through read-only commands. Report malformed, incomplete or linked catalog records with bounded and redacted diagnostics. Preserve the active inventory behavior. | Local verified |

| T-002j | C03.10, T-002h/T-002i | Synchronize an exact local versioned bundle using existing create-only install and byte comparison. An identical version is a no-op, a new version is installed and a conflicting exact version is rejected. Verify dry-run and protected paths. | Local verified |

| T-003g | C06.5, C31, T-003d | Add a read-only feature plan with effective linked decisions and rejected alternatives, provenance, pending work and scoped checks. Preserve handoff and MCP behavior. | Local verified |

| T-003h | C06.6, T-003g | Verify exact feature and related ADR reference targets from a selected decision. Report unresolved evidence and unsupported namespaces without inferring authority. Verify missing, scoped and malformed links. | Local verified |

| T-003i | C06.7, C04, T-003h | Resolve opt-in ADR rule links by exact ID using the effective rule catalog. Verify profile defaults, project overrides, missing and malformed records, and unchanged default inspection and rule evaluation. | Local verified |

| T-003j | C06.8, C03, T-003i and T-002j | Verify exact selected local `SKILL.md` paths through the active skill catalog. Verify default and configured selection, malformed and missing files, path scope, redaction and read-only output. | Local verified |

| T-003k | C06.9, C11, T-003j | Verify exact local template paths declared by effective custom generators without reading or rendering them. Distinguish unregistered references, unavailable configuration, missing and unsafe targets. Verify installed inline definitions, project file overrides and unchanged generation. Logical IDs without exact registrations stay unresolved. | Local verified |

| T-003l | C12.3, C11, T-003k | Add `template list` for effective custom generator templates. Identify inline versus file-backed sources and exact path status without rendering or revealing body contents. Verify profile replacement, missing inputs and no writes. Report the scope of the supported inventory. | Local verified |

| T-003m | C12.4, C11, T-003l | Add scoped `template inspect GENERATOR` and `template validate GENERATOR` for exact configured generators. Inspect safe metadata. Validate local source and declared placeholders without rendering, writing or running hooks. Verify unknown IDs, incomplete files, typed partial evidence and no body disclosure. | Local verified |

| T-003n | C10.3, C01, T-003g | Add read-only `feature spec validate FILE` and `feature spec validate SCOPE NAME`. Share the canonical import and stored record parsers. Report schema version, exact identity and count evidence. Verify invalid input, wrong stored identity, bounds, redaction and no writes. This supplies the validation baseline for spec migration. | Local verified |

| T-003o | C10.4, C02, C14, T-003n | Add schema v2 with explicitly recorded profile identity and exact version or unknown values. Continue accepting v1 records. Verify mixed catalogs, invalid version data and metadata in explicitly selected portable context. Keep migration of existing records a separate explicit step. | Local verified |

| T-003p | C10.5, C36, T-003o | Add `feature spec migrate FILE OUTPUT` for explicit create-only v1-to-v2 candidates outside the active catalog. Preserve identity, content and unknowns, initialize new profile fields to unknown, and verify dry-run parity, protected targets, malformed input and no writes to the input record. | Local verified |

| T-003q | C10.6, C02, C06, T-003o | Compare recorded v2 profile provenance with the effective project profile inside `feature plan`. Distinguish known matches, disagreements and unknown values. Verify exact versions, no writes, legacy v1 behavior and the existing portable context budget. | Local verified |

| T-003r | C10.7, C32, T-003p | Bound alias-expanded feature input and normalized output before expensive processing. Ensure newly written specs and migration candidates stay within the project format's read limits. Verify repeated YAML aliases, output escaping, redaction and no partial writes. | Local verified |

| T-003s | C12.5, C11, T-003m | Add developer-guided extraction from one explicitly selected local Dart file, using exact literal-to-variable mappings and create-only template output. Verify secret checks, protected paths, dry-run parity and a real generator golden round trip. | Local verified |

| T-003t | C12.6, C03, T-003s and T-002h | Add deterministic `template create --from-skills` from an exact selected local Dart example in one active or managed skill. Reuse template extraction, preserve protection and check exact version, unsafe path refusal, no scripts and golden generation. | Local verified |

| T-003u | C04.4, C28, T-003i | Add `rule explain ID` for one exact effective rule. Report the validated definition, scoped findings and evidence status through the existing evaluator. Verify profile override, unrelated rules excluded, manual or semantic evidence pending and no writes. | Local verified |

| T-003v | C04.5, C32, T-003u | Accept a versioned local rule manifest through `rule add FILE`, using the current rule parser and a separate create-only catalog. Verify exact version, preserved definition, preview parity, malformed records, conflicts and protected paths. Keep catalog installation independent of activation. | Local verified |

| T-003w | C04.6, C32, T-003v | Add exact version inspection and bounded inventory of managed local rules. Verify record identity, deterministic order, incomplete evidence, redaction and unchanged active rule commands. | Local verified |

| T-003x | C04.7, C02, T-003w | Select exact managed rule versions with explicit `rule_versions` project pins. Verify overrides, conflicts, missing-version repair and normal evaluator and ADR link behavior. | Local verified |

| T-003y | C04.8, C06, T-003x | Report exact active managed rule version and manifest provenance in rule reports and ADR link evidence. Verify selected identity and unchanged inline behavior. | Local verified |

| T-003z | C04.9, C28, T-003y | Check exact forbidden URI literals in direct and conditional Dart imports. Verify scoped syntax evidence, incomplete sources and inline, profile and managed rule entry points. | Local verified |

| T-006a | C04.10, C28, T-003z | Extend forbidden Dart import checks with explicit lexical URI prefixes for namespace boundaries. Verify exact selectors, prefix scope, deduplicated evidence and managed declarations. | Local verified |

| T-006b | C04.11, C28.4, T-001, T-006a | Add fast changed-only validation from the local Git worktree inventory. Verify protected path changes, rename/delete evidence, file scoping, project-wide required paths, clean projects, nested worktrees and unavailable inventory. Complete when fast CLI tests and standard Dart gates pass. | Local verified |

| T-006c | C04.12, C28, T-006a, T-006b | Add a separate forbidden export rule using the existing bounded Dart directive parser. Verify direct and conditional export evidence, exact/prefix behavior, changed-only scope, incomplete source evidence and profile and managed declarations. Complete when scoped CLI tests and Dart gates pass. | Local verified |

| T-006d | C04.13, C28, T-006b, T-006c | Add scoped deterministic checks for forbidden direct inheritance type names. Verify Dart class and mixin clauses, qualified spelling, exclusions, malformed or unsafe source evidence, changed-only behavior and normal rule declaration entry points. Complete when scoped CLI tests and Dart gates pass. | Local verified |

| T-005d | C17.4, T-005c, T-006b | Report indexed library impact from local Git paths. Verify direct and indirect graph evidence, removed and unindexed changed paths, clean and unavailable Git evidence, nested worktree scoping and existing symbol lookup. Complete when CLI regressions and standard Dart gates pass. | Local verified |

| T-005e | C17.5, T-005c, T-005d | Surface indexed test file candidates separately from the existing import groups. Verify explicit scope, conventional test paths, deterministic order, duplicate handling, coverage gaps and no execution. Complete when graph and CLI regressions pass. | Local verified |

| T-005f | C17.6, T-005d, T-005e | Report scoped resolved library units separately from public symbols and consume them in the graph. Verify declaration-free files, library parts, file evidence, supplied legacy graphs and unchanged symbol and role lookup. Complete when graph, core and CLI gates pass. | Local verified |

| T-005g | C17.7, T-005f | Record resolved export edges and incorporate them into reverse impact and cycle evidence. Verify declaration-free barrels, distinction from imports, out-of-scope endpoints and legacy graph input. Complete when graph, core and CLI gates pass. | Local verified |

| T-005h | C17.8, T-005f, T-005g | Resolve safe project-local import identities outside package URI space. Verify indexed and outside-root edges, existing package and Dart imports, no absolute path output and test support impact. Complete when graph and CLI tests and Dart gates pass. | Local verified |

| T-005i | C17.9, T-005g, T-005h | Report scoped conditional URI alternatives independently of active resolved edges. Verify direct and conditional import and export alternatives, safe paths and declaration-only evidence. Complete when graph and CLI tests and Dart gates pass. | Local verified |

| T-005j | C17.10, T-005d, T-005h | Add optional explicit base commit comparison for Git impact. Verify exact local commit ID resolution, scoped committed paths, renamed and removed evidence, clean ranges, invalid refs and unchanged worktree behavior. Complete when Git integration tests and Dart gates pass. | Local verified |

| T-005k | C13.3, C17, T-005f, T-005g, T-005j | Capture an opt-in versioned library graph snapshot through the guarded core index workflow. Verify version 1 compatibility, exact schema and scope, bounded storage, stable digest and dry-run parity. Complete when snapshot and CLI gates pass. | Local verified |

| T-005l | C13.4, C17, T-005k | Record optional local Git provenance for captured dependency graphs. Verify exact observed HEAD, dirty and unavailable worktree status, bounded compatible storage, snapshot scope and preview parity. Complete when snapshot, Git and CLI gates pass. | Local verified |

| T-005m | C17.11, T-005j, T-005l | Use an optional exact-base graph snapshot for removed source impact. Verify revision and clean provenance, partial coverage, separated historical impact, moved sources and unchanged current queries. Complete when Git integration and Dart gates pass. | Local verified |

| T-005n | C17.12, T-005d, T-005m | Add opt-in public declaration candidates for current Git changed paths. Verify exact source matching, deterministic qualified IDs, distinct indexed and missing declaration evidence, and unchanged default and historical output. Complete when real Git CLI regressions and Dart gates pass. | Local verified |

| T-005o | C13.5, T-005k, T-005l | Compare a stored graph snapshot's observed clean Git marker to scoped current Git evidence on request. Verify exact match, local drift, changed HEAD, unavailable or absent provenance, unchanged default inspection and no live source rediscovery. Complete when Git CLI and snapshot tests and Dart gates pass. | Local verified |

| T-005p | C13.6, T-005k, T-005o | Compare exact captured library graphs on request within the snapshot diff command. Verify deterministic node, source membership and import and export deltas, captured scope and findings gaps, legacy compatibility, and unchanged contract diff output. Complete when snapshot and CLI regressions and Dart gates pass. | Local verified |

| T-005q | C13.7, T-005d, T-005p | Implement the read-only changed-only index inventory through the normal CLI. Verify bounded exact content fingerprints for existing scoped Dart files, removed paths, ignored and out-of-scope paths, unsafe or unreadable inputs, and stable deterministic output. Complete when Git CLI and Dart gates pass. | Local verified |

| T-005r | C13.8, T-005q, T-005l | Include Git-visible project dependency and analysis configuration inputs in changed-only inventory. Verify config-only changes, deletions, independence from Dart coverage, exact scoped paths, and ignored tooling-input limits. Complete when Git CLI and Dart gates pass. | Local verified |

| T-005s | C13.9, T-005q, T-005r | Add an initial read-only configured Dart source inventory through `index` with bounded traversal and existing fingerprint evidence. Verify nested and overlapping roots, regular files, link boundaries, exact budgets, stable output and operation outside Git. Complete when CLI regressions and Dart gates pass. | Local verified |

| T-005t | C13.10, T-005k, T-005s | Save an optional immutable source fingerprint baseline through `index --snapshot ID` and inspect it by exact ID. Verify scoped paths, stable normalized data and digest, bounded validated reads, dry-run parity, partial evidence and create-only protections. Complete when CLI regressions and Dart gates pass. | Local verified |

| T-005u | C13.11, T-005s, T-005t | Compare one exact saved baseline against current configured source fingerprints. Verify content changes and unchanged matches, additions and removals under complete comparable scope, and explicit partial or different-scope evidence. Complete when CLI regressions and Dart gates pass. | Local verified |

| T-005v | C13.12, T-005r, T-005u | Add opt-in Git changed-only comparison for an exact baseline. Verify modified, added, removed and unchanged candidates without traversing unaffected files. Preserve explicit invalidation, unsafe and partial coverage and unchanged default source comparison. Complete when real Git CLI tests and Dart gates pass. | Local verified |

| T-005w | C13.13, T-005l, T-005t, T-005v | Record opt-in observed scoped Git state with immutable source fingerprint baselines. Verify exact clean revision, dirty or unavailable evidence, earlier records, unchanged default capture and dry-run parity. Complete when snapshot and Git CLI tests and Dart gates pass. | Local verified |

| T-005x | C13.14, T-005j, T-005v, T-005w | Compare exact committed Git path candidates from the selected baseline's observed clean base. Verify additions, removals and digest changes in the bounded range, dirty current evidence, clean and unavailable ranges, legacy refusal and unchanged default comparison. Complete when real Git CLI and Dart gates pass. | Local verified |

| T-005y | C13.15, T-005r, T-005x | Preview a scoped incremental refresh from an exact clean Git baseline. Verify planned additions, removals and replacements, carried entries with provenance, and refusal to infer a ready refresh across changed configuration, partial Git evidence or incompatible scope. Complete when CLI regressions and Dart gates pass. | Local verified |

| T-005z | C13.16, T-005t, T-005y | Persist an eligible incremental refresh outcome on explicit request. Verify guarded create, deterministic dry-run and digest, original baseline preservation, exact provenance for carried and observed records, read-only inspection and refusal to persist blocked previews. Complete when Git CLI and Dart gates pass. | Local verified |

| T-005aa | C13.17, T-005b, T-005f, T-005z | Expose `inspect project` as a compact configured resolved inventory query. Verify exact scope, stable source, library and declaration counts, available and partial coverage, and absence of raw source bodies. Complete when CLI and analyzer regressions pass. | Local verified |

| T-005ab | C13.18, T-005c, T-005aa | Expose `inspect symbol NAME_OR_ID` and `inspect class NAME_OR_ID` through scoped resolved discovery. Verify exact and qualified identity, deterministic disambiguation, private and out-of-scope exclusion, compact evidence, missing results and partial coverage. Complete when CLI and analyzer regressions pass. | Local verified |

| T-005ac | C13.19, C10, T-003n, T-005ab | Query compact feature catalog evidence from `inspect feature`. Verify exact name and scoped identity, ambiguity, unavailable or partial catalog evidence, compact output and read-only behavior. Complete when feature and CLI gates pass. | Local verified |

| T-005ad | C13.20, T-005k, T-005l, T-005ac | Add `index --rebuild` for configured resolved discovery and an optional guarded graph snapshot. Reuse the same resolved format and provenance workflow as `core index`. Verify scope and counts, partial findings, snapshot/dry-run parity, protected paths and existing CLI behavior. Complete when CLI and graph gates pass. | Local verified |

| T-005ae | C13.21, T-005k, T-005ab, T-005ad | Add explicit captured symbol and class lookup through the existing compact inspection commands. Verify exact snapshot and identity, bounded validated stored fields, partial coverage and independence from current files/configuration. Complete when snapshot and CLI gates pass. | Local verified |

| T-005af | C13.22, T-005i, T-005k, T-005ad | Persist scoped conditional import and export declarations in new graph snapshots. Verify exact defaults, alternatives, stable normalized order, historical reads, legacy availability distinctions, and bounded malformed input rejection. Complete when snapshot and CLI gates pass. | Local verified |

| T-005ag | C13.23, T-005p, T-005af | Compare scoped conditional declaration shapes with deterministic multi-set deltas and explicit availability. Verify added and removed declarations, precedence changes, line-only moves, repeated declarations and legacy or partial evidence. Complete when graph and CLI gates pass. | Local verified |

| T-005ah | C13.24, T-005f, T-005aa, T-005ae | Add exact file inspection across live resolved roots and captured graphs. Verify scoped paths, exact source membership, declaration-free files and parts, compact private-content boundaries, legacy coverage and independence from live configuration in captured mode. Complete when CLI and graph gates pass. | Local verified |

| T-005ai | C13.25, T-005m, T-005z, T-005ah | Add a read-only resolved refresh plan using an exact persisted source refresh, its validated source baseline, and a compatible clean base graph. Verify revision, baseline digest and scope matching, affected library traversal, added and unmapped paths, and partial graph evidence. Complete when the normal CLI and graph regression gates pass. | Local verified |

| T-005aj | C13.26, T-005f, T-005ai | Analyze an explicitly bounded affected source subset from persisted refresh evidence. Verify same clean revision and scope, candidate fingerprints before and after analysis, removal handling, partial coverage and cold source exclusion. Complete when scoped analyzer and CLI gates pass. | Local verified |

| T-005ak | C13.27, T-005af, T-005ai, T-005aj | Merge the dependency graph units and declared conditional evidence in a read-only preview. Use exact captured per-source units and eligible guarded reanalysis. Verify carried and observed provenance, removed units, complete final membership, normalized graph parity with a full rebuild, and conservative incomplete evidence. Complete when real CLI and graph gates pass. | Local verified |

| T-005al | C13.28, T-005z, T-005ak | Persist approved eligible incremental dependency graph evidence in a separate immutable registry. Verify exact input provenance, bounded validation, guarded create and dry-run digest parity, unavailable preview refusal, and historical reads. Complete when real CLI and graph gates pass. | Local verified |

| T-005am | C13.29, T-005w, T-005ad, T-005ak | Bind an opt-in resolved rebuild graph capture to an exact persisted source baseline. Validate clean Git provenance, matching roots and complete resolved membership. Read guarded fingerprints around analyzer discovery and persist exact source baseline provenance. Complete when byte drift, missed membership, legacy records, dry-run and CLI regression gates pass. | Local verified |

| T-005an | C13.30, T-005al, T-005am | Add a read-only compatibility check for a saved resolved graph and candidate baseline. Verify the referenced source refresh digest, exact clean revision, roots, complete graph membership, and fingerprint equality. Complete when exact historical CLI, malformed record and regression gates pass. | Local verified |

| T-005ao | C13.31, T-005ai, T-005al, T-005an | Extend resolved refresh planning to an explicit compatible saved incremental graph. Verify exact previous record provenance, candidate baseline compatibility, affected and removed source mapping, degraded evidence and default core graph behavior. Complete when compiled Git and graph gates pass. | Local verified |

| T-005ap | C13.32, T-005aj, T-005al, T-005ao | Extend guarded reanalysis, graph preview and persistence to explicit compatible saved incremental inputs. Validate resource and source evidence through each iteration. Verify typed immediate provenance, graph parity in a real subsequent cycle, guarded save and historical reads. Complete when compiled Git and storage gates pass. | Local verified |

| T-005aq | C13.33, T-005z, T-005ak, T-005ap | Reanalyze explicit added Dart candidates in current bounded source refresh scope. Verify candidate fingerprints, new library and part membership, simultaneous removal, graph parity and refusal on incomplete analyzer evidence. Complete when real Git CLI and snapshot gates pass. | Local verified |

| T-005ar | C13.34, T-005s, T-005ak, T-005aq | Reuse bounded source inventory around graph preview and save. Require observed membership and fingerprints to match the saved source refresh. Verify ignored additions, skipped or unsafe scope, and unchanged selected-only behavior. Complete when graph, source inventory and real CLI tests pass. | Local verified |

| T-005as | C13.35, T-005r, T-005am, T-005ar | Observe exact known project analyzer inputs around an opt-in bound graph capture and persist guarded provenance. Verify absent, present, unsafe and drift cases, legacy format and historical graph reads. Complete when input, graph and compiled CLI gates pass. | Local verified |

| T-005at | C13.36, T-005as, T-005ap, T-005ar | Guard incremental graph preview and save against drift of recorded analyzer inputs and persist the matched evidence through derived records. Verify ignored drift, successful chained resolution, legacy options, selected-only analysis and historical inspection. Complete when focused graph and compiled CLI gates pass. | Local verified |

| T-005au | C13.37, T-005as, T-005at | Expose opt-in live input comparison from both historical graph readers without changing default inspection or Git evidence. Verify exact path deltas, unavailable and legacy coverage, and read-only behavior. Complete when input and compiled CLI tests pass. | Local verified |

| T-001f | C01.6, T-001, T-008b | Reuse bounded local Flutter SDK cache and project pin discovery in doctor. Keep existing launcher and host fields, distinguish cached from unavailable evidence, and avoid executing the tool. Verify successful cached evidence, invalid, oversized and unavailable inputs, and upgrade compatibility. Complete when foundation, maintenance and CLI tests pass. | Local verified |

| T-001g | C01.7, T-002d, T-001f | Observe bounded package identity, platform directory and SDK evidence before init prompts and include it with initialization results. Preserve unattended operation, create-only output and explicit selections. Verify available, malformed, linked and missing inputs and equivalent dry-run config. Complete when discovery and init gates pass. | Local verified |

| T-001h | C32.7, T-001, existing config show | Apply bounded output redaction in config show using the existing security detectors. Retain safe settings and environment references, preserve config and effective resolution, and cover nested values and credential links in human and JSON modes. Complete when security and foundation gates pass. | Local verified |

| T-001i | C01.8, T-001, T-002d | Implement quiet human summaries, verbose diagnostics and explicit color controls. Preserve help, version, errors, required input prompts, JSON and protocol streams. Verify terminal and redirected output and conflicting flags. Complete when CLI output and foundation gates pass. | Local verified |

| T-001j | C01.9, T-002d, T-001g, T-001i | Detect interactive EOF before confirmation and return a documented interruption exit before writes. Verify terminated input and empty or partial EOF, normal flags, and real terminal behavior. Complete when init and foundation gates pass. | Local verified |

| T-001k | C01.10, T-001 | Coordinate Git timeout cleanup, direct-process termination and subprocess pipe closure. Preserve normal results and timeout status. Verify an isolated caller can exit even if a descendant temporarily holds output handles. Complete when maintenance and regression gates pass. | Local verified |

| T-001l | C01.11, T-001, T-002a, T-001h | Validate an explicit scoped configuration file through the existing schema, profile and rule checks. Preserve default validation and configurations. Verify compatibility errors, valid and unavailable references, unsafe file rejection, and independence from active config. Complete when foundation and profile gates pass. | Local verified |

| T-001m | C01.12, T-001l, T-003b | Preview a configuration edit from one exact local candidate with matching parsed and fingerprinted bytes. Compare the active baseline, check protections and report unchanged or proposed replacement. Verify redaction, conflicts, scope and no writes. Complete when project and CLI gates pass. | Local verified |

| T-001o | C01, §9, T-001i | Show bounded activity feedback for slow human terminal operations on stderr. Verify suppression for JSON, redirected output, quiet mode and prompting, with cancellation at dispatch completion. | Local verified |

| T-001p | C01, §§9 and 88, T-001m | Expose and document an approval-required exit for a configuration apply attempted without review evidence. Verify stable JSON, no writes and existing invalid-evidence behavior. | Local verified |

| T-001q | C01, §10, T-001g | Observe explicit local Pub workspace member manifests during init using bounded, project-scoped reads. Verify advisory output, unsupported declarations and unchanged writes. | Local verified |

| T-001w | C01.9, §§9 and 89, T-001j | Treat terminal interrupt during the init prompt as explicit cancellation. Verify shell exit 130 and no configuration write with a real terminal interrupt. Preserve the host terminal’s normal signal handling. | Linux native verified |

| T-001v | C01.2, §10, T-001g | Share strict platform-directory observations between init and doctor. Verify linked targets and wrong entry types do not become platform evidence. | Local verified |

| T-001u | C01.2, §10, T-001s | Observe available exact local profile versions before init through the profile catalog. Verify bounded advisory evidence, invalid-record handling and unchanged explicit profile selection. | Local verified |

| T-001t | C01.2, §10, T-001g | Observe a valid local Dart SDK constraint against the running Dart SDK before init, without executing launchers or selecting tooling. Verify allowed, mismatched and unavailable evidence. | Local verified |

| T-001s | C01.2, §10, T-001g | Observe existing built-in skill, managed rule, API contract, design and localization locations without loading their contents. Verify scoped paths, link refusal and unchanged initialization choices. | Local verified |

| T-001r | C01, §10, T-001q | Expand a bounded immediate-child Pub workspace wildcard below a literal in-project ancestor. Verify deterministic member order, excluded links, caps and unchanged init selections. | Local verified |

| T-001n | C01.13, T-001m, T-003c, T-003e | Reviewed configuration apply across supported platforms. Completion requires permission preservation, conflicts, interruption and actual native verification for all child tasks. | Parent, decomposed |

| T-001na | T-001n, T-001m | Linux apply from exact reviewed digests with a private backup, verified metadata, cooperating lock, same-filesystem rename and real process interruption checks. | Local verified |

| T-001nb | T-001n, T-001na | Reuse exact review, protected scope, lock and recovery. Use BSD metadata operations for mode, owner and group. Refuse ACLs and flags that the writer cannot preserve. Verify native apply, conflict, interruption and recovery in GitHub Actions and preserve Linux behavior. | Native verified |

| T-001nb1 | C01.13, T-001nb | Retain the macOS read-only config fixture from the paused implementation and verify refusal of active ACLs with extended attributes and ACL-bearing private storage. Native Actions evidence is required. | Native verified |

| T-001nc | T-001n, T-001na | Windows reviewed configuration apply. Native permission preservation, private backup, serialization, exact bytes and recovery are verified by the child tasks. | Parent, decomposed |

| T-001nc1 | T-001nc | Capture Windows file identity, volume and link count from a no-follow handle. Refuse reparse points, type mismatches and hard-linked files. Verify identity across a same-volume rename and refusal cases in Windows CI. | Native verified |

| T-001nc2 | T-001nc | Create Windows recovery directories and files with a protected current-user-only DACL at creation. Verify the actual DACL from a no-follow handle and reject widened permissions. | Native verified |

| T-001nc3 | T-001nc1, T-001nc2 | Integrate the Windows CLI writer, permission-preserving publication, exact review and OS locking. Verify security, interruption, contention and recovery on Windows. | Native scoped verified |

| T-R01 | E06, E07, remote recovery baseline | Recover explicit custom generator core bindings while retaining newer remote work. Verify the generated app calls the existing synthetic core contract. | Local verified |
| T-008a | C37, T-001 | Inspect an exact inclusive Flutter Linux stable release range from a local archive snapshot. Verify known entries, conflicts, architecture gaps and archive provenance. | Local verified |
| T-005c | C17, T-005b | Report direct and indirect scoped importers by exact symbol identity. Verify qualified disambiguation, cycle traversal and unknown results. | Local verified |
| T-008b | C37, T-008a | Attach the local archive range to a read-only upgrade plan. Verify cached and explicit baseline selection and provenance. | Local verified |
| T-003f | C36, T-003e | Verify size and EOF on the same open digest handle and retain read-only recovery uncertainty. Test recovery conflict and replaced-file evidence. | Local verified |
| T-008c | C37, T-008b | Include reviewed, dated series guidance and pinned patch changelog entries. Verify official references and exact-version coverage gaps. | Local verified |
| T-004d | C11, C16, T-004b | Generate a typed Dart codec for a selected supported flat OpenAPI component. Verify strict JSON fields, nullability, and generated model analysis. | Local verified |
| T-008d | C37, C41, T-008c | Assess Flutter 3.50 Material and Cupertino deprecations from parsed source imports and declared runtime dependencies. Verify independent pending compatibility state. | Local verified |

Cross-cutting gates are deterministic operation, authorization and recovery, protected infrastructure, evidence, compatibility and public/private boundaries. Existing code and tests determine which planned slices need further implementation.
Historical slice evidence and residual limits are recorded in the [verification report](VERIFICATION_REPORT.md) and [progress](PROGRESS.md).
