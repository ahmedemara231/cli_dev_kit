import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:args/args.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:pub_semver/pub_semver.dart';
import 'package:yaml/yaml.dart';
import 'package:yaml_edit/yaml_edit.dart';

import 'ai_capabilities.dart';
import 'analyzer_inputs.dart';
import 'api_models.dart';
import 'api_widget_roles.dart';
import 'architecture.dart';
import 'build_info.dart';
import 'changes.dart';
import 'config_edit_writer.dart';
import 'contract_catalog.dart';
import 'contracts.dart';
import 'core_bindings.dart';
import 'core_snapshots.dart';
import 'create_journal.dart';
import 'dart_release_inventory.dart';
import 'decisions.dart';
import 'dependency_graph.dart';
import 'dependency_impact.dart';
import 'feature_template_sources.dart';
import 'features.dart';
import 'flutter_archive_download.dart';
import 'flutter_releases.dart';
import 'generation.dart';
import 'git_provenance.dart';
import 'guidance.dart';
import 'handoff.dart';
import 'infrastructure.dart';
import 'json_example_inventory.dart';
import 'localization.dart';
import 'localization_generation.dart';
import 'localization_usage.dart';
import 'maintenance.dart';
import 'mcp.dart';
import 'minimal_starter.dart';
import 'mock_data.dart';
import 'openapi_draft_validation.dart';
import 'package_guidance_directory.dart';
import 'postman_request_inventory.dart';
import 'profile_bundle.dart';
import 'profile_bundle_install.dart';
import 'profiles.dart';
import 'shared_widget.dart';
import 'project.dart';
import 'project_inspection.dart';
import 'pub_package_metadata.dart'
    show pubArchiveSourcePrefix, pubPackageSourcePrefix;
import 'resolved_graph_snapshots.dart';
import 'resolved_refresh_plan.dart';
import 'rule_catalog.dart';
import 'sdk_guidance_capture.dart';
import 'security.dart';
import 'snapshot_reader.dart';
import 'source_fingerprints.dart';
import 'source_snapshots.dart';
import 'workflows.dart';

const _usage =
    '''
DevKit $version

Usage: devkit [options] <command>

Commands
  init [--core-root PATH] [--protect PATH]  Initialize project configuration
       [--profile ID] [--profile-version VERSION]
  doctor                                    Report local tool and project availability
  status                                    Report project configuration state
  ai status                                 Report optional AI adapters and mode
  config show | validate [--file PATH]      Read settings or validate a configuration
  config edit --from PATH --dry-run          Preview a validated configuration replacement
  config edit --from PATH --expect-baseline SHA --expect-candidate SHA
                                            Apply an explicitly reviewed configuration replacement
  profile list | inspect [ID VERSION]      Show bundled and local profile versions
  profile validate [ID VERSION]            Check the active or an installed profile
  profile create ID VERSION OUTPUT          Create a local profile manifest
  profile scaffold minimal [--journal]     Add Flutter tokens, ARB, test and setup guide
  profile import FILE                       Import a local versioned profile
  profile export ID VERSION OUTPUT          Export an exact installed profile manifest
  profile export-bundle ID VERSION OUTPUT [--resource PATH ...] [--license ID] [--dry-run]
                                            Export an exact local profile bundle
  profile inspect-bundle FILE [--from-commit SHA]
                                            Inspect an exact profile bundle
  profile install FILE [--from-commit SHA] --dry-run
                                            Preview profile bundle installation
  profile install FILE [--from-commit SHA] --expect-descriptor SHA
                                            Install the reviewed profile bundle
  profile verify-install FILE [--from-commit SHA] --expect-descriptor SHA
                                            Check installed receipt and contents
  profile diff ID BEFORE AFTER              Compare two exact installed versions
  profile use ID VERSION --dry-run          Preview explicit local profile selection
  profile use ID VERSION --expect-baseline SHA --expect-candidate SHA --expect-profile SHA
                                            Apply an explicitly reviewed profile pin
  profile update ID VERSION --dry-run       Preview a newer exact version of the active profile
  profile update ID VERSION --expect-baseline SHA --expect-candidate SHA --expect-profile SHA
                                            Apply an explicitly reviewed profile update
  make list | TYPE NAME [--var KEY=VALUE]   List or run local generators
                        [--journal]        Record evidence for a generated create
                        [--expect-plan SHA] Require the reviewed make output plan
  make feature --spec FILE                 Generate a scaffold from an exact feature draft
  generator list                            List available generator types
  generator create TYPE FILE --template PATH --output DIR --naming PATTERN
                         [--input KEY] [--requires PACKAGE] [--template-version VERSION] [--template-engine mason]
                         [--compatible-profile ID] [--require-platform PLATFORM] [--pre-check ID] [--post-check ID] [--dry-run]
  generator import FILE --dry-run          Preview project generator registration
  generator import FILE --expect-baseline SHA --expect-candidate SHA
                        --expect-generator SHA
  generator inspect TYPE                    Describe an effective custom generator
  generator validate TYPE                   Check the template, packages and core roles
  template list                             List effective custom generator templates
  template inspect GENERATOR                Show metadata for an exact custom template
  template validate GENERATOR               Check bounded source and declared placeholders
  template extract FEATURE [--root PARENT] Review feature Dart sources without writing
                   [--output DIR --replace NAME=LITERAL [--exclude FILE]
                    (--dry-run | --expect-plan SHA)]
  template extract SOURCE OUTPUT --replace NAME=LITERAL [--expect-plan SHA]
                                            Extract a template from selected Dart source
  template create OUTPUT --from-skills NAME --example PATH
      [--skill-version VERSION] --replace NAME=LITERAL [--expect-plan SHA]
                                            Create a template from a selected skill example
  skill list [--versions]                   Discover active skills or list managed versions
  skill add SOURCE [--versioned]            Install an exact local skill bundle
  skill sync SOURCE                         Reconcile an exact local managed version
  skill inspect NAME [VERSION] [--resources]
                                            Inspect local skill metadata and support paths
  skill validate [NAME [VERSION]]           Validate local skill manifests
  skill diff BEFORE AFTER                   Compare exact local skill copies
  rule list [--versions] | validate          List or evaluate project rules
  rule inspect ID [VERSION]                Show an effective rule or exact local version
  rule add FILE                             Install an exact local rule version
  rule explain ID                            Evaluate and explain one exact rule
  decision add FILE | list                  Record or list architecture decisions
  decision inspect ID [--verify-links]     Read a decision and optional local link evidence
  decision search QUERY                    Find recorded decisions and their status
  validate [--fast | --deep] [--changed-only]  Evaluate rules and report evidence gaps
  security secrets [--path PATH]            Scan local project files for known secret shapes
  workflow validate | run FILE              Check or run allowlisted read-only steps
  feature import FILE | list | pending      Store and inspect local feature requirements
  feature inspect SCOPE NAME                Read the recorded feature specification
  feature edit SCOPE NAME FILE --dry-run    Preview changes to a selected feature specification
  feature edit SCOPE NAME FILE --expect-baseline SHA --expect-candidate SHA
                                            Apply a reviewed feature specification
  feature spec validate FILE | SCOPE NAME  Check a draft or stored specification schema
  feature spec migrate FILE OUTPUT [--to VERSION]
                                            Create a versioned migration candidate
  feature plan SCOPE NAME [--max-bytes N]   Plan work from the specification and linked ADRs
  feature export SCOPE NAME [--max-bytes N] Build a portable implementation handoff
  feature context SCOPE NAME [--max-bytes N] Read bounded context from an exact feature record
  feature prompt SCOPE NAME [--max-bytes N] Build an offline implementation prompt
  feature resume SCOPE NAME [--expect-source SHA] [--max-bytes N] Refresh local feature context
                 [--include-decisions]      Include accepted ADRs linked to the feature
  core discover | validate                  Resolve contracts in configured local roots
  architecture discover                     Report observed architecture evidence
  inspect project | symbol NAME_OR_ID | class NAME_OR_ID
                                           Inspect configured resolved project evidence
  inspect symbol NAME_OR_ID --snapshot ID | class NAME_OR_ID --snapshot ID
                                           Inspect declarations from a captured graph
  inspect file PROJECT_RELATIVE_PATH [--snapshot ID]
                                           Inspect an exact resolved file
  inspect feature NAME_OR_SCOPE/NAME       Query compact recorded feature evidence
  index [--changed-only | --snapshot ID [--include-git]] | inspect ID | diff ID [--changed-only | --committed]
  index --rebuild [--snapshot ID [--source-baseline BASE]]
                                           Rebuild configured resolved index evidence
  index refresh BASE [--snapshot ID] | inspect-refresh ID
                                           Fingerprint Dart sources and compare saved baselines
  index plan-resolved-refresh REFRESH_ID GRAPH_ID | REFRESH_ID --resolved-base ID
                                           Plan scoped reanalysis from saved evidence
  index reanalyze REFRESH_ID (GRAPH_ID | --resolved-base ID) [--preview-graph | --snapshot ID]
                                           Analyze affected sources and preview or save their graph
  index inspect-resolved-refresh ID [--check-baseline BASE | --check-analyzer-inputs]
                                           Read a saved graph and optionally compare evidence
  core find SYMBOL                          Find contracts by exact symbol name
  core inspect NAME_OR_ID                   Inspect public signatures, imports and role matches
  core usage NAME_OR_ID                     Locate resolved references in configured roots
  core index ID [--include-graph]            Save a core snapshot with optional graph evidence
  core snapshots | diff OLD NEW [--include-graph]
                                           List and compare immutable core snapshots
  core graph [--snapshot ID [--check-current] [--check-analyzer-inputs]]
                                           Inspect live or captured scoped library dependencies
  graph --all | --cycles                    Inspect scoped dependency graph or cycles
  impact SYMBOL | --git-diff [--base SHA [--base-snapshot ID]]
                           [--include-declarations]
                                           Report potential direct and indirect dependents
  changes                                   Inspect staged, unstaged and untracked files
  transaction list | inspect ID             Inspect recorded create evidence
  transaction plan-recovery ID              Review interrupted create evidence
  transaction recovery-report               Report all incomplete create operations
  mcp serve                                 Start a scoped read-only MCP stdio server
  upgrade flutter [--mode MODE] [--to VERSION]
      [--release-archive FILE [--from VERSION] [--arch ARCH] [--archive-platform HOST]
       [--dart-archive FILE] [--guidance FILE ...] [--guidance-directory DIR]]
      [--package-listing FILE --package-from VERSION --package-to VERSION
       [--package-guidance FILE ...] | --package-intervals FILE]
      [--candidate-lockfile FILE [--package-guidance-directory DIR]]
                                            Produce a read-only upgrade plan
  upgrade fetch-archive HOST OUTPUT [--dry-run]
                                            Capture an official host release index
  upgrade fetch-dart-archive OUTPUT [--dry-run]
                                            Capture the official Dart stable inventory
  upgrade fetch-guidance SOURCE VERSION OUTPUT [--dry-run]
                                            Capture exact official release guidance
      Sources: flutter, dart, flutter-android, flutter-xcode, flutter-cocoapods,
               flutter-visual-studio, flutter-linux-desktop, package:NAME,
               pub-package:NAME, pub-archive:NAME,
               flutter-migration,
               flutter-guide:ID, flutter-supplement, flutter-breaking-index
               (use a snapshot date as VERSION for flutter-breaking-index)
  upgrade fetch-guidance-range FILE --from VERSION --to VERSION --guidance-directory DIR
      [--arch ARCH] [--platform HOST] [--dart-archive FILE] [--guidance FILE ...] [--dry-run]
                                            Capture missing expected SDK guidance
  upgrade releases FILE --from VERSION --to VERSION [--arch ARCH] [--platform HOST]
      [--dart-archive FILE] [--guidance FILE ...] [--guidance-directory DIR]
                                            Inspect a local Flutter release archive
  upgrade package-releases FILE --from VERSION --to VERSION [--guidance FILE ...]
                                            Inspect a captured pub.dev package interval
  upgrade package-locks FILE                 Compare baseline and candidate lockfiles
  upgrade fetch-package-guidance-range FILE --package-guidance-directory DIR [--dry-run]
                                            Capture guidance for observed hosted package transitions
  api import FILE [--name NAME] [--example]  Import a local API inventory or explicit JSON example
  api inspect FILE [--example]              Inspect a local API inventory or explicit JSON example
  api inspect CONTRACT --stored             Inspect a stored JSON example inventory
  api validate FILE                         Check an OpenAPI draft's operation and parameter declarations
  api validate CONTRACT --stored            Check an exact catalog record and its available provenance
  api list | operations CONTRACT            List imported contracts or operations
  api diff OLD NEW                          Compare stored contract operations
  api model CONTRACT COMPONENT NAME         Generate a typed Dart JSON model
  l10n audit SOURCE TARGET [TARGET...]      Check Flutter ARB catalog coverage
  l10n audit --adapter easy-localization-json [--check-placeholders] SOURCE TARGET [TARGET...]
                                            Check Easy Localization JSON asset coverage
  l10n add KEY FILE --dry-run                Review a new source ARB message
  l10n generate --preview --flutter-sdk DIR Preview configured Flutter localization output
  l10n generate --preview --from-transaction ID [--only-locale-file PATH] --flutter-sdk DIR
                                            Compare prior publication with staged output
  l10n generate --expect-plan SHA --from-transaction ID [--only-locale-file PATH] --flutter-sdk DIR
                                            Refresh one reviewed generated locale
  l10n generate --expect-plan SHA --flutter-sdk DIR
                                            Publish reviewed localization output to new files
  l10n inspect-refresh ID                   Inspect a locale refresh and its backup
  l10n scaffold TARGET OUTPUT --dry-run      Review missing and blank ARB translation slots
  l10n review-translation TARGET KEY FILE   Review one supplied ARB translation
  l10n apply-translation TARGET KEY FILE --expect-plan SHA
                                            Apply one reviewed missing or blank translation
  l10n missing | duplicates | validate      Check configured Flutter ARB catalogs
  l10n missing --include-inherited           Trace regional keys to script and language catalogs
  l10n missing --include-untranslated        Report likely untranslated messages by key
  l10n duplicates --include-values           Report identical ARB values by key
  l10n duplicates --adapter easy-localization-json [--include-values] FILE [FILE...]
                                            Check JSON keys and repeated values
  l10n unused --path FILE [--path FILE ...]  Find unused candidates in selected Dart files
  l10n hardcoded --path FILE [--path FILE ...]
                                            Find hardcoded Flutter string candidates
  l10n extract KEY OUTPUT --path FILE --line N --column N --dry-run
                                            Review a local ARB draft from one selected literal
  api generate KIND NAME --contract CONTRACT --operation ID
      [--loading-role ROLE] [--empty-role ROLE]  List status widgets
      [--submitting-role ROLE] [--success-role ROLE]  Form progress and success
      [--error-role ROLE]                    List or form failure widget
      [--retry-role ROLE]                    List retry button
      [--submit-role ROLE]                   Form submit button
                                            Generate a Flutter list or form
  mock generate FILE [--seed N] [--scenario success|empty|nullables|error]
  mock generate FILE --scenario boundary --bound minimum|maximum [--property NAME]
  mock generate FILE --scenario missing_optional --omit-property NAME
  mock generate CONTRACT --stored --scenario success|empty|nullables|error --operation ID --status CODE --media TYPE
  mock generate CONTRACT --stored --scenario boundary --operation ID --status CODE --media TYPE --bound minimum|maximum [--property NAME]
  mock generate CONTRACT --stored --scenario missing_optional --operation ID --status CODE --media TYPE --omit-property NAME
  mock generate SCOPE/NAME --api-binding ID --status CODE --media TYPE
                                           Add --feature SCOPE/NAME to associate a stored fixture with an active feature
  mock generate CONTRACT --stored --scenario pagination --operation ID --status CODE --media TYPE --rows N [--items-property NAME [--null-continuation]]
  preview SCOPE NAME --contract ID --operation ID --status CODE [--seed N]
  preview SCOPE NAME --kind form --contract ID --operation ID
  preview SCOPE NAME --api-binding ID --status CODE [--seed N]
  preview SCOPE NAME --kind form --api-binding ID
                                            Add --feature-presentation to use recorded list display fields
  mock generate CONTRACT --stored --scenario error --operation ID --status CODE --media TYPE
                                            Generate a local synthetic JSON fixture

Options
  --project PATH                            Use this project root
  --json                                    Write one JSON result to stdout
  --quiet                                   Suppress successful human command output
  --verbose                                 Write operation diagnostics to stderr
  --no-color                                Disable ANSI error coloring
  --dry-run                                 Preview a supported write
  --non-interactive                         Use command arguments and defaults
  --no-ai                                   Use deterministic operations only
  --offline                                 Use local resources only
  --ai-required                             Require an AI provider
  --version                                 Print the DevKit version
  --help                                    Show command usage
''';

final _globalFlags = {
  'help',
  'version',
  'json',
  'quiet',
  'verbose',
  'no-color',
  'dry-run',
  'non-interactive',
  'no-ai',
  'offline',
  'ai-required',
};

final class DevKitCli {
  DevKitCli({
    required this.stdout,
    required this.stderr,
    this.input,
    this.terminalInput = false,
    this.terminalError = false,
    this.terminalErrorAnsi = false,
  });

  final StringSink stdout;
  final StringSink stderr;
  final Stream<List<int>>? input;
  final bool terminalInput;
  final bool terminalError;
  final bool terminalErrorAnsi;

  Future<int> run(List<String> arguments) async {
    final flags = arguments.takeWhile((argument) => argument != '--');
    final json = flags.contains('--json');
    final color =
        terminalErrorAnsi &&
        !flags.contains('--no-color') &&
        !Platform.environment.containsKey('NO_COLOR');
    final operationId =
        '${pid.toRadixString(36)}-${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';
    var verbose = false;
    var quiet = false;
    void finishTrace(int code) {
      if (verbose) {
        stderr.writeln('Operation $operationId finished with exit code $code.');
      }
    }

    int finish(_Result result) {
      finishTrace(result.code);
      return _write(result, json, operationId, quiet: quiet, color: color);
    }

    late final _Result result;
    try {
      final invocation = _parse(arguments);
      final options = invocation.options;
      verbose = options.flag('verbose');
      quiet =
          options.flag('quiet') &&
          !options.flag('help') &&
          !options.flag('version');
      if (verbose) stderr.writeln('Operation $operationId started.');
      if (invocation.command.firstOrNull == 'mcp' &&
          !options.flag('help') &&
          !options.flag('version')) {
        await _serveMcp(invocation);
        finishTrace(0);
        return 0;
      }
      Timer? progress;
      final command = invocation.command.firstOrNull;
      if (terminalError &&
          !json &&
          !quiet &&
          !options.flag('non-interactive') &&
          !options.flag('help') &&
          !options.flag('version') &&
          command != null &&
          command != 'init') {
        void reportActivity() {
          stderr.writeln('Operation $operationId is still running.');
        }

        progress = Timer(const Duration(seconds: 1), () {
          reportActivity();
          progress = Timer.periodic(
            const Duration(seconds: 15),
            (_) => reportActivity(),
          );
        });
      }
      try {
        result = await _dispatch(invocation);
      } finally {
        progress?.cancel();
      }
    } on YamlException {
      return finish(_Result.error(2, 'invalid_yaml', 'Invalid YAML syntax.'));
    } on FormatException catch (error) {
      return finish(_Result.error(2, 'invalid_input', error.message));
    } on WriteFailure catch (error) {
      return finish(
        _Result.error(
          error.created.isEmpty ? 6 : 4,
          'write_failed',
          'Could not finish writing ${error.path}.',
          {
            'created': error.created,
            'path': error.path,
            'reason': error.reason,
            if (error.transactionId != null)
              'transaction_id': error.transactionId,
          },
        ),
      );
    } on FileSystemException catch (error) {
      return finish(_Result.error(6, 'filesystem_error', error.message));
    } on ProcessException catch (error) {
      return finish(_Result.error(6, 'process_error', error.message));
    }
    return finish(result);
  }

  Future<void> _serveMcp(_Invocation invocation) async {
    _requireCount(invocation.command, 2, 'mcp serve');
    if (invocation.command[1] != 'serve' ||
        invocation.options.flag('json') ||
        invocation.options.flag('dry-run') ||
        invocation.options.flag('ai-required')) {
      throw const FormatException('Usage: devkit [--project PATH] mcp serve');
    }
    final stream = input;
    if (stream == null) {
      throw const FormatException('MCP requires a standard input stream.');
    }
    final project = Project.find(path: invocation.options.option('project'));
    final handoffs = HandoffService(project);
    const emptySchema = {
      'type': 'object',
      'properties': <String, Object?>{},
      'additionalProperties': false,
    };
    const featureSchema = {
      'type': 'object',
      'properties': {
        'scope': {'type': 'string'},
        'name': {'type': 'string'},
      },
      'required': ['scope', 'name'],
      'additionalProperties': false,
    };
    final server = McpServer(
      tools: const [
        {
          'name': 'inspect_project',
          'description': 'Read DevKit configuration presence and profile for the selected project.',
          'inputSchema': emptySchema,
        },
        {
          'name': 'get_feature_spec',
          'description': 'Read portable requirements for one recorded feature.',
          'inputSchema': featureSchema,
        },
        {
          'name': 'get_pending_tasks',
          'description': 'Read recorded pending enhancements for one feature.',
          'inputSchema': featureSchema,
        },
      ],
      call: (name, arguments) async {
        final config = project.config(required: false);
        if (name == 'inspect_project') {
          return {
            'initialized': config.isNotEmpty,
            'profile': config['profile'],
            'schema_version': config['schema_version'],
          };
        }
        final pack = handoffs.build(
          arguments['scope'] as String,
          arguments['name'] as String,
        );
        final feature = pack['feature'] as Map<String, Object?>;
        if (name == 'get_feature_spec') return {'feature': feature};
        return {'enhancements': feature['pending_enhancements']};
      },
    );
    await server.serve(stream, stdout);
  }

  Future<_Result> _dispatch(_Invocation invocation) async {
    final options = invocation.options;
    final command = invocation.command;
    if (options.flag('version')) {
      if (command.isNotEmpty) {
        throw const FormatException('--version does not take a command.');
      }
      return _Result.ok({'version': version}, version);
    }
    if (command.isEmpty || options.flag('help')) {
      return _Result.ok({'usage': _usage}, _usage.trimRight());
    }
    final project = Project.find(path: options.option('project'));
    final verb = command.first;
    if (options.flag('ai-required')) {
      return _Result.error(5, 'ai_unavailable', 'No AI provider is available.');
    }
    if (options.flag('dry-run') &&
        !(verb == 'init' ||
            verb == 'preview' ||
            verb == 'make' && command.length > 2 ||
            verb == 'generator' &&
                const {
                  'create',
                  'import',
                }.contains(command.elementAtOrNull(1)) ||
            verb == 'template' &&
                const {
                  'extract',
                  'create',
                }.contains(command.elementAtOrNull(1)) ||
            verb == 'skill' &&
                const {'add', 'sync'}.contains(command.elementAtOrNull(1)) ||
            verb == 'rule' && command.elementAtOrNull(1) == 'add' ||
            verb == 'api' &&
                command.length > 1 &&
                ['import', 'generate', 'model'].contains(command[1]) ||
            verb == 'feature' &&
                (command.elementAtOrNull(1) == 'import' ||
                    command.elementAtOrNull(1) == 'edit' ||
                    (command.elementAtOrNull(1) == 'spec' &&
                        command.elementAtOrNull(2) == 'migrate')) ||
            verb == 'decision' && command.length > 1 && command[1] == 'add' ||
            verb == 'l10n' &&
                const {
                  'add',
                  'apply-translation',
                  'extract',
                  'scaffold',
                }.contains(command.elementAtOrNull(1)) ||
            verb == 'core' && command.length > 1 && command[1] == 'index' ||
            verb == 'index' &&
                command.elementAtOrNull(1) == '--snapshot' &&
                (command.length == 3 ||
                    command.length == 4 && command[3] == '--include-git') ||
            verb == 'index' &&
                (command.length == 4 ||
                    command.length == 6 && command[4] == '--source-baseline') &&
                command[1] == '--rebuild' &&
                command[2] == '--snapshot' ||
            verb == 'index' &&
                command.length == 5 &&
                command[1] == 'refresh' &&
                command[3] == '--snapshot' ||
            verb == 'index' &&
                command.length == 6 &&
                command[1] == 'reanalyze' &&
                command[4] == '--snapshot' ||
            verb == 'index' &&
                command.length == 7 &&
                command[1] == 'reanalyze' &&
                command[3] == '--resolved-base' &&
                command[5] == '--snapshot' ||
            verb == 'config' && command.elementAtOrNull(1) == 'edit' ||
            verb == 'upgrade' &&
                const {
                  'fetch-archive',
                  'fetch-dart-archive',
                  'fetch-guidance',
                  'fetch-guidance-range',
                  'fetch-package-guidance-range',
                }.contains(command.elementAtOrNull(1)) ||
            verb == 'profile' &&
                const {
                  'create',
                  'import',
                  'export',
                  'export-bundle',
                  'scaffold',
                  'install',
                  'use',
                  'update',
                }.contains(command.elementAtOrNull(1)))) {
      throw const FormatException(
        '--dry-run requires a supported write command.',
      );
    }

    switch (verb) {
      case 'init':
        return _init(project, command.skip(1).toList(), options);
      case 'doctor':
        _requireCount(command, 1, 'doctor');
        return _doctor(project);
      case 'status':
        _requireCount(command, 1, 'status');
        final config = project.config(required: false);
        return _Result.ok({
          'project': project.path,
          'initialized': config.isNotEmpty,
          'profile': config['profile'],
        });
      case 'ai':
        _requireCount(command, 2, 'ai status');
        if (command[1] != 'status') {
          throw const FormatException('Usage: devkit ai status');
        }
        return _Result.ok({
          'schema_version': AiAdapterReport.schemaVersion,
          'mode': options.flag('no-ai') ? 'no_ai' : 'auto',
          'offline': options.flag('offline'),
          'adapters': const <Object?>[],
        });
      case 'profile':
        return _profile(
          project,
          command.skip(1).toList(),
          options.flag('dry-run'),
        );
      case 'make':
        return _make(
          project,
          command.skip(1).toList(),
          options.flag('dry-run'),
        );
      case 'generator':
        if (command.elementAtOrNull(1) == 'import') {
          return _importGenerator(
            project,
            command.skip(2),
            options.flag('dry-run'),
          );
        }
        if (command.elementAtOrNull(1) == 'create') {
          final args =
              (ArgParser()
                    ..addOption('template', mandatory: true)
                    ..addOption('template-version')
                    ..addOption('template-engine', allowed: ['mason'])
                    ..addMultiOption('compatible-profile', splitCommas: false)
                    ..addMultiOption('require-platform', splitCommas: false)
                    ..addMultiOption('pre-check', splitCommas: false)
                    ..addMultiOption('post-check', splitCommas: false)
                    ..addOption('output', mandatory: true)
                    ..addOption('naming', mandatory: true)
                    ..addMultiOption('input', splitCommas: false)
                    ..addMultiOption('requires', splitCommas: false))
                  .parse(command.skip(2));
          _requireCount(
            args.rest,
            2,
            'generator create TYPE FILE --template PATH --output DIR --naming PATTERN',
          );
          for (final field in ['template', 'output', 'naming']) {
            if (!args.wasParsed(field)) {
              throw FormatException('generator create requires --$field.');
            }
          }
          final config = _effectiveConfig(project);
          final files = GenerationService(project.root, config).createGenerator(
            args.rest.first,
            args.rest.last,
            template: args.option('template')!,
            templateVersion: args.option('template-version'),
            templateEngine: args.option('template-engine'),
            compatibleProfiles: args.multiOption('compatible-profile'),
            requiredPlatforms: args.multiOption('require-platform'),
            preChecks: args.multiOption('pre-check'),
            postChecks: args.multiOption('post-check'),
            output: args.option('output')!,
            naming: args.option('naming')!,
            inputs: args.multiOption('input'),
            dependencies: args.multiOption('requires'),
          );
          return _apply(project, config, files, options.flag('dry-run'));
        }
        if (command case ['generator', 'list']) return _generatorList(project);
        if (command case ['generator', 'inspect' || 'validate', final type]) {
          return _inspectGenerator(
            project,
            type,
            validate: command[1] == 'validate',
          );
        }
        throw const FormatException(
          'Usage: devkit generator list | create TYPE FILE [options] | import FILE | inspect TYPE | validate TYPE',
        );
      case 'template':
        return _template(
          project,
          command.skip(1).toList(),
          options.flag('dry-run'),
        );
      case 'skill':
        const syntax =
            'skill list [--versions] | add SOURCE [--versioned] | sync SOURCE | inspect NAME [VERSION] [--resources] | validate [NAME [VERSION]] | diff BEFORE AFTER';
        late final config = _effectiveConfig(project);
        late final guidance = GuidanceService(project.root, config);
        switch (command.elementAtOrNull(1)) {
          case 'list':
            final local = (ArgParser()..addFlag('versions', negatable: false))
                .parse(command.skip(2).toList());
            _requireCount(local.rest, 0, 'skill list [--versions]');
            if (!local.flag('versions')) {
              return _Result.ok({'skills': guidance.listSkills()});
            }
            final inventory = await guidance.listManagedSkills();
            return inventory['status'] == 'partial'
                ? _Result.error(
                    4,
                    'partial',
                    'Some managed skill records could not be listed.',
                    inventory,
                  )
                : _Result.ok(inventory);
          case 'add' || 'sync':
            final synchronize = command[1] == 'sync';
            final parser = ArgParser();
            if (!synchronize) parser.addFlag('versioned', negatable: false);
            final local = parser.parse(command.skip(2).toList());
            _requireCount(
              local.rest,
              1,
              synchronize
                  ? 'skill sync SOURCE'
                  : 'skill add SOURCE [--versioned]',
            );
            final plan = await guidance.planSkillInstall(
              local.rest.single,
              versioned: !synchronize && local.flag('versioned'),
              synchronize: synchronize,
            );
            final changes = CreateFiles(
              project,
              protectedPaths: _protectedPaths(config),
            );
            final dryRun = options.flag('dry-run');
            final files = plan.unchanged
                ? const <String>[]
                : dryRun
                ? changes.preflight(plan.files.keys, publishLast: plan.manifest)
                : changes.applyBytes(plan.files, publishLast: plan.manifest);
            return _Result.ok({
              'skill': plan.name,
              'manifest': plan.manifest,
              if (plan.version != null) 'version': plan.version,
              'discoverable': plan.discoverable,
              'dry_run': dryRun,
              'files': files,
              if (synchronize)
                'outcome': plan.unchanged
                    ? 'unchanged'
                    : dryRun
                    ? 'planned'
                    : 'installed',
            });
          case 'inspect':
            final local = (ArgParser()..addFlag('resources', negatable: false))
                .parse(command.skip(2).toList());
            if (local.rest.isEmpty || local.rest.length > 2) {
              throw const FormatException(
                'Usage: devkit skill inspect NAME [VERSION] [--resources]',
              );
            }
            final name = local.rest.first;
            final version = local.rest.elementAtOrNull(1);
            if (!local.flag('resources')) {
              return _Result.ok({
                'skill': guidance.inspectSkill(name, version: version),
              });
            }
            final skill = await guidance.inspectSkillResources(
              name,
              version: version,
            );
            final data = {'skill': skill};
            final resources = skill['resources'] as Map;
            if (resources['status'] == 'partial') {
              return _Result.error(
                4,
                'partial',
                'Some skill resources could not be inventoried.',
                data,
              );
            }
            return _Result.ok(data);
          case 'diff':
            _requireCount(command, 4, 'skill diff BEFORE AFTER');
            final scoped = GuidanceService(project.root, const {});
            final diff = await scoped.diffSkills(command[2], command[3]);
            return diff['status'] == 'partial'
                ? _Result.error(
                    4,
                    'partial',
                    'Some skill changes could not be compared.',
                    diff,
                  )
                : _Result.ok(diff);
          case 'validate':
            if (command.length > 4) {
              throw const FormatException(
                'Usage: devkit skill validate [NAME [VERSION]]',
              );
            }
            return _Result.ok({
              'valid': true,
              'skills': guidance.validateSkills(
                command.elementAtOrNull(2),
                command.elementAtOrNull(3),
              ),
            });
          default:
            throw const FormatException('Usage: devkit $syntax');
        }
      case 'rule':
        late final ruleConfig = _effectiveConfig(project);
        late final guidance = GuidanceService(project.root, ruleConfig);
        Map<String, Object?> withProvenance(Map<String, Object?> rule) => {
          ...rule,
          ...RuleCatalog.activeProvenance(ruleConfig, rule['id'] as String),
        };
        switch (command.elementAtOrNull(1)) {
          case 'add':
            _requireCount(command, 3, 'rule add FILE');
            // A catalog install can supply an already-selected missing version.
            final config = project.config()..remove('rule_versions');
            return _apply(
              project,
              ProfileCatalog(project).effectiveConfig(config),
              RuleCatalog(project).add(command[2]),
              options.flag('dry-run'),
            );
          case 'list':
            final local = (ArgParser()..addFlag('versions', negatable: false))
                .parse(command.skip(2).toList());
            _requireCount(local.rest, 0, 'rule list [--versions]');
            if (local.flag('versions')) {
              final inventory = await RuleCatalog(project).listVersions();
              return inventory['status'] == 'partial'
                  ? _Result.error(
                      4,
                      'partial',
                      'Some managed rule evidence is unavailable.',
                      inventory,
                    )
                  : _Result.ok(inventory);
            }
            return _Result.ok({
              'rules': [
                for (final rule in guidance.listRules()) withProvenance(rule),
              ],
            });
          case 'inspect':
            if (command.length == 4) {
              return _Result.ok(
                RuleCatalog(project).inspect(command[2], command[3]),
              );
            }
            _requireCount(command, 3, 'rule inspect ID [VERSION]');
            return _Result.ok({
              'rule': withProvenance(guidance.inspectRule(command[2])),
            });
          case 'explain':
            _requireCount(command, 3, 'rule explain ID');
            final explanation = guidance.explainRule(command[2]);
            final rule = withProvenance(
              explanation['rule'] as Map<String, Object?>,
            );
            final report = {...explanation, 'rule': rule};
            if (rule['severity'] != 'error') return _Result.ok(report);
            return switch (report['evaluation']) {
              'failed' => _Result.error(
                3,
                'validation_failed',
                'The selected rule failed.',
                report,
              ),
              'pending' => _Result.error(
                4,
                'partial',
                'The selected rule requires additional evidence.',
                report,
              ),
              _ => _Result.ok(report),
            };
          case 'validate':
            _requireCount(command, 2, 'rule validate');
            return _validate(project, ['--fast']);
          default:
            throw const FormatException(
              'Usage: devkit rule add FILE | list [--versions] | inspect ID [VERSION] | explain ID | validate',
            );
        }
      case 'validate':
        return _validate(project, command.skip(1).toList());
      case 'decision':
        return _decision(project, command, options.flag('dry-run'));
      case 'security':
        return _security(project, command.skip(1).toList());
      case 'l10n':
        return _localization(
          project,
          command.skip(1).toList(),
          options.flag('dry-run'),
        );
      case 'workflow':
        return _workflow(project, command.skip(1).toList());
      case 'core':
        return _core(
          project,
          command.skip(1).toList(),
          options.flag('dry-run'),
        );
      case 'architecture':
        _requireCount(command, 2, 'architecture discover');
        if (command[1] != 'discover') {
          throw const FormatException('Usage: devkit architecture discover');
        }
        final report = await ArchitectureService(project).discover();
        if ((report['findings'] as List).any(
          (finding) => finding['severity'] != 'info',
        )) {
          return _Result.error(
            4,
            'partial',
            'Some architecture evidence needs review.',
            report,
          );
        }
        return _Result.ok(report);
      case 'index':
        return _index(
          project,
          command.skip(1).toList(),
          options.flag('dry-run'),
        );
      case 'inspect':
        return _inspect(project, command.skip(1).toList());
      case 'graph':
        _requireCount(command, 2, 'graph --all | --cycles');
        if (!const {'--all', '--cycles'}.contains(command[1])) {
          throw const FormatException('Usage: devkit graph --all | --cycles');
        }
        return _dependencyGraph(project, cyclesOnly: command[1] == '--cycles');
      case 'impact':
        const syntax =
            'impact SYMBOL | --git-diff [--base SHA [--base-snapshot ID]] '
            '[--include-declarations]';
        if (command.elementAtOrNull(1) == '--git-diff') {
          final local =
              (ArgParser()
                    ..addOption('base')
                    ..addOption('base-snapshot')
                    ..addFlag('include-declarations', negatable: false))
                  .parse(command.skip(2).toList());
          _requireCount(local.rest, 0, syntax);
          final base = local.option('base');
          final baseSnapshot = local.option('base-snapshot');
          if (base == null && baseSnapshot != null) {
            throw const FormatException('--base-snapshot requires --base.');
          }
          return _impactGitDiff(
            project,
            base: base,
            baseSnapshot: baseSnapshot,
            includeDeclarations: local.flag('include-declarations'),
          );
        }
        _requireCount(command, 2, syntax);
        if (command[1].startsWith('-')) {
          throw const FormatException('Usage: devkit $syntax');
        }
        return _impact(project, command[1]);
      case 'changes':
        _requireCount(command, 1, 'changes');
        final data = await MaintenanceService(project).changes();
        if (data['status'] != 'available') {
          return _Result.error(
            5,
            'unavailable',
            'Git change evidence is unavailable.',
            data,
          );
        }
        return _Result.ok(data);
      case 'transaction':
        final journal = CreateJournal(project);
        switch (command.elementAtOrNull(1)) {
          case 'list':
            _requireCount(command, 2, 'transaction list');
            return _Result.ok({'transactions': journal.list()});
          case 'inspect':
            _requireCount(command, 3, 'transaction inspect ID');
            return _Result.ok(journal.inspect(command[2]));
          case 'plan-recovery':
          case 'recovery-report':
            final report = command[1] == 'recovery-report';
            _requireCount(
              command,
              report ? 2 : 3,
              report
                  ? 'transaction recovery-report'
                  : 'transaction plan-recovery ID',
            );
            final config = ProfileCatalog(project)
                .effectiveConfig(project.config(required: false));
            final protections = _protectedPaths(config);
            if (!report) {
              return _Result.ok(
                journal.planRecovery(command[2], protectedPaths: protections),
              );
            }
            final evidence = journal.recoveryReport(
              protectedPaths: protections,
            );
            return evidence['status'] == 'passed'
                ? _Result.ok(evidence)
                : _Result.error(
                    4,
                    'partial',
                    'Review incomplete create transactions before recovery.',
                    evidence,
                  );
          default:
            throw const FormatException(
              'Usage: devkit transaction list | inspect ID | plan-recovery ID | recovery-report',
            );
        }
      case 'upgrade':
        return _upgrade(
          project,
          command.skip(1).toList(),
          offline: options.flag('offline'),
          dryRun: options.flag('dry-run'),
        );
      case 'feature':
        return _feature(
          project,
          command.skip(1).toList(),
          options.flag('dry-run'),
        );
      case 'api':
        return _api(project, command.skip(1).toList(), options.flag('dry-run'));
      case 'mock':
        return _mock(project, command);
      case 'preview':
        return _preview(
          project,
          command.skip(1).toList(),
          options.flag('dry-run'),
        );
      case 'config':
        if (command case ['config', 'validate', ...final configArguments]) {
          final local = (ArgParser()..addOption('file')).parse(configArguments);
          _requireCount(local.rest, 0, 'config validate [--file PATH]');
          final file = local.option('file');
          if (file == null) {
            return _validateConfiguration(project, _effectiveConfig(project));
          }
          final candidate = _checkedCandidateConfiguration(
            project,
            project.configCandidate(file),
          );
          return _Result.ok({
            ..._configurationEvidence(candidate),
            'source': 'candidate',
          });
        }
        if (command case ['config', 'edit', ...final configArguments]) {
          const syntax =
              'config edit --from PATH (--dry-run | --expect-baseline SHA --expect-candidate SHA)';
          final local =
              (ArgParser()
                    ..addOption('from')
                    ..addOption('expect-baseline')
                    ..addOption('expect-candidate'))
                  .parse(configArguments);
          _requireCount(local.rest, 0, syntax);
          final source = local.option('from');
          if (source == null) {
            throw const FormatException('Usage: devkit $syntax');
          }
          return _editConfiguration(
            project,
            source,
            dryRun: options.flag('dry-run'),
            expectedBaseline: local.option('expect-baseline'),
            expectedCandidate: local.option('expect-candidate'),
          );
        }
        if (command case ['config', 'show']) {
          return _Result.ok({
            'project': project.path,
            'config': redactConfigurationForDisplay(_effectiveConfig(project)),
          });
        }
        throw const FormatException(
          'Usage: devkit config show | validate [--file PATH] | edit --from PATH (--dry-run | --expect-baseline SHA --expect-candidate SHA)',
        );
      default:
        throw FormatException('Unknown command: $verb');
    }
  }

  Map<String, dynamic> _effectiveConfig(Project project) =>
      ProfileCatalog(project).effectiveConfig(project.config());

  Future<_Result> _inspect(Project project, List<String> arguments) async {
    if (arguments case ['feature', final query]) {
      final feature = await FeatureService(project).lookup(query);
      return _inspectionResult(feature, feature: true);
    }
    if (arguments case ['file', final path, ...final options]) {
      ProjectInspection.validateFilePath(path);
      final report = switch (options) {
        [] => ProjectInspection.file(await _readScopedDiscovery(project), path),
        ['--snapshot', final id] => CoreSnapshots(project).file(id, path),
        _ => throw const FormatException(
          'Usage: devkit inspect file PROJECT_RELATIVE_PATH [--snapshot ID]',
        ),
      };
      return _inspectionResult(report);
    }
    if (arguments
        case ['symbol' || 'class', final query, '--snapshot', final id]
        when query.trim().isNotEmpty) {
      return _inspectionResult(
        CoreSnapshots(
          project,
        ).lookup(id, query, kind: arguments.first == 'class' ? 'class' : null),
      );
    }
    final query = switch (arguments) {
      ['project'] => null,
      ['symbol' || 'class', final query] when query.trim().isNotEmpty => query,
      _ => throw const FormatException(
        'Usage: devkit inspect project | symbol NAME_OR_ID [--snapshot ID] | class NAME_OR_ID [--snapshot ID] | file PROJECT_RELATIVE_PATH [--snapshot ID] | feature NAME_OR_SCOPE/NAME',
      ),
    };
    final discovery = await _readScopedDiscovery(project);
    final report = query == null
        ? ProjectInspection.summarize(discovery)
        : ProjectInspection.lookup(
            discovery,
            query,
            kind: arguments.first == 'class' ? 'class' : null,
          );
    return _inspectionResult(report);
  }

  Future<Map<String, Object?>?> _readScopedDiscovery(
    Project project, {
    String? usageQuery,
  }) async {
    try {
      final service = InfrastructureService(project, _effectiveConfig(project));
      return usageQuery == null
          ? await service.discover()
          : await service.discoverUsage(usageQuery);
    } on FormatException {
      return null;
    } on FileSystemException {
      return null;
    }
  }

  _Result _inspectionResult(
    Map<String, Object?> report, {
    bool feature = false,
  }) => switch (report['status']) {
    'available' || 'resolved' => _Result.ok(report),
    'missing' => _Result.error(
      5,
      'unavailable',
      feature
          ? 'Feature was not found in the recorded catalog.'
          : report.containsKey('path')
          ? 'The file is absent from the scoped resolved inventory.'
          : report.containsKey('snapshot')
          ? 'Declaration was not found in the captured scope.'
          : 'Declaration was not found in the configured scope.',
      report,
    ),
    'ambiguous' => _Result.error(
      4,
      'partial',
      feature
          ? 'Select a scoped feature identity.'
          : 'Select a qualified declaration identity.',
      report,
    ),
    _ => _Result.error(
      4,
      'partial',
      'Some project evidence is unavailable.',
      report,
    ),
  };

  Future<_Result> _index(
    Project project,
    List<String> arguments,
    bool dryRun,
  ) async {
    late final fingerprints = SourceFingerprints(project);
    late final snapshots = SourceSnapshots(project);
    switch (arguments) {
      case []:
        return _indexResult(await fingerprints.initial(_indexRoots(project)));
      case ['--rebuild']:
        final discovery = await _readScopedDiscovery(project);
        return _indexResult({
          ...ProjectInspection.summarize(discovery),
          'mode': 'resolved_rebuild',
        }, partialMessage: 'Some resolved index evidence is unavailable.');
      case ['--rebuild', '--snapshot', final id]:
        return _captureResolvedSnapshot(
          project,
          id,
          dryRun,
          includeGraph: true,
          rebuild: true,
        );
      case [
        '--rebuild',
        '--snapshot',
        final id,
        '--source-baseline',
        final base,
      ]:
        return _captureBoundResolvedGraph(project, id, base, dryRun);
      case ['--changed-only']:
        final changes = await MaintenanceService(project).validationChanges();
        return _indexResult(
          fingerprints.changed(changes, _indexRoots(project)),
        );
      case ['--snapshot', final id] ||
          ['--snapshot', final id, '--include-git']:
        final maintenance = arguments.length == 3
            ? MaintenanceService(project)
            : null;
        final before = await maintenance?.graphRevision();
        final config = _effectiveConfig(project);
        final roots = stringList(
          config['infrastructure_roots'],
          'infrastructure_roots',
        );
        final inventory = await fingerprints.initial(roots);
        final git = capturedGitProvenance(
          before,
          await maintenance?.graphRevision(),
        );
        final result = await _apply(
          project,
          config,
          snapshots.create(id, inventory, git: git),
          dryRun,
        );
        return _indexResult({
          ...result.data,
          'snapshot': id,
          'inventory': inventory,
          if (git != null) 'git': git,
        }, status: inventory['status']);
      case ['inspect', final id]:
        return _indexResult(snapshots.inspect(id));
      case ['inspect-refresh', final id]:
        return _indexResult(snapshots.inspectRefresh(id));
      case ['plan-resolved-refresh', final refresh, final graph]:
        return _indexResult(
          ResolvedRefreshPlan.build(project, refresh, graph),
          partialMessage: 'The resolved refresh plan needs broader evidence.',
        );
      case [
        'plan-resolved-refresh',
        final refresh,
        '--resolved-base',
        final id,
      ]:
        return _indexResult(
          ResolvedRefreshPlan.build(
            project,
            refresh,
            id,
            useResolvedBase: true,
          ),
          partialMessage: 'The resolved refresh plan needs broader evidence.',
        );
      case ['inspect-resolved-refresh', final id]:
        return _indexResult(ResolvedGraphSnapshots(project).inspect(id));
      case ['inspect-resolved-refresh', final id, '--check-analyzer-inputs']:
        final graph = ResolvedGraphSnapshots(project).inspect(id);
        final comparison = AnalyzerInputs(project)
            .compareCaptured(graph['analyzer_inputs'] as Map<String, Object?>?);
        return _indexResult(
          {...graph, 'analyzer_input_comparison': comparison},
          status: comparison['status'] == 'matching' ? 'available' : 'partial',
          partialMessage:
              'Matching captured analyzer input evidence is unavailable.',
        );
      case [
        'inspect-resolved-refresh',
        final id,
        '--check-baseline',
        final base,
      ]:
        return _indexResult(
          ResolvedGraphSnapshots(project).compareBaseline(id, base),
          partialMessage:
              'The saved graph and candidate baseline need matching evidence.',
        );
      case ['reanalyze', final refresh, final graph, '--snapshot', final id] ||
          [
            'reanalyze',
            final refresh,
            '--resolved-base',
            final graph,
            '--snapshot',
            final id,
          ]:
        return _saveResolvedRefresh(
          project,
          refresh,
          graph,
          id,
          dryRun,
          useResolvedBase: arguments.length == 6,
        );
      case ['reanalyze', final refresh, final graph] ||
          ['reanalyze', final refresh, final graph, '--preview-graph'] ||
          ['reanalyze', final refresh, '--resolved-base', final graph] ||
          [
            'reanalyze',
            final refresh,
            '--resolved-base',
            final graph,
            '--preview-graph',
          ]:
        return _indexResult(
          await ResolvedRefreshPlan.reanalyze(
            project,
            refresh,
            graph,
            () => _effectiveConfig(project),
            previewGraph: arguments.last == '--preview-graph',
            useResolvedBase: arguments[2] == '--resolved-base',
          ),
          partialMessage: 'Some scoped reanalysis evidence is unavailable.',
        );
      case ['diff', final id]:
        final baseline = snapshots.inspect(id);
        final inventory = await fingerprints.initial(_indexRoots(project));
        return _indexResult(SourceSnapshots.compare(baseline, inventory));
      case ['diff', final id, '--changed-only']:
        final baseline = snapshots.inspect(id);
        final changes = await MaintenanceService(project).validationChanges();
        final current = fingerprints.changed(changes, _indexRoots(project));
        return _indexResult(
          SourceSnapshots.compare(baseline, current, gitCandidates: true),
        );
      case ['diff', final id, '--committed'] ||
          ['refresh', final id] ||
          ['refresh', final id, '--snapshot', _]:
        final baseline = snapshots.inspect(id);
        final roots = _indexRoots(project);
        final maintenance = MaintenanceService(project);
        final snapshot = baseline['snapshot'] as Map<String, Object?>;
        final git = snapshot['git'] as Map<String, Object?>?;
        final changes = git?['status'] == 'clean'
            ? await maintenance.committedChanges(git!['head'] as String)
            : GitChangeSet.unavailable(
                source: 'git_commit_range',
                reason: 'The source baseline needs clean Git provenance.',
              );
        final current = fingerprints.changed(changes, roots);
        if (changes.status != 'unavailable') {
          final currentGit = await maintenance.graphRevision();
          current['current_git'] = {
            'status': currentGit.status,
            if (currentGit.head != null) 'head': currentGit.head,
          };
          if (currentGit.status != 'clean' || currentGit.head != changes.head) {
            current['status'] = 'partial';
          }
        }
        if (arguments.first == 'refresh') {
          final preview = SourceSnapshots.previewRefresh(baseline, current);
          if (arguments.length == 4 && preview['status'] == 'available') {
            final config = _effectiveConfig(project);
            final observed = await maintenance.graphRevision();
            if (observed.status != 'clean' || observed.head != changes.head) {
              return _indexResult(
                {
                  ...preview,
                  'status': 'partial',
                  'blocked_reasons': ['current_git_changed'],
                  'proposed_paths': [],
                },
                partialMessage:
                    'Git changed before the refresh could be saved.',
              );
            }
            final refresh = arguments[3];
            final result = await _apply(
              project,
              config,
              snapshots.createRefresh(refresh, preview),
              dryRun,
            );
            return _indexResult({
              ...preview,
              for (final field in ['dry_run', 'files', 'sha256'])
                field: result.data[field],
              'refresh': refresh,
            });
          }
          return _indexResult(
            preview,
            partialMessage: 'The incremental refresh needs broader evidence.',
          );
        }
        return _indexResult(
          SourceSnapshots.compare(baseline, current, gitCandidates: true),
        );
      default:
        throw const FormatException(
          'Usage: devkit index [--changed-only | --snapshot ID [--include-git]] | inspect ID | diff ID [--changed-only | --committed] | --rebuild [--snapshot ID [--source-baseline BASE]] | refresh BASE [--snapshot ID] | inspect-refresh ID | plan-resolved-refresh REFRESH_ID (GRAPH_ID | --resolved-base ID) | reanalyze REFRESH_ID (GRAPH_ID | --resolved-base ID) [--preview-graph | --snapshot ID] | inspect-resolved-refresh ID [--check-baseline BASE | --check-analyzer-inputs]',
        );
    }
  }

  Future<_Result> _saveResolvedRefresh(
    Project project,
    String refresh,
    String graph,
    String id,
    bool dryRun, {
    bool useResolvedBase = false,
  }) async {
    final preview = await ResolvedRefreshPlan.reanalyze(
      project,
      refresh,
      graph,
      () => _effectiveConfig(project),
      previewGraph: true,
      includeUnits: true,
      useResolvedBase: useResolvedBase,
    );
    if (preview['status'] != 'available') {
      return _indexResult(
        preview,
        partialMessage: 'The incremental graph needs broader evidence.',
      );
    }
    final files = ResolvedGraphSnapshots(project).create(id, preview);
    final plan = preview['plan'] as Map<String, Object?>;
    final config = ResolvedRefreshPlan.matchingConfig(
      () => _effectiveConfig(project),
      (plan['roots'] as List).cast<String>(),
    );
    final current = await MaintenanceService(project).graphRevision();
    final analyzerInputEvidence =
        preview['analyzer_inputs'] as Map<String, Object?>?;
    final analyzerInputGap = analyzerInputEvidence == null
        ? null
        : AnalyzerInputs.blockingReason(
            analyzerInputEvidence,
            AnalyzerInputs(project).observe(),
          );
    final blocked = [
      if (current.status != 'clean' || current.head != plan['head'])
        'current_revision_changed',
      if (config == null) 'current_scope_changed',
      if (analyzerInputGap != null) analyzerInputGap,
    ];
    if (config == null || blocked.isNotEmpty) {
      return _indexResult(
        {...preview, 'status': 'partial', 'blocked_reasons': blocked}
          ..remove('proposal'),
        partialMessage: 'Graph evidence changed before saving.',
      );
    }

    final result = await _apply(project, config, files, dryRun);
    final proposal = {...preview['proposal'] as Map<String, Object?>}
      ..remove('library_units');
    return _indexResult({
      ...preview,
      'proposal': proposal,
      'snapshot': id,
      for (final field in ['dry_run', 'files', 'sha256'])
        field: result.data[field],
    });
  }

  _Result _indexResult(
    Map<String, Object?> report, {
    Object? status,
    String partialMessage = 'Some source fingerprints are unavailable.',
  }) => const {'available', 'clean'}.contains(status ?? report['status'])
      ? _Result.ok(report)
      : _Result.error(4, 'partial', partialMessage, report);

  List<String>? _indexRoots(Project project) {
    try {
      return stringList(
        _effectiveConfig(project)['infrastructure_roots'],
        'infrastructure_roots',
      );
    } on FormatException {
      return null;
    } on FileSystemException {
      return null;
    }
  }

  Future<_Result> _template(
    Project project,
    List<String> command,
    bool dryRun,
  ) async {
    const syntax =
        'template list | inspect GENERATOR | validate GENERATOR | extract FEATURE [--root PARENT] | extract SOURCE OUTPUT | create OUTPUT';
    const scope = 'effective_custom_generators';
    const available = {'configured', 'resolved'};
    late final config = _effectiveConfig(project);
    late final generation = GenerationService(project.root, config);
    switch (command.firstOrNull) {
      case 'list':
        _requireCount(command, 1, syntax);
        final templates = generation.listCustomTemplates();
        final data = {'scope': scope, 'templates': templates};
        return templates.any((item) => !available.contains(item['status']))
            ? _Result.error(
                4,
                'partial',
                'Some configured template files could not be resolved.',
                data,
              )
            : _Result.ok(data);
      case 'inspect':
      case 'validate':
        _requireCount(command, 2, syntax);
        final template = generation.inspectCustomTemplate(
          command[1],
          validate: command.first == 'validate',
        );
        final data = {'scope': scope, 'template': template};
        final validation = template['validation'] as Map?;
        if (validation?['status'] == 'invalid') {
          return _Result.error(
            3,
            'validation_failed',
            'Template source checks failed.',
            data,
          );
        }
        if (validation?['status'] == 'unavailable' ||
            !available.contains(template['status'])) {
          return _Result.error(
            4,
            'partial',
            'Some template evidence is unavailable.',
            data,
          );
        }
        return _Result.ok(data);
      case 'extract':
      case 'create':
        final fromSkill = command.first == 'create';
        final parser = ArgParser()
          ..addMultiOption('replace', splitCommas: false)
          ..addMultiOption('expect-plan', splitCommas: false);
        if (fromSkill) {
          parser
            ..addMultiOption('from-skills', splitCommas: false)
            ..addMultiOption('example', splitCommas: false)
            ..addMultiOption('skill-version', splitCommas: false);
        } else {
          parser
            ..addMultiOption('root', splitCommas: false)
            ..addMultiOption('output', splitCommas: false)
            ..addMultiOption('exclude', splitCommas: false);
        }
        final local = parser.parse(command.skip(1).toList());
        final approvals = local.multiOption('expect-plan');
        final expected = approvals.firstOrNull;
        if (approvals.length > 1 ||
            (expected != null &&
                (dryRun || !_sha256Digest.hasMatch(expected)))) {
          throw const FormatException(
            'Supply one reviewed digest on apply only.',
          );
        }
        final replacements = <String, String>{};
        for (final assignment in local.multiOption('replace')) {
          final separator = assignment.indexOf('=');
          if (separator < 1) {
            throw const FormatException('Expected --replace NAME=LITERAL.');
          }
          final name = assignment.substring(0, separator);
          if (replacements.containsKey(name)) {
            throw const FormatException('Repeated template variable.');
          }
          replacements[name] = assignment.substring(separator + 1);
        }
        if (!fromSkill) {
          if (local.rest.length == 1) {
            return _extractFeatureTemplates(
              project,
              config,
              generation.profile,
              local,
              replacements,
              dryRun,
              expected,
            );
          }
          if (const ['root', 'output', 'exclude'].any(local.wasParsed)) {
            throw const FormatException(
              'Feature options require one feature name.',
            );
          }
        }
        _requireCount(
          local.rest,
          fromSkill ? 1 : 2,
          fromSkill
              ? 'template create OUTPUT --from-skills NAME --example PATH [--skill-version VERSION] --replace NAME=LITERAL'
              : 'template extract SOURCE OUTPUT --replace NAME=LITERAL',
        );
        final String source;
        final selection = <String, String?>{};
        if (fromSkill) {
          final skills = local.multiOption('from-skills');
          final examples = local.multiOption('example');
          final versions = local.multiOption('skill-version');
          if (skills.length != 1 ||
              examples.length != 1 ||
              versions.length > 1 ||
              [
                ...skills,
                ...examples,
                ...versions,
              ].any(containsRecognizedCredential)) {
            throw const FormatException(
              'Select one skill, one example and at most one version without credentials.',
            );
          }
          selection.addAll({
            'skill': skills.single,
            'example': examples.single,
            'skill_version': versions.firstOrNull,
          });
          source = GuidanceService(project.root, config).selectSkillExample(
            skills.single,
            examples.single,
            version: versions.firstOrNull,
          );
        } else {
          source = local.rest.first;
        }
        final plan = generation.planTemplateExtraction(
          source,
          local.rest.last,
          replacements,
        );
        final result = await _apply(
          project,
          config,
          plan.files,
          dryRun,
          journal: expected != null,
          reviewPlan: (digests) => _templateDigest({
            'operation': fromSkill
                ? 'template create'
                : 'template extract file',
            'schema_version': 1,
            'project': project.path,
            'profile': generation.profile,
            'profile_version': config['profile_version'],
            ...selection,
            'source': source,
            'source_sha256': plan.sourceSha256,
            'sha256': digests,
          }, expected),
        );
        if (result.code != 0) return result;
        return _Result.ok({
          ...result.data,
          'source_sha256': plan.sourceSha256,
          'variables': replacements.keys.toList()..sort(),
        });
      default:
        throw const FormatException('Usage: devkit $syntax');
    }
  }

  String _templateDigest(Map<String, Object?> plan, String? expected) {
    final digest = sha256.convert(utf8.encode(jsonEncode(plan))).toString();
    if (expected != null && expected != digest) {
      throw const FormatException(
        'Templates no longer match the reviewed plan.',
      );
    }
    return digest;
  }

  Future<_Result> _extractFeatureTemplates(
    Project project,
    Map<String, dynamic> config,
    String profile,
    ArgResults local,
    Map<String, String> replacements,
    bool dryRun,
    String? expected,
  ) async {
    final roots = local.multiOption('root');
    final outputs = local.multiOption('output');
    final excluded = local.multiOption('exclude');
    if (roots.length > 1 || outputs.length > 1) {
      throw const FormatException(
        'Supply one feature parent and output at most.',
      );
    }
    if (roots.isEmpty && profile != 'minimal') {
      throw const FormatException('Supply --root PARENT for this profile.');
    }
    if (outputs.isEmpty) {
      if (replacements.isNotEmpty || excluded.isNotEmpty || expected != null) {
        throw const FormatException(
          'Feature extraction options require --output DIR.',
        );
      }
    } else {
      if (replacements.isEmpty) {
        throw const FormatException(
          'Choose explicit --replace NAME=LITERAL values.',
        );
      }
      if (!dryRun && expected == null) {
        return _Result.error(
          7,
          'approval_required',
          'Preview the templates with --dry-run and apply with --expect-plan SHA.',
        );
      }
    }
    final (:evidence, :files) = await FeatureTemplateSources(project).capture(
      local.rest.single,
      roots.firstOrNull ?? 'lib/features',
      output: outputs.firstOrNull,
      exclude: excluded,
    );
    if (outputs.isEmpty) return _Result.ok(evidence);
    final published = await _apply(
      project,
      config,
      GenerationService.extractTemplates(files, replacements),
      dryRun,
      journal: true,
      reviewPlan: (digests) {
        final plan = {
          'operation': 'template extract',
          'output': outputs.single,
          'excluded': excluded.toList()..sort(),
          'schema_version': 1,
          'project': project.path,
          'profile': profile,
          'profile_version': config['profile_version'],
          'source_sha256': evidence['source_sha256'],
          'sha256': digests,
        };
        return _templateDigest(plan, expected);
      },
    );
    if (published.code != 0) return published;
    return _Result.ok({
      ...evidence,
      ...published.data,
      'excluded': excluded.toList()..sort(),
      'variables': replacements.keys.toList()..sort(),
    });
  }

  Future<_Result> _decision(
    Project project,
    List<String> command,
    bool dryRun,
  ) async {
    final decisions = DecisionService(project);
    switch (command.elementAtOrNull(1)) {
      case 'add':
        _requireCount(command, 3, 'decision add FILE');
        if (dryRun) {
          final config = _effectiveConfig(project);
          return _apply(
            project,
            config,
            decisions.previewPublication(
              command[2],
              protectedPaths: _protectedPaths(config),
            ),
            true,
          );
        }
        final result = decisions.publish(
          command[2],
          protectedPaths: () => _protectedPaths(_effectiveConfig(project)),
        );
        return _Result.ok({
          'dry_run': false,
          'files': [result.path],
          'sha256': {result.path: result.sha256},
        });
      case 'list':
        _requireCount(command, 2, 'decision list');
        return _Result.ok({'decisions': decisions.list()});
      case 'search':
        _requireCount(command, 3, 'decision search QUERY');
        return _Result.ok({'decisions': decisions.search(command[2])});
      case 'inspect':
        final options = (ArgParser()..addFlag('verify-links', negatable: false))
            .parse(command.skip(2).toList());
        _requireCount(options.rest, 1, 'decision inspect ID [--verify-links]');
        final decision = decisions.inspect(
          options.rest.single,
          verifyLinks: options.flag('verify-links'),
        );
        final data = {'decision': decision};
        final verification = decision['link_verification'];
        if (verification is Map && verification['status'] == 'partial') {
          return _Result.error(
            4,
            'partial',
            'Some decision links are unresolved.',
            data,
          );
        }
        return _Result.ok(data);
      default:
        throw const FormatException(
          'Usage: devkit decision add FILE | list | search QUERY | inspect ID',
        );
    }
  }

  _Result _validateConfiguration(Project project, Map<String, dynamic> config) {
    _checkConfiguration(project, config);
    return _Result.ok(_configurationEvidence(config));
  }

  void _checkConfiguration(Project project, Map<String, dynamic> config) {
    CoreBindings(project, config);
    GenerationService(project.root, config).types;
    GuidanceService(project.root, config).listRules();
  }

  Map<String, Object?> _configurationEvidence(Map<String, dynamic> config) => {
    'valid': true,
    'schema_version': config['schema_version'],
  };

  Map<String, dynamic> _checkedCandidateConfiguration(
    Project project,
    Map<String, dynamic> document,
  ) {
    try {
      final effective = ProfileCatalog(project).effectiveConfig(document);
      _checkConfiguration(project, effective);
      return effective;
    } on FormatException {
      throw const FormatException(
        'Configuration candidate has invalid profile, rule, generator or binding settings.',
      );
    } on FileSystemException {
      throw const FormatException(
        'Could not read a configuration candidate reference.',
      );
    } on StackOverflowError {
      throw const FormatException(
        'A configuration candidate reference is nested too deeply.',
      );
    }
  }

  Future<_Result> _editConfiguration(
    Project project,
    String source, {
    required bool dryRun,
    String? expectedBaseline,
    String? expectedCandidate,
  }) => _reviewConfigurationEdit(
    project,
    () => _captureConfigurationEdit(project, source),
    dryRun: dryRun,
    expectedBaseline: expectedBaseline,
    expectedCandidate: expectedCandidate,
  );

  static final _sha256Digest = RegExp(r'^[0-9a-f]{64}(?![\s\S])');

  Future<_Result> _reviewConfigurationEdit(
    Project project,
    _ConfigEdit Function() capture, {
    required bool dryRun,
    String? expectedBaseline,
    String? expectedCandidate,
  }) async {
    if (!dryRun && expectedBaseline == null && expectedCandidate == null) {
      return _Result.error(
        7,
        'approval_required',
        'Preview the edit with --dry-run, then supply both reviewed SHA-256 digests.',
      );
    }
    final checksDigests =
        !dryRun || expectedBaseline != null || expectedCandidate != null;
    if (checksDigests &&
        (!_sha256Digest.hasMatch(expectedBaseline ?? '') ||
            !_sha256Digest.hasMatch(expectedCandidate ?? ''))) {
      throw const FormatException('Supply both reviewed SHA-256 digests.');
    }

    _ConfigEdit captureReviewedEdit() {
      final edit = capture();
      if (checksDigests &&
          (edit.baselineSha256 != expectedBaseline ||
              edit.candidateSha256 != expectedCandidate)) {
        throw const FormatException(
          'Configuration edit no longer matches the reviewed digests.',
        );
      }
      return edit;
    }

    final edit = captureReviewedEdit();
    final unchanged = edit.baselineSha256 == edit.candidateSha256;
    final evidence = _configurationReviewEvidence(edit, dryRun);
    if (dryRun || unchanged) {
      return _Result.ok({
        ...evidence,
        'status': unchanged ? 'unchanged' : 'proposed',
      });
    }
    if (!ConfigEditWriter.isSupported) {
      return _Result.error(
        5,
        'unavailable',
        'Configuration replacement is supported on Linux, macOS and Windows.',
        evidence,
      );
    }
    try {
      final backup = await ConfigEditWriter(project).replace(
        originalBytes: edit.baselineBytes,
        candidateBytes: edit.candidateBytes,
        recheck: () => captureReviewedEdit().protectedPaths,
      );
      return _Result.ok({...evidence, 'status': 'applied', 'backup': backup});
    } on ConfigEditWriteFailure catch (error) {
      final backup = error.backupPath;
      return _Result.error(
        backup == null ? 6 : 4,
        'configuration_edit_failed',
        error.reason,
        {...evidence, if (backup != null) 'backup': backup},
      );
    }
  }

  static Map<String, Object?> _configurationReviewEvidence(
    _ConfigEdit edit,
    bool dryRun,
  ) => {
    'dry_run': dryRun,
    'path': configurationFile,
    'baseline_sha256': edit.baselineSha256,
    'candidate_sha256': edit.candidateSha256,
    ...edit.evidence,
  };

  _ConfigEdit _captureConfigurationEdit(Project project, String source) {
    final active = readSnapshotRecord(
      project,
      configurationFile,
      (bytes) => {'bytes': bytes},
      const FormatException('Could not capture the active configuration.'),
    );
    final candidate = readSnapshotRecord(
      project,
      source,
      (bytes) => {'bytes': bytes},
      const FormatException('Could not capture the configuration candidate.'),
    );
    final baselineBytes = active.record['bytes'] as List<int>;
    final candidateBytes = candidate.record['bytes'] as List<int>;
    final activeConfig = _checkedCandidateConfiguration(
      project,
      project.configCandidateBytes(baselineBytes),
    );
    _checkedCandidateConfiguration(
      project,
      project.configCandidateBytes(candidateBytes),
    );
    final protectedPaths = _protectedPaths(activeConfig);
    if (active.sha256 != candidate.sha256 &&
        protectedPaths.any((path) => path.toLowerCase() == configurationFile)) {
      throw const FormatException('The active configuration is protected.');
    }
    return (
      baselineBytes: baselineBytes,
      candidateBytes: candidateBytes,
      baselineSha256: active.sha256,
      candidateSha256: candidate.sha256,
      protectedPaths: protectedPaths,
      evidence: const {},
    );
  }

  Future<_Result> _profile(
    Project project,
    List<String> arguments,
    bool dryRun,
  ) async {
    const syntax =
        'profile list | scaffold minimal [--journal] | inspect [ID VERSION] | inspect-bundle FILE | validate [ID VERSION] | create ID VERSION OUTPUT | import FILE | export ID VERSION OUTPUT | export-bundle ID VERSION OUTPUT | install FILE [--dry-run | --expect-descriptor SHA] | verify-install FILE [--from-commit SHA] --expect-descriptor SHA | diff ID BEFORE AFTER | use ID VERSION | update ID VERSION --dry-run';
    if (arguments.isEmpty) throw const FormatException('Usage: devkit $syntax');
    final catalog = ProfileCatalog(project);
    if (arguments.first == 'inspect-bundle') {
      final options = (ArgParser()..addOption('from-commit')).parse(
        arguments.skip(1),
      );
      _requireCount(
        options.rest,
        1,
        'profile inspect-bundle FILE [--from-commit SHA]',
      );
      final inspection = ProfileBundleInspection(project);
      final commit = options.option('from-commit');
      final evidence = commit == null
          ? inspection.inspect(options.rest.single)
          : await inspection.inspectCommit(options.rest.single, commit);
      if (evidence['status'] == 'collision') {
        return _Result.error(
          4,
          'partial',
          'The exact profile installation destination is occupied.',
          evidence,
        );
      }
      return _Result.ok(evidence);
    }
    if (arguments.first == 'diff') {
      _requireCount(arguments, 4, 'profile diff ID BEFORE AFTER');
      return _Result.ok(catalog.diff(arguments[1], arguments[2], arguments[3]));
    }
    final verifyInstall = arguments.first == 'verify-install';
    if (arguments.first == 'install' || verifyInstall) {
      final options =
          (ArgParser()
                ..addOption('from-commit')
                ..addOption('expect-descriptor'))
              .parse(arguments.skip(1));
      _requireCount(
        options.rest,
        1,
        verifyInstall
            ? 'profile verify-install FILE [--from-commit SHA] --expect-descriptor SHA'
            : 'profile install FILE [--from-commit SHA] [--dry-run | --expect-descriptor SHA]',
      );
      final descriptor = options.rest.single;
      final commit = options.option('from-commit');
      final expected = options.option('expect-descriptor');
      if (verifyInstall) {
        if (expected == null) {
          throw const FormatException(
            'Supply the reviewed --expect-descriptor SHA.',
          );
        }
        final evidence = await ProfileBundleInstallation.verify(
          project,
          descriptor,
          expected,
          commit: commit,
        );
        return evidence['status'] == 'matches'
            ? _Result.ok(evidence)
            : _Result.error(
                4,
                'partial',
                'The installation could not be verified against the reviewed bundle.',
                evidence,
              );
      }
      if (!dryRun && expected == null) {
        return _Result.error(
          7,
          'approval_required',
          'Use --dry-run to review the profile bundle installation.',
        );
      }
      List<String> protections() => _protectedPaths(
        catalog.effectiveConfig(project.config(required: false)),
      );
      if (expected != null) {
        if (dryRun) {
          throw const FormatException(
            'Choose either preview or descriptor approval.',
          );
        }
        final install = ProfileBundleInstallation(
          project,
          protectedPaths: protections,
        );
        return _Result.ok(
          commit == null
              ? install.apply(descriptor, expected)
              : await install.applyCommit(descriptor, commit, expected),
        );
      }
      final inspection = ProfileBundleInspection(project);
      final preview = commit == null
          ? inspection.previewInstall(descriptor, protectedPaths: protections())
          : (await inspection.installCommitPlan(
              descriptor,
              commit,
              protectedPaths: protections(),
            )).report;
      if (preview['status'] == 'blocked') {
        return _Result.error(
          4,
          'partial',
          'One or more bundle installation destinations are unavailable.',
          preview,
        );
      }
      return _Result.ok(preview);
    }
    if (const {'use', 'update'}.contains(arguments.first)) {
      final updating = arguments.first == 'update';
      final options =
          (ArgParser()
                ..addOption('expect-baseline')
                ..addOption('expect-candidate')
                ..addOption('expect-profile'))
              .parse(arguments.skip(1));
      _requireCount(
        options.rest,
        2,
        'profile ${arguments.first} ID VERSION --dry-run',
      );
      final [id, version] = options.rest;
      final baseline = options.option('expect-baseline');
      final candidate = options.option('expect-candidate');
      final profile = options.option('expect-profile');
      if (!dryRun && baseline == null && candidate == null && profile == null) {
        return _Result.error(
          7,
          'approval_required',
          'Preview the profile change with --dry-run, then supply all reviewed SHA-256 digests.',
        );
      }
      if ((baseline != null || candidate != null || profile != null) &&
          (!_sha256Digest.hasMatch(baseline ?? '') ||
              !_sha256Digest.hasMatch(candidate ?? '') ||
              !_sha256Digest.hasMatch(profile ?? ''))) {
        throw const FormatException(
          'Supply all three reviewed SHA-256 digests.',
        );
      }
      return _reviewConfigurationEdit(
        project,
        () => updating
            ? _captureProfileUpdate(project, catalog, id, version, profile)
            : _captureProfileSelection(project, catalog, id, version, profile),
        dryRun: dryRun,
        expectedBaseline: baseline,
        expectedCandidate: candidate,
      );
    }
    if (arguments.first == 'validate') {
      if (arguments.length == 3) {
        return _Result.ok(
          catalog.validate(id: arguments[1], version: arguments[2]),
        );
      }
      _requireCount(arguments, 1, 'profile validate [ID VERSION]');
      return _Result.ok(catalog.validate());
    }
    final config = project.config(required: false);
    final active = config['profile'] as String? ?? 'minimal';
    switch (arguments.first) {
      case 'list':
        _requireCount(arguments, 1, 'profile list');
        final installed = catalog.list();
        return _Result.ok({
          'profiles': {
            'minimal',
            active,
            ...installed.map((profile) => profile['id'] as String),
          }.toList(),
          'active': active,
          'active_version': config['profile_version'],
          'installed': installed,
        });
      case 'inspect':
        if (arguments.length == 3) {
          return _Result.ok(catalog.load(arguments[1], arguments[2]));
        }
        _requireCount(arguments, 1, syntax);
        final effective = catalog.effectiveConfig(config);
        return _Result.ok({
          'id': active,
          'version': config['profile_version'],
          'source': config['profile_version'] != null
              ? 'catalog'
              : active == 'minimal'
              ? 'built-in'
              : 'project',
          'generators': GenerationService(project.root, effective).types,
          if (effective['infrastructure_roles'] case final Map roles)
            'infrastructure_role_count': roles.length,
        });
      case 'scaffold':
        final options = (ArgParser()..addFlag('journal', negatable: false))
            .parse(arguments.skip(1));
        if (options.rest.length != 1 || options.rest.single != 'minimal') {
          throw const FormatException(
            'Usage: devkit profile scaffold minimal [--journal] [--dry-run]',
          );
        }
        final effective = _effectiveConfig(project);
        return _apply(
          project,
          effective,
          minimalStarter(project, effective),
          dryRun,
          journal: options.flag('journal'),
        );
      case 'create':
        _requireCount(arguments, 4, 'profile create ID VERSION OUTPUT');
        return _apply(
          project,
          catalog.effectiveConfig(config),
          catalog.createManifest(arguments[1], arguments[2], arguments[3]),
          dryRun,
        );
      case 'import':
        _requireCount(arguments, 2, 'profile import FILE');
        return _apply(
          project,
          catalog.effectiveConfig(config),
          catalog.importProfile(arguments[1]),
          dryRun,
        );
      case 'export':
        _requireCount(arguments, 4, 'profile export ID VERSION OUTPUT');
        return _apply(
          project,
          catalog.effectiveConfig(config),
          catalog.exportManifest(arguments[1], arguments[2], arguments[3]),
          dryRun,
        );
      case 'export-bundle':
        final options =
            (ArgParser()
                  ..addMultiOption('resource', splitCommas: false)
                  ..addOption('license'))
                .parse(arguments.skip(1));
        _requireCount(
          options.rest,
          3,
          'profile export-bundle ID VERSION OUTPUT [--resource PATH ...] [--license ID] [--dry-run]',
        );
        final [id, version, descriptor] = options.rest;
        final changes = CreateFiles(
          project,
          protectedPaths: _protectedPaths(catalog.effectiveConfig(config)),
        );
        final plan = ProfileBundleExport(project).plan(
          id,
          version,
          descriptor,
          options.multiOption('resource'),
          license: options.option('license'),
        );
        final files = dryRun
            ? changes.preflight(plan.files.keys, publishLast: descriptor)
            : changes.applyBytes(plan.files, publishLast: descriptor);
        return _Result.ok({
          'id': id,
          'version': version,
          'descriptor': descriptor,
          'descriptor_sha256': plan.descriptorSha256,
          'dry_run': dryRun,
          'files': files,
        });
      default:
        throw const FormatException('Usage: devkit $syntax');
    }
  }

  _ConfigEdit _captureProfileUpdate(
    Project project,
    ProfileCatalog catalog,
    String id,
    String version,
    String? expectedProfile,
  ) {
    final edit = _captureProfileSelection(
      project,
      catalog,
      id,
      version,
      expectedProfile,
    );
    final before = edit.evidence['before'] as Map<String, Object?>;
    final current = before['version'];
    if (before['id'] != id || current is! String) {
      throw const FormatException(
        'Profile update requires the active exact pinned profile.',
      );
    }
    // Semantic precedence excludes build metadata from a version comparison.
    final from = Version.parse(current.split('+').first);
    final to = Version.parse(version.split('+').first);
    if (to <= from) {
      throw const FormatException(
        'Profile update requires a newer semantic version.',
      );
    }

    return (
      baselineBytes: edit.baselineBytes,
      candidateBytes: edit.candidateBytes,
      baselineSha256: edit.baselineSha256,
      candidateSha256: edit.candidateSha256,
      protectedPaths: edit.protectedPaths,
      evidence: {
        ...edit.evidence,
        'comparison': catalog.diff(id, current, version),
      },
    );
  }

  _ConfigEdit _captureProfileSelection(
    Project project,
    ProfileCatalog catalog,
    String id,
    String version,
    String? expectedProfile,
  ) {
    final baseline = readSnapshotRecord(
      project,
      configurationFile,
      (bytes) => {'bytes': bytes},
      const FormatException('Could not capture the active configuration.'),
    );
    final profile = readSnapshotRecord(
      project,
      catalog.exactRecordPath(id, version),
      (_) => const {},
      const FormatException('Could not capture the exact installed profile.'),
    );
    if (expectedProfile != null && expectedProfile != profile.sha256) {
      throw const FormatException(
        'Installed profile no longer matches the reviewed digest.',
      );
    }
    final baselineBytes = baseline.record['bytes'] as List<int>;
    final active = project.configCandidateBytes(baselineBytes);
    final before = _checkedCandidateConfiguration(project, active);
    final desired = {...active, 'profile': id, 'profile_version': version};
    final unchanged = sameProjectValue(active, desired);
    final protected = _protectedPaths(before);
    if (!unchanged && ConfigEditWriter.overlapsProtectedPaths(protected)) {
      throw const FormatException(
        'Profile selection or its recovery storage overlaps a protected path.',
      );
    }

    final candidateBytes = unchanged
        ? baselineBytes
        : _profileCandidateBytes(baselineBytes, id, version);
    final candidate = project.configCandidateBytes(candidateBytes);
    if (!sameProjectValue(candidate, desired)) {
      throw const FormatException(
        'The profile edit would change unrelated configuration values.',
      );
    }
    final after = _checkedCandidateConfiguration(project, candidate);
    final sdk = catalog.sdkEvidence(id, version);
    if (readSnapshotRecord(
          project,
          catalog.exactRecordPath(id, version),
          (_) => const {},
          const FormatException(
            'Could not recheck the exact installed profile.',
          ),
        ).sha256 !=
        profile.sha256) {
      throw const FormatException(
        'Installed profile changed during configuration review.',
      );
    }

    Map<String, Object?> summarize(Map<String, dynamic> config) => {
      'id': config['profile'] ?? 'minimal',
      'version': config['profile_version'],
      'generators': GenerationService(project.root, config).types,
      if (config['infrastructure_roles'] case final Map roles)
        'infrastructure_role_count': roles.length,
      'rules': [
        for (final rule in GuidanceService(project.root, config).listRules())
          rule['id'],
      ],
      'protected_paths': _protectedPaths(config).toSet().toList()..sort(),
    };

    return (
      baselineBytes: baselineBytes,
      candidateBytes: candidateBytes,
      baselineSha256: baseline.sha256,
      candidateSha256: sha256.convert(candidateBytes).toString(),
      protectedPaths: protected,
      evidence: {
        'profile_sha256': profile.sha256,
        ...sdk,
        'before': summarize(before),
        'after': summarize(after),
      },
    );
  }

  static List<int> _profileCandidateBytes(
    List<int> baseline,
    String id,
    String version,
  ) => _editedConfigurationBytes(baseline, (editor) {
    editor.update(['profile'], id);
    editor.update(['profile_version'], version);
  });

  static List<int> _editedConfigurationBytes(
    List<int> baseline,
    void Function(YamlEditor editor) update,
  ) {
    const refused = FormatException(
      'Could not safely edit the active YAML configuration.',
    );
    try {
      final source = utf8.decode(baseline);
      final editor = YamlEditor(source);
      update(editor);
      final bareLf = RegExp(r'(?<!\r)\n');
      final result = source.contains('\r\n') && !bareLf.hasMatch(source)
          ? editor.toString().replaceAll(bareLf, '\r\n')
          : editor.toString();
      final bytes = utf8.encode(result);
      if (baseline.length >= 3 &&
          baseline[0] == 0xef &&
          baseline[1] == 0xbb &&
          baseline[2] == 0xbf) {
        return [0xef, 0xbb, 0xbf, ...bytes];
      }
      return bytes;
    } on FormatException {
      throw refused;
    } on ArgumentError {
      throw refused;
    } on StateError {
      throw refused;
    } on UnsupportedError {
      throw refused;
    } on AssertionError {
      throw refused;
    }
  }

  Map<String, List<String>> _initializationResources(Project project) {
    const directory = FileSystemEntityType.directory;
    final locations = {
      'skills': [
        for (final path in GuidanceService.discoveryDirectories)
          (path, directory),
      ],
      'rules': [(RuleCatalog.storageDirectory, directory)],
      'api_contracts': [(ContractCatalog.storageDirectory, directory)],
      'design': [('.devkit/design', directory)],
      'localization': [
        ('l10n.yaml', FileSystemEntityType.file),
        ('lib/l10n', directory),
      ],
    };
    final resources = <String, List<String>>{};
    for (final category in locations.entries) {
      final observed = <String>[];
      for (final (path, type) in category.value) {
        try {
          if (FileSystemEntity.typeSync(
                project.resolve(path),
                followLinks: false,
              ) ==
              type) {
            observed.add(path);
          }
        } on FormatException {
          // Linked and otherwise unsafe locations do not count as evidence.
        } on FileSystemException {
          // Discovery is advisory and must not block explicit initialization.
        }
      }
      if (observed.isNotEmpty) resources[category.key] = observed;
    }
    return resources;
  }

  Future<_Result> _init(
    Project project,
    List<String> arguments,
    ArgResults options,
  ) async {
    final parser = ArgParser()
      ..addMultiOption('core-root', splitCommas: false)
      ..addMultiOption('protect', splitCommas: false)
      ..addOption('profile', defaultsTo: 'minimal')
      ..addOption('profile-version');
    final local = parser.parse(arguments);
    _requireCount(local.rest, 0, 'init [--core-root PATH] [--protect PATH]');
    final roots = [...local.multiOption('core-root')];
    final profile = local.option('profile')!;
    final profileVersion = local.option('profile-version');
    if (!RegExp(r'^[a-z][a-z0-9_-]*$').hasMatch(profile)) {
      throw const FormatException('Profile must be a profile identifier.');
    }
    final catalog = ProfileCatalog(project);
    if (profileVersion != null) {
      catalog.load(profile, profileVersion);
    }
    final choices = await catalog.initializationEvidence();
    final changes = CreateFiles(project);
    final dryRun = options.flag('dry-run');
    final sdk = MaintenanceService(project).flutterSdkEvidence();
    final resources = _initializationResources(project);
    final discovery = {
      ...await project.initializationEvidence(),
      'flutter_sdk': sdk,
      'dart_sdk_version': Project.runningDartVersion,
      if (resources.isNotEmpty) 'resource_locations': resources,
      if (choices['status'] != 'missing') 'installed_profiles': choices,
    };
    final stream = input;
    if (roots.isEmpty &&
        stream != null &&
        terminalInput &&
        !options.flag('non-interactive') &&
        !options.flag('json') &&
        !dryRun) {
      changes.preflight([configurationFile]);
      final manifest = discovery['manifest'] as Map<String, Object?>;
      final platforms = discovery['platform_directories'] as List<String>;
      final candidates = discovery['infrastructure_candidates'] as List<String>;
      stderr.writeln('Project ${jsonEncode(project.path)}');
      if (manifest['name'] case final String name) {
        stderr.writeln('Package $name');
      }
      if (manifest['workspace'] case final Map<String, Object?> workspace) {
        if (workspace['members']
            case final List<Map<String, Object?>> members) {
          final observed = members
              .where((member) => member['status'] == 'observed')
              .length;
          stderr.writeln('Workspace member manifests observed: $observed');
        } else {
          stderr.writeln('Workspace member evidence is unavailable.');
        }
      } else if (manifest['workspace_resolution_declared'] == true) {
        stderr.writeln('Package declares Pub workspace resolution.');
      }
      if (platforms.isNotEmpty) {
        stderr.writeln('Platform directories ${platforms.join(', ')}');
      }
      stderr.writeln('Dart SDK ${Project.runningDartVersion}');
      if (manifest['dart_sdk'] case final Map<String, Object?> evidence) {
        if (evidence['constraint'] case final String constraint) {
          stderr.writeln(
            'Dart SDK constraint $constraint is ${evidence['status']}',
          );
        } else {
          stderr.writeln(
            'Declared Dart SDK constraint evidence is unavailable.',
          );
        }
      }
      if (sdk['flutter_version'] case final String version) {
        stderr.writeln('Flutter SDK cache reports $version');
      } else {
        stderr.writeln('Flutter SDK version evidence is unavailable.');
      }
      if (choices['profiles'] case final List<Map<String, String>> profiles) {
        if (profiles.isNotEmpty) {
          stderr.writeln('Installed profile versions');
          for (final profile in profiles) {
            stderr.writeln('  ${profile['id']}@${profile['version']}');
          }
        }
      }
      if (resources.isNotEmpty) {
        stderr.writeln('Existing project resource locations');
        for (final paths in resources.values) {
          for (final path in paths) {
            stderr.writeln('  $path');
          }
        }
      }
      if (candidates.isNotEmpty) {
        stderr.writeln('Possible infrastructure directories');
        for (final path in candidates) {
          stderr.writeln('  $path');
        }
      }
      stderr.writeln(
        'Enter project-relative directories separated by commas, or press '
        'Enter to skip. DevKit protects the directories you select.',
      );
      final selection = await _readInitSelection(stream);
      if (selection == null) {
        return _Result.error(
          130,
          'interrupted',
          'Initialization ended before a selection was confirmed.',
        );
      }
      roots.addAll(
        selection
            .split(',')
            .map((path) => path.trim())
            .where((path) => path.isNotEmpty),
      );
    }
    for (final root in roots) {
      if (!Directory(project.resolve(root)).existsSync()) {
        throw FormatException('Infrastructure directory does not exist: $root');
      }
    }
    final protected = {...roots, ...local.multiOption('protect')};
    for (final relative in protected) {
      project.resolve(relative);
    }

    final config = <String, Object>{
      'schema_version': 1,
      'profile': profile,
      if (profileVersion != null) 'profile_version': profileVersion,
      'infrastructure_roots': roots,
      'protected_paths': protected.toList(),
    };
    // A JSON value on each line is valid YAML and escapes path literals safely.
    final content = StringBuffer();
    for (final entry in config.entries) {
      content.writeln('${entry.key}: ${jsonEncode(entry.value)}');
    }
    final files = {configurationFile: content.toString()};
    final paths = dryRun ? changes.preflight(files.keys) : changes.apply(files);
    return _Result.ok({
      'project': project.path,
      'dry_run': dryRun,
      'files': paths,
      'config': config,
      'discovery': discovery,
    });
  }

  Future<String?> _readInitSelection(Stream<List<int>> input) async {
    final chunks = input is Stdin
        ? Stream<List<int>>.fromIterable(_terminalInitChunks(input))
        : input;
    final selection = StringBuffer();
    await for (final chunk in chunks.transform(utf8.decoder)) {
      final delimiter = chunk.indexOf('\n');
      final text = delimiter < 0 ? chunk : chunk.substring(0, delimiter);
      if (selection.length + text.length > maxProjectDocumentBytes) {
        throw const FormatException(
          'Initialization selection exceeds its limit.',
        );
      }
      selection.write(text);
      if (delimiter >= 0) return selection.toString();
    }
    return null;
  }

  Iterable<List<int>> _terminalInitChunks(Stdin terminal) sync* {
    // A terminal EOF may supply no bytes to the asynchronous stdin stream.
    var chunk = <int>[];
    int byte;
    while ((byte = terminal.readByteSync()) >= 0) {
      chunk.add(byte);
      if (byte == 10) break;
      if (chunk.length == 4096) {
        yield chunk;
        chunk = <int>[];
      }
    }
    if (chunk.isNotEmpty) yield chunk;
  }

  Future<_Result> _importGenerator(
    Project project,
    Iterable<String> arguments,
    bool dryRun,
  ) async {
    final args =
        (ArgParser()
              ..addOption('expect-baseline')
              ..addOption('expect-candidate')
              ..addOption('expect-generator'))
            .parse(arguments);
    _requireCount(
      args.rest,
      1,
      'generator import FILE [--dry-run | --expect-baseline SHA --expect-candidate SHA --expect-generator SHA]',
    );
    final baseline = args.option('expect-baseline');
    final candidate = args.option('expect-candidate');
    final expected = args.option('expect-generator');
    if (baseline != null || candidate != null || expected != null) {
      if (baseline == null ||
          candidate == null ||
          !_sha256Digest.hasMatch(expected ?? '')) {
        throw const FormatException(
          'Supply all three reviewed SHA-256 digests.',
        );
      }
    } else if (!dryRun) {
      return _Result.error(
        7,
        'approval_required',
        'Preview with --dry-run and supply all three reviewed SHA-256 digests.',
      );
    }
    return _reviewConfigurationEdit(
      project,
      () => _captureGeneratorImport(project, args.rest.single, expected),
      dryRun: dryRun,
      expectedBaseline: baseline,
      expectedCandidate: candidate,
    );
  }

  _ConfigEdit _captureGeneratorImport(
    Project project,
    String source,
    String? expected,
  ) {
    const invalid = FormatException(
      'Expected one readable, safe, inline generator definition.',
    );
    final draft = readSnapshotRecord(project, source, (bytes) {
      try {
        final document = decodeProjectYamlObject(
          bytes,
          'Generator definition',
          boundExpandedText: true,
        );
        GenerationService.validatePortableGenerator(document);
        return document;
      } on YamlException {
        throw invalid;
      } on StackOverflowError {
        throw invalid;
      }
    }, invalid);
    if (expected != null && draft.sha256 != expected) {
      throw const FormatException('Generator source changed after review.');
    }
    final entry = (draft.record['generators'] as Map).entries.single;
    final type = entry.key as String;
    final baseline = readSnapshotRecord(
      project,
      configurationFile,
      (bytes) => {'bytes': bytes},
      const FormatException('Could not capture the active configuration.'),
    );
    final bytes = baseline.record['bytes'] as List<int>;
    final active = project.configCandidateBytes(bytes);
    final config = _checkedCandidateConfiguration(project, active);
    final protected = _protectedPaths(config);
    if (ConfigEditWriter.overlapsProtectedPaths(protected)) {
      throw const FormatException(
        'Generator import or its recovery storage overlaps a protected path.',
      );
    }
    if (GenerationService(project.root, config).hasDefinition(type)) {
      throw const FormatException(
        'A generator with this name already exists in the active project or profile.',
      );
    }
    final local = active['generators'] as Map<String, dynamic>?;
    final desired = {
      ...active,
      'generators': {...?local, type: entry.value},
    };
    final candidateBytes = _editedConfigurationBytes(bytes, (editor) {
      if (local == null) {
        editor.update(['generators'], {type: entry.value});
      } else {
        editor.update(['generators', type], entry.value);
      }
    });
    final candidate = project.configCandidateBytes(candidateBytes);
    if (!sameProjectValue(candidate, desired)) {
      throw const FormatException(
        'The import would change unrelated configuration values.',
      );
    }
    final after = _checkedCandidateConfiguration(project, candidate);
    final metadata = GenerationService(project.root, after)
        .inspectCustomGenerator(
          type,
          CoreBindings(project, after).declarationsFor(type),
        );
    if ((metadata['undeclared_bindings'] as List).isNotEmpty) {
      throw const FormatException(
        'Configured role bindings require undeclared generator inputs.',
      );
    }
    return (
      baselineBytes: bytes,
      candidateBytes: candidateBytes,
      baselineSha256: baseline.sha256,
      candidateSha256: sha256.convert(candidateBytes).toString(),
      protectedPaths: protected,
      evidence: {
        'generator': type,
        'generator_sha256': draft.sha256,
        'missing_dependencies': metadata['missing_dependencies'],
        for (final field in const [
          'compatible_profiles',
          'profile_compatible',
          'required_platforms',
          'missing_platforms',
          'pre_checks',
          'post_checks',
        ])
          if (metadata.containsKey(field)) field: metadata[field],
      },
    );
  }

  Future<_Result> _inspectGenerator(
    Project project,
    String type, {
    required bool validate,
  }) async {
    final raw = project.config();
    final config = ProfileCatalog(project).effectiveConfig(raw);
    final generation = GenerationService(project.root, config);
    final core = CoreBindings(project, config);
    final bindings = core.declarationsFor(type);
    final metadata = generation.inspectCustomGenerator(
      type,
      bindings,
      validate: validate,
    );
    final local = raw['generators'];
    final details = <String, Object?>{
      'scope': 'effective_custom_generators',
      'profile': generation.profile,
      if (config.containsKey('profile_version'))
        'profile_version': config['profile_version'],
      'origin': local is Map && local.containsKey(type) ? 'project' : 'catalog',
      ...metadata,
    };
    if (validate) {
      final validation = (metadata['template'] as Map)['validation'] as Map;
      final roles = config['infrastructure_roles'];
      final unconfigured =
          bindings.entries
              .where(
                (entry) =>
                    roles is! Map || !roles.containsKey(entry.value['role']),
              )
              .map((entry) => entry.key)
              .toList()
            ..sort();
      final results =
          metadata['pre_check_results'] as Map<String, String>? ?? const {};
      final postChecks =
          metadata['post_checks'] as Map<String, String>? ?? const {};
      final invalid =
          postChecks.containsValue('invalid_record') ||
          results.values.any(
            (status) => status == 'failed' || status == 'invalid_record',
          ) ||
          validation['status'] == 'invalid' ||
          (metadata['invalid_path_patterns'] as List).isNotEmpty ||
          (metadata['undeclared_bindings'] as List).isNotEmpty ||
          unconfigured.isNotEmpty;
      final ready =
          !invalid &&
          results.values.every((status) => status == 'passed') &&
          validation['status'] == 'valid' &&
          metadata['status'] == 'inspected';
      var bindingStatus = bindings.isEmpty ? 'not_required' : 'skipped';
      if (ready && bindings.isNotEmpty) {
        try {
          await core.resolve(type, const {});
          bindingStatus = 'resolved';
        } on FormatException {
          bindingStatus = 'unresolved';
        } on FileSystemException {
          bindingStatus = 'unavailable';
        }
      }
      final passed = ready && (bindings.isEmpty || bindingStatus == 'resolved');
      final evidence = redactConfigurationForDisplay({
        ...details,
        'validation_scope': 'definition',
        'status': invalid
            ? 'invalid'
            : passed
            ? 'valid'
            : 'partial',
        'unconfigured_role_inputs': unconfigured,
        'core_bindings': bindingStatus,
      });
      if (invalid) {
        return _Result.error(
          3,
          'validation_failed',
          'Generator definition checks failed.',
          evidence,
        );
      }
      return passed
          ? _Result.ok(evidence)
          : _Result.error(
              4,
              'partial',
              'Generator evidence is incomplete. Check the profile, platforms, template, dependencies, rules and core roles.',
              evidence,
            );
    }
    final data = redactConfigurationForDisplay(details);
    return metadata['status'] == 'inspected'
        ? _Result.ok(data)
        : _Result.error(
            4,
            'partial',
            'Some generator requirements are unavailable.',
            data,
          );
  }

  _Result _generatorList(Project project) {
    final generation = GenerationService(
      project.root,
      _effectiveConfig(project),
    );
    return _Result.ok({'types': generation.types});
  }

  Future<_Result> _make(
    Project project,
    List<String> arguments,
    bool dryRun,
  ) async {
    if (arguments.length == 1 && arguments.first == 'list') {
      return _generatorList(project);
    }
    final parser = ArgParser()
      ..addMultiOption('var', splitCommas: false)
      ..addMultiOption('spec', splitCommas: false)
      ..addMultiOption('expect-plan', splitCommas: false)
      ..addFlag('journal', negatable: false);
    final local = parser.parse(arguments);
    final approvals = local.multiOption('expect-plan');
    if (approvals.isNotEmpty &&
        (dryRun ||
            approvals.length != 1 ||
            !_sha256Digest.hasMatch(approvals.single))) {
      throw const FormatException(
        'Supply one reviewed --expect-plan SHA-256 digest on make apply.',
      );
    }
    final sources = local.multiOption('spec');
    if (sources.length > 1 || sources.any((path) => path.trim().isEmpty)) {
      throw const FormatException('Supply --spec once with one draft path.');
    }
    final source = sources.firstOrNull;
    _requireCount(
      local.rest,
      source == null ? 2 : 1,
      source == null
          ? 'make TYPE NAME [--var KEY=VALUE] [--journal]'
          : 'make feature --spec FILE [--var KEY=VALUE] [--journal]',
    );
    final type = local.rest.first;
    if (type == 'list') {
      throw const FormatException('Use make list without a generator name.');
    }
    if (source != null && type != 'feature') {
      throw const FormatException('--spec applies to the feature generator.');
    }
    final variables = <String, String>{};
    for (final assignment in local.multiOption('var')) {
      final separator = assignment.indexOf('=');
      if (separator < 1) {
        throw const FormatException('Expected --var KEY=VALUE.');
      }
      final key = assignment.substring(0, separator);
      if (variables.containsKey(key)) {
        throw FormatException('Repeated variable: $key');
      }
      variables[key] = assignment.substring(separator + 1);
    }
    final config = _effectiveConfig(project);
    final spec = source == null
        ? null
        : FeatureService(project).captureDraft(source);
    final profile = spec?['profile'];
    final profileVersion = spec?['profile_version'];
    if ((profile != null && profile != config['profile']) ||
        (profileVersion != null &&
            profileVersion != config['profile_version'])) {
      throw const FormatException(
        'The feature specification profile must match the effective generator profile.',
      );
    }
    final name = spec == null ? local.rest[1] : spec['name']! as String;
    final generation = GenerationService(project.root, config)
      ..checkRequirements(type);
    final bound = await CoreBindings(project, config).resolve(type, variables);
    final files = generation.render(type, name, variables: bound);
    final result = await _apply(
      project,
      config,
      files,
      dryRun,
      journal: local.flag('journal'),
      validateStage: generation.stageValidator(type),
      reviewPlan: (digests) {
        // Bind the approved effects, without persisting variable values or
        // template bodies. CreateFiles.preflight orders paths deterministically.
        final plan = {
          'operation': 'make',
          'schema_version': 1,
          'project': project.path,
          'profile': generation.profile,
          'profile_version': config['profile_version'],
          'type': type,
          'name': name,
          'journal': local.flag('journal'),
          if (spec != null)
            'draft': {'path': spec['path'], 'sha256': spec['sha256']},
          'sha256': digests,
        };
        final digest = sha256.convert(utf8.encode(jsonEncode(plan))).toString();
        if (approvals.isNotEmpty && approvals.single != digest) {
          throw const FormatException(
            'Generation no longer matches the reviewed make plan.',
          );
        }
        return digest;
      },
    );
    return spec == null || result.code != 0
        ? result
        : _Result.ok({
            ...result.data,
            'feature_specification': spec,
            'generation_scope': 'scaffold',
            'verification': 'pending',
          });
  }

  Future<_Result> _validate(Project project, List<String> arguments) async {
    final parser = ArgParser()
      ..addFlag('fast', negatable: false)
      ..addFlag('deep', negatable: false)
      ..addFlag('changed-only', negatable: false);
    final local = parser.parse(arguments);
    _requireCount(local.rest, 0, 'validate [--fast | --deep] [--changed-only]');
    final changedOnly = local.flag('changed-only');
    final deep = local.flag('deep');
    if (deep && local.flag('fast')) {
      throw const FormatException('--fast and --deep are mutually exclusive.');
    }
    if (deep && changedOnly) {
      throw const FormatException('--changed-only requires fast validation.');
    }
    final guidance = GuidanceService(project.root, _effectiveConfig(project));
    final changes = changedOnly
        ? await MaintenanceService(project).validationChanges()
        : null;
    if (changes?.status == 'unavailable') {
      return _Result.error(
        4,
        'partial',
        'Git change evidence is unavailable.',
        {'mode': 'fast', 'findings': [], 'change_set': changes!.summary},
      );
    }
    final findings = guidance.validate(changes: changes);
    final failed = findings.any(
      (item) => item['status'] == 'failed' && item['severity'] == 'error',
    );
    final pending = findings.any(
      (item) => item['status'] == 'pending' && item['severity'] == 'error',
    );
    final checks = ProjectChecks(project);
    final syntax = deep ? checks.dartSyntax() : null;
    final secrets = deep ? checks.secrets() : null;
    final data = {
      'mode': deep ? 'deep' : 'fast',
      'findings': findings,
      if (changes != null) 'change_set': changes.summary,
      if (deep) 'dart_syntax': syntax,
      if (deep) 'secret_scan': secrets,
      if (deep)
        'missing_evidence': [
          'Resolved application analysis, behavioral tests and complete acceptance evidence.',
        ],
    };
    if (failed || _hasFindings(syntax) || _hasFindings(secrets)) {
      return _Result.error(
        3,
        'validation_failed',
        'One or more project checks failed.',
        data,
      );
    }
    if (pending || deep || changes?.status == 'partial') {
      return _Result.error(
        4,
        'partial',
        'Required verification evidence is missing.',
        data,
      );
    }
    return _Result.ok(data);
  }

  Future<_Result> _localization(
    Project project,
    List<String> arguments,
    bool dryRun,
  ) async {
    final service = LocalizationService(project);
    if (arguments.firstOrNull == 'add') {
      return _addLocalization(project, service, arguments.skip(1), dryRun);
    }
    if (arguments.firstOrNull == 'review-translation' ||
        arguments.firstOrNull == 'apply-translation') {
      return _localizationTranslation(project, service, arguments, dryRun);
    }
    if (arguments case ['inspect-refresh', final id]) {
      try {
        final capture = await service.captureGeneration();
        final report = capture.evidence['untranslated_report_file'] as String?;
        String destination(String name) => capture.outputDirectory == '.'
            ? name
            : '${capture.outputDirectory}/$name';
        final data = inspectLocalizationRefresh(
          project,
          id,
          destination(capture.outputFile),
          [...capture.outputNames.map(destination), if (report != null) report],
          _protectedPaths(_effectiveConfig(project)),
          untranslatedReport: report,
        );
        return data['status'] == 'passed'
            ? _Result.ok(data)
            : _Result.error(
                4,
                'partial',
                'Review the refresh evidence before manual recovery.',
                data,
              );
      } on LocalizationGenerationIncomplete {
        return _Result.error(
          4,
          'partial',
          'A complete configured ARB inventory is required to identify localization outputs.',
        );
      }
    }
    if (arguments.firstOrNull == 'generate') {
      return _generateLocalization(project, service, arguments.skip(1));
    }
    if (arguments.firstOrNull == 'extract' ||
        arguments.firstOrNull == 'scaffold') {
      return _localizationDraft(project, service, arguments, dryRun);
    }
    const scopeUsage = 'l10n unused|hardcoded --path FILE [--path FILE ...]';
    final data = switch (arguments) {
      ['missing'] => await service.missing(),
      ['missing', '--include-untranslated'] => await service.missing(
        includeUntranslated: true,
      ),
      ['missing', '--include-inherited'] => await service.missing(
        includeInherited: true,
      ),
      ['missing', '--include-inherited', '--include-untranslated'] ||
      [
        'missing',
        '--include-untranslated',
        '--include-inherited',
      ] => await service.missing(
        includeInherited: true,
        includeUntranslated: true,
      ),
      ['duplicates', ...final options] => await () async {
        final local =
            (ArgParser()
                  ..addOption(
                    'adapter',
                    allowed: ['flutter-arb', 'easy-localization-json'],
                    defaultsTo: 'flutter-arb',
                  )
                  ..addFlag('include-values', negatable: false))
                .parse(options);
        final includeValues = local.flag('include-values');
        if (local.option('adapter') == 'easy-localization-json') {
          return service.duplicatesEasyLocalizationJson(
            local.rest,
            includeValues: includeValues,
          );
        }
        _requireCount(local.rest, 0, 'l10n duplicates [--include-values]');
        return service.duplicates(includeValues: includeValues);
      }(),
      ['validate'] => await service.validate(),
      [final String operation, ...final options]
          when operation == 'unused' || operation == 'hardcoded' =>
        await () {
          final local =
              (ArgParser()..addMultiOption('path', splitCommas: false)).parse(
                options,
              );
          _requireCount(
            local.rest,
            0,
            'l10n $operation --path FILE [--path FILE ...]',
          );
          final paths = local.multiOption('path');
          return operation == 'unused'
              ? service.unused(paths)
              : inspectHardcodedFlutterStrings(project, paths);
        }(),
      ['audit', ...final options] => () {
        final local =
            (ArgParser()
                  ..addOption(
                    'adapter',
                    allowed: ['flutter-arb', 'easy-localization-json'],
                    defaultsTo: 'flutter-arb',
                  )
                  ..addFlag('check-placeholders', negatable: false))
                .parse(options);
        if (local.rest.length < 2) {
          throw const FormatException(
            'Usage: l10n audit [--adapter ADAPTER] [--check-placeholders] SOURCE TARGET [TARGET...]',
          );
        }
        final [source, ...targets] = local.rest;
        final jsonAdapter = local.option('adapter') == 'easy-localization-json';
        final placeholders = local.flag('check-placeholders');
        if (placeholders && !jsonAdapter) {
          throw const FormatException(
            '--check-placeholders requires the easy-localization-json adapter.',
          );
        }
        return jsonAdapter
            ? service.auditEasyLocalizationJson(
                source,
                targets,
                checkPlaceholders: placeholders,
              )
            : service.audit(source, targets);
      }(),
      _ => throw const FormatException(
        'Usage: devkit l10n add KEY FILE | scaffold TARGET OUTPUT | review-translation TARGET KEY FILE [--expect-plan SHA] | apply-translation TARGET KEY FILE --expect-plan SHA | inspect-refresh ID | extract KEY OUTPUT --path FILE --line N --column N | generate --flutter-sdk DIR [--preview | --expect-plan SHA] | missing [--include-untranslated] [--include-inherited] | duplicates [--adapter ADAPTER] [--include-values] [FILE...] | validate | audit [--adapter ADAPTER] [--check-placeholders] SOURCE TARGET [TARGET...] | $scopeUsage',
      ),
    };
    final coverage = data['adapter'] == 'easy-localization-json'
        ? 'JSON localization'
        : 'ARB';
    return switch (data['status']) {
      'failed' => _Result.error(
        3,
        'validation_failed',
        '$coverage coverage checks failed.',
        data,
      ),
      'review_required' => _Result.error(
        4,
        'partial',
        arguments.firstOrNull == 'hardcoded'
            ? 'Flutter string candidates or coverage gaps require review.'
            : '$coverage findings require review.',
        data,
      ),
      _ => _Result.ok(data),
    };
  }

  Future<_Result> _localizationTranslation(
    Project project,
    LocalizationService service,
    List<String> arguments,
    bool dryRun,
  ) async {
    final apply = arguments.first == 'apply-translation' && !dryRun;
    final local = (ArgParser()..addOption('expect-plan')).parse(
      arguments.skip(1),
    );
    _requireCount(
      local.rest,
      3,
      'l10n ${arguments.first} TARGET KEY FILE [--expect-plan SHA]',
    );
    final [target, key, candidate] = local.rest;
    final expected = local.option('expect-plan');
    if (apply && expected == null) {
      return _Result.error(
        7,
        'approval_required',
        'Review the translation first, then supply its plan digest.',
      );
    }
    if (expected != null && !_sha256Digest.hasMatch(expected)) {
      throw const FormatException('Supply a reviewed SHA-256 plan digest.');
    }
    final captured = await service.reviewTranslation(target, key, candidate);
    final writer = ConfigEditWriter.forLocalization(project, target);
    List<String> protections() => _protectedPaths(_effectiveConfig(project));
    if (writer.protectsReplacement(protections())) {
      throw const FormatException(
        'The target ARB or private recovery storage overlaps a protected path.',
      );
    }
    final plan = captured.evidence;
    final digest = sha256.convert(utf8.encode(jsonEncode(plan))).toString();
    if (expected != null && expected != digest) {
      throw const FormatException(
        'The translation no longer matches the reviewed plan.',
      );
    }
    final evidence = {...plan, 'plan_sha256': digest};
    if (!apply) return _Result.ok({...evidence, 'status': 'reviewed'});

    if (!ConfigEditWriter.isSupported) {
      return _Result.error(
        5,
        'unavailable',
        'Target ARB replacement is supported on Linux, macOS and Windows.',
        evidence,
      );
    }
    try {
      final backup = await writer.replace(
        originalBytes: captured.originalBytes,
        candidateBytes: captured.replacementBytes,
        recheck: () {
          final currentProtections = protections();
          service.verifyTranslationInputs(plan);
          return currentProtections;
        },
      );
      return _Result.ok({...evidence, 'status': 'applied', 'backup': backup});
    } on ConfigEditWriteFailure catch (error) {
      final backup = error.backupPath;
      return _Result.error(
        backup == null ? 6 : 4,
        'localization_translation_failed',
        error.reason,
        {...evidence, if (backup != null) 'backup': backup},
      );
    }
  }

  Future<_Result> _localizationDraft(
    Project project,
    LocalizationService service,
    List<String> arguments,
    bool dryRun,
  ) async {
    final extract = arguments.first == 'extract';
    final parser = ArgParser()..addOption('expect-plan');
    if (extract) {
      parser
        ..addOption('path')
        ..addOption('line')
        ..addOption('column');
    }
    final local = parser.parse(arguments.skip(1));
    _requireCount(
      local.rest,
      2,
      extract
          ? 'l10n extract KEY OUTPUT --path FILE --line N --column N [--dry-run | --expect-plan SHA]'
          : 'l10n scaffold TARGET OUTPUT [--dry-run | --expect-plan SHA]',
    );
    final [input, output] = local.rest;
    final Future<({String text, Map<String, Object?> evidence})> Function()
    prepare;
    if (extract) {
      final path = local.option('path');
      final line = int.tryParse(local.option('line') ?? '');
      final column = int.tryParse(local.option('column') ?? '');
      if (path == null ||
          line == null ||
          line < 1 ||
          column == null ||
          column < 1) {
        throw const FormatException(
          'Specify an exact Dart path, line and column.',
        );
      }
      prepare = () => service.prepareExtraction(input, path, line, column);
    } else {
      prepare = () => service.prepareUntranslatedDraft(input);
    }
    if (p.posix.extension(output).toLowerCase() != '.json') {
      throw const FormatException('Specify a project-local JSON draft path.');
    }
    validateRelativePath(output);
    final expected = local.option('expect-plan');
    if (!dryRun && expected == null) {
      return _Result.error(
        7,
        'approval_required',
        'Preview the draft with --dry-run, then supply its reviewed plan digest.',
      );
    }
    if (expected != null && !_sha256Digest.hasMatch(expected)) {
      throw const FormatException('Supply a reviewed SHA-256 plan digest.');
    }

    final draft = await prepare();
    final plan = {...draft.evidence, 'output': output};
    final digest = sha256.convert(utf8.encode(jsonEncode(plan))).toString();
    if (expected != null && expected != digest) {
      throw const FormatException(
        'The ARB draft no longer matches the reviewed plan.',
      );
    }
    final published = await _apply(
      project,
      _effectiveConfig(project),
      {output: draft.text},
      dryRun,
      journal: true,
    );
    if (published.code != 0) return published;
    return _Result.ok({
      ...published.data,
      ...plan,
      'plan_sha256': digest,
      'status': dryRun ? 'proposed' : 'created',
    });
  }

  Future<_Result> _generateLocalization(
    Project project,
    LocalizationService service,
    Iterable<String> arguments,
  ) async {
    const usage =
        'l10n generate --flutter-sdk DIR [--from-transaction ID [--only-locale-file PATH]] [--preview | --expect-plan SHA]';
    final local =
        (ArgParser()
              ..addFlag('preview', negatable: false)
              ..addOption('expect-plan')
              ..addOption('from-transaction')
              ..addOption('only-locale-file')
              ..addOption('flutter-sdk'))
            .parse(arguments);
    _requireCount(local.rest, 0, usage);
    final sdk = local.option('flutter-sdk');
    final preview = local.flag('preview');
    final prior = local.option('from-transaction');
    final selected = local.option('only-locale-file');
    if (selected != null && (prior == null || selected.isEmpty)) {
      throw const FormatException(
        '--only-locale-file requires a generated locale path and --from-transaction.',
      );
    }
    final expected = local.option('expect-plan');
    if (sdk == null ||
        !p.isAbsolute(sdk) ||
        (preview && expected != null) ||
        (!preview && !_sha256Digest.hasMatch(expected ?? ''))) {
      throw const FormatException(
        'Specify an absolute Flutter SDK directory and either --preview or a reviewed --expect-plan digest.',
      );
    }
    try {
      final capture = await service.captureGeneration();
      final report = capture.evidence['untranslated_report_file'] as String?;
      final output = capture.outputDirectory;
      final basename = output == '.'
          ? p.basename(project.path)
          : p.posix.basename(output);
      final expectedNames = capture.outputNames;
      String destination(String name) => output == '.' ? name : '$output/$name';
      final destinations = [
        ...expectedNames.map(destination),
        if (report != null) report,
      ];
      final entrypoint = destination(capture.outputFile);
      CreateFiles approvedDestinations() {
        final paths = _protectedPaths(_effectiveConfig(project));
        _ensureJournalAllowed(paths);
        final changes = CreateFiles(project, protectedPaths: paths);
        changes.preflight(destinations, publishLast: entrypoint);
        return changes;
      }

      Map<String, List<int>> publication(String id) =>
          captureLocalizationPublication(
            project,
            id,
            destinations,
            _protectedPaths(_effectiveConfig(project)),
          );

      Map<String, String> hashes(Map<String, List<int>> files) => {
        for (final entry in files.entries)
          entry.key: sha256.convert(entry.value).toString(),
      };

      if (selected != null &&
          (selected == entrypoint ||
              selected == report ||
              !destinations.contains(selected))) {
        throw const FormatException(
          'Select an exact configured locale output path.',
        );
      }
      final published = prior == null ? null : publication(prior);
      final baseline = published == null ? null : hashes(published);
      if (!preview && prior == null) approvedDestinations();
      final staged = await stageFlutterLocalization(
        sdkRoot: sdk,
        options: capture.projectedOptions,
        catalogs: capture.catalogs,
        outputBasename: basename,
        expectedFiles: expectedNames,
        newline: capture.evidence['pubspec_line_ending'] == 'crlf'
            ? '\r\n'
            : '\n',
        includeUntranslatedReport: report != null,
      );
      final generated = {
        for (final entry in staged.files.entries)
          destination(entry.key): entry.value,
        if (report != null) report: staged.untranslatedReport!,
      };
      final files = selected == null
          ? generated
          : selectLocalizationRefresh(
              baseline: published!,
              generated: generated,
              entrypoint: entrypoint,
              selected: selected,
              untranslatedReport: report,
            );
      final digests = hashes(files);
      final allGenerated = selected == null ? null : hashes(generated);
      final plan = {
        ...capture.evidence,
        'scope': prior == null
            ? 'isolated_flutter_generation'
            : 'reviewed_flutter_regeneration',
        if (baseline != null) ...{
          'from_transaction': prior,
          'replacement_scope': selected == null
              ? 'single_locale_only'
              : 'selected_locale_only',
          if (allGenerated != null) ...{
            'selected_locale_file': selected,
            'generated_files': allGenerated,
            'remaining_files': [
              for (final path in baseline.keys)
                if (digests[path] != allGenerated[path]) path,
            ],
          },
          'baseline_files': baseline,
          'changed_files': [
            for (final path in baseline.keys)
              if (baseline[path] != digests[path]) path,
          ],
        },
        'dart_sha256': staged.dartDigest,
        'tool_sha256': staged.toolDigest,
        'output_directory': output,
        'files': digests,
      };
      final planDigest = sha256
          .convert(utf8.encode(jsonEncode(plan)))
          .toString();
      final evidence = {...plan, 'plan_sha256': planDigest};
      if (preview && prior == null) {
        return _Result.ok({...evidence, 'status': 'previewed'});
      }
      if (!preview && expected != planDigest) {
        throw const FormatException(
          'Localization output no longer matches the reviewed plan digest.',
        );
      }
      Future<void> verifyInputs() async {
        final current = await service.captureGeneration();
        if (current.outputDirectory != output ||
            current.outputFile != capture.outputFile ||
            jsonEncode(current.evidence) != jsonEncode(capture.evidence)) {
          throw const FormatException(
            'Localization inputs changed during generation.',
          );
        }
      }

      await verifyInputs();
      if (prior != null) {
        if (jsonEncode(hashes(publication(prior))) != jsonEncode(baseline)) {
          throw const FormatException(
            'The publication changed during generation.',
          );
        }
        if (preview) return _Result.ok({...evidence, 'status': 'previewed'});
        if (!ConfigEditWriter.isSupported) {
          return _Result.error(
            5,
            'unavailable',
            'Locale refresh requires Linux, macOS or Windows.',
          );
        }
        try {
          final refresh = await refreshLocalizationPublication(
            project: project,
            transactionId: prior,
            planDigest: planDigest,
            entrypoint: entrypoint,
            files: files,
            baselineHashes: baseline!,
            recheck: () {
              service.verifyGenerationInputs(capture.evidence);
              return _protectedPaths(_effectiveConfig(project));
            },
            verifyInputs: verifyInputs,
            untranslatedReport: report,
          );
          return _Result.ok({
            ...evidence,
            'status': 'refreshed',
            'backup': refresh.backup,
            'transaction_id': refresh.transactionId,
          });
        } on ConfigEditWriteFailure catch (failure) {
          return _Result.error(
            6,
            'localization_refresh_failed',
            failure.reason,
          );
        } on LocalizationRefreshFailure catch (failure) {
          return _Result.error(
            4,
            'journal_incomplete',
            'Inspect the incomplete refresh receipt and current output before recovery.',
            {
              'transaction_id': failure.transactionId,
              if (failure.backup != null) 'backup': failure.backup,
            },
          );
        }
      }
      final changes = approvedDestinations();
      final journal = CreateJournal(project);
      final transaction = journal.begin(digests);
      try {
        changes.applyBytes(
          files,
          publishLast: entrypoint,
          onCreated: transaction.markCreated,
        );
      } on WriteFailure catch (error) {
        throw WriteFailure(
          error.path,
          error.created,
          error.reason,
          transactionId: transaction.id,
        );
      } on FormatException catch (error) {
        return _Result.error(2, 'write_conflict', error.message, {
          'transaction_id': transaction.id,
        });
      }
      try {
        final paths = journal.inspect(transaction.id)['paths'] as List;
        if (paths.length != digests.length ||
            paths.cast<Map>().any(
              (path) =>
                  path['recorded_created'] != true ||
                  path['status'] != 'matches',
            )) {
          return _Result.error(
            4,
            'journal_incomplete',
            'Published localization files did not match the reviewed output.',
            {'transaction_id': transaction.id},
          );
        }
        transaction.complete();
      } on Exception catch (error) {
        if (error is! FileSystemException && error is! FormatException) rethrow;
        return _Result.error(
          4,
          'journal_incomplete',
          'The localization transaction could not be finalized.',
          {'transaction_id': transaction.id},
        );
      }
      return _Result.ok({
        ...evidence,
        'status': 'published',
        'transaction_id': transaction.id,
      });
    } on LocalizationGenerationIncomplete {
      return _Result.error(
        4,
        'partial',
        'A complete configured ARB inventory is required for localization generation.',
      );
    } on LocalizationGeneratorUnavailable {
      return _Result.error(
        5,
        'unavailable',
        'A prepared Flutter SDK with a cached tool snapshot is required.',
      );
    } on LocalizationGenerationFailure catch (failure) {
      return _Result.error(4, 'partial', failure.reason);
    }
  }

  Future<_Result> _addLocalization(
    Project project,
    LocalizationService service,
    Iterable<String> arguments,
    bool dryRun,
  ) async {
    final local =
        (ArgParser()
              ..addOption('expect-configuration')
              ..addOption('expect-baseline')
              ..addOption('expect-candidate'))
            .parse(arguments);
    _requireCount(
      local.rest,
      2,
      'l10n add KEY FILE [--dry-run | --expect-configuration SHA --expect-baseline SHA --expect-candidate SHA]',
    );
    final expected = {
      'configuration_sha256': local.option('expect-configuration'),
      'baseline_sha256': local.option('expect-baseline'),
      'candidate_sha256': local.option('expect-candidate'),
    };
    final checksDigests = expected.values.any((digest) => digest != null);
    if (!dryRun && !checksDigests) {
      return _Result.error(
        7,
        'approval_required',
        'Preview the addition with --dry-run, then supply all three reviewed SHA-256 digests.',
      );
    }
    if (checksDigests &&
        !expected.values.every(
          (digest) => _sha256Digest.hasMatch(digest ?? ''),
        )) {
      throw const FormatException('Supply all three reviewed SHA-256 digests.');
    }

    final [key, candidate] = local.rest;
    final config = _effectiveConfig(project);
    final captured = service.previewAdd(key, candidate);
    void verify(Map<String, Object?> evidence) {
      if (checksDigests &&
          expected.entries.any((entry) => evidence[entry.key] != entry.value)) {
        throw const FormatException(
          'Localization addition no longer matches the reviewed digests.',
        );
      }
    }

    verify(captured.evidence);
    final writer = ConfigEditWriter.forLocalization(
      project,
      captured.sourcePath,
    );
    if (writer.protectsReplacement(_protectedPaths(config))) {
      throw const FormatException(
        'The source ARB or private recovery storage overlaps a protected path.',
      );
    }
    final evidence = {
      ...captured.evidence,
      'status': 'proposed',
      'dry_run': dryRun,
    };
    if (dryRun) return _Result.ok(evidence);
    if (!ConfigEditWriter.isSupported) {
      return _Result.error(
        5,
        'unavailable',
        'Source ARB replacement is supported on Linux, macOS and Windows.',
        evidence,
      );
    }

    try {
      final backup = await writer.replace(
        originalBytes: captured.baselineBytes,
        candidateBytes: captured.replacementBytes,
        recheck: () {
          final protections = _protectedPaths(_effectiveConfig(project));
          final current = service.previewAdd(key, candidate);
          verify(current.evidence);
          if (current.sourcePath != captured.sourcePath ||
              current.evidence['configuration_path'] !=
                  evidence['configuration_path'] ||
              current.evidence['replacement_sha256'] !=
                  evidence['replacement_sha256']) {
            throw const FormatException(
              'Localization addition no longer matches the reviewed destination.',
            );
          }
          return protections;
        },
      );
      return _Result.ok({...evidence, 'status': 'applied', 'backup': backup});
    } on ConfigEditWriteFailure catch (error) {
      final backup = error.backupPath;
      return _Result.error(
        backup == null ? 6 : 4,
        'localization_add_failed',
        error.reason,
        {...evidence, if (backup != null) 'backup': backup},
      );
    }
  }

  _Result _security(Project project, List<String> arguments) {
    const syntax = 'security secrets [--path PATH]';
    if (arguments.isEmpty || arguments.first != 'secrets') {
      throw const FormatException('Usage: devkit $syntax');
    }
    final local = (ArgParser()..addMultiOption('path', splitCommas: false))
        .parse(arguments.skip(1).toList());
    _requireCount(local.rest, 0, syntax);
    final data = ProjectChecks(project)
        .secrets(roots: local.multiOption('path'));
    if (_hasFindings(data)) {
      return _Result.error(
        3,
        'validation_failed',
        'Potential secrets detected.',
        data,
      );
    }
    if ((data['skipped'] as List).isNotEmpty) {
      return _Result.error(
        4,
        'partial',
        'Some paths could not be scanned.',
        data,
      );
    }
    return _Result.ok(data);
  }

  Future<_Result> _workflow(Project project, List<String> arguments) async {
    const syntax = 'workflow validate | run FILE';
    _requireCount(arguments, 2, syntax);
    if (!['validate', 'run'].contains(arguments.first)) {
      throw const FormatException('Usage: devkit $syntax');
    }
    const actions = {
      'config.validate',
      'rules.validate',
      'feature.inspect',
      'security.secrets',
    };
    final source = File(project.resolve(arguments[1]));
    if (!source.existsSync()) {
      throw const FormatException('Workflow file was not found.');
    }
    final plan = WorkflowPlan.fromDocument(
      readYamlObject(source),
      allowedActions: actions,
    );
    if (arguments.first == 'validate') {
      return _Result.ok({'steps': plan.orderedIds});
    }
    final steps = await plan.run((action, input) async {
      final _Result result;
      switch (action) {
        case 'config.validate':
          if (input.isNotEmpty) {
            throw const FormatException('This action takes no input.');
          }
          result = _validateConfiguration(project, _effectiveConfig(project));
        case 'rules.validate':
          if (input.isNotEmpty) {
            throw const FormatException('This action takes no input.');
          }
          result = await _validate(project, ['--fast']);
        case 'feature.inspect':
          final scope = input['scope'];
          final name = input['name'];
          if (scope is! String || name is! String || input.length != 2) {
            throw const FormatException('Feature scope and name are required.');
          }
          result = _Result.ok(FeatureService(project).inspect(scope, name));
        case 'security.secrets':
          if (input.isNotEmpty) {
            throw const FormatException('This action takes no input.');
          }
          result = _security(project, ['secrets']);
        default:
          throw const FormatException('Unsupported action.');
      }
      return {
        'status': switch (result.code) {
          0 => 'ok',
          4 => 'partial',
          _ => 'failed',
        },
        'data': result.data,
      };
    });
    final data = {'steps': steps};
    if (steps.any((step) => step['status'] == 'failed')) {
      return _Result.error(
        3,
        'validation_failed',
        'One or more workflow steps failed.',
        data,
      );
    }
    if (steps.any((step) => step['status'] != 'ok')) {
      return _Result.error(
        4,
        'partial',
        'One or more workflow steps remain incomplete.',
        data,
      );
    }
    return _Result.ok(data);
  }

  bool _hasFindings(Map<String, Object?>? result) =>
      (result?['findings'] as List?)?.isNotEmpty ?? false;

  Future<_Result> _feature(
    Project project,
    List<String> arguments,
    bool dryRun,
  ) async {
    const syntax =
        'feature import FILE | list | inspect SCOPE NAME | edit SCOPE NAME FILE | spec | plan SCOPE NAME | context SCOPE NAME | prompt SCOPE NAME | resume SCOPE NAME | pending | export SCOPE NAME';
    if (arguments.isEmpty) throw const FormatException('Usage: devkit $syntax');
    final service = FeatureService(project);
    if (arguments.first == 'spec') {
      return _featureSpec(project, service, arguments.skip(1).toList(), dryRun);
    }
    if (arguments.first == 'edit') {
      return _editFeature(project, service, arguments.skip(1), dryRun);
    }
    final config = _effectiveConfig(project);
    switch (arguments.first) {
      case 'import':
        _requireCount(arguments, 2, 'feature import FILE');
        return _apply(
          project,
          config,
          service.importSpec(arguments[1]),
          dryRun,
        );
      case 'list':
        _requireCount(arguments, 1, 'feature list');
        return _Result.ok({'features': service.list()});
      case 'inspect':
        _requireCount(arguments, 3, 'feature inspect SCOPE NAME');
        return _Result.ok(service.inspect(arguments[1], arguments[2]));
      case 'pending':
        _requireCount(arguments, 1, 'feature pending');
        return _Result.ok({'enhancements': service.pending()});
      case 'export' || 'plan' || 'context' || 'prompt' || 'resume':
        final action = arguments.first;
        final parser = ArgParser()..addOption('max-bytes', defaultsTo: '32768');
        if (action == 'export') {
          parser.addFlag('include-decisions', negatable: false);
        }
        if (action == 'resume') parser.addOption('expect-source');
        final local = parser.parse(arguments.skip(1).toList());
        _requireCount(
          local.rest,
          2,
          'feature $action SCOPE NAME [--max-bytes N]'
          '${switch (action) {
            'export' => ' [--include-decisions]',
            'resume' => ' [--expect-source SHA]',
            _ => '',
          }}',
        );
        final limit = int.tryParse(local.option('max-bytes')!);
        if (limit == null || limit < 1) {
          throw const FormatException(
            '--max-bytes must be a positive integer.',
          );
        }
        final handoff = HandoffService(project);
        final scope = local.rest[0];
        final name = local.rest[1];
        return _Result.ok(switch (action) {
          'plan' => handoff.plan(
            scope,
            name,
            maxBytes: limit,
            effectiveProfile: (
              id: config['profile'] as String,
              version: config['profile_version'] as String?,
            ),
          ),
          'context' => handoff.context(scope, name, maxBytes: limit),
          'prompt' => handoff.prompt(scope, name, maxBytes: limit),
          'resume' => handoff.resume(
            scope,
            name,
            maxBytes: limit,
            expectedSource: local.option('expect-source'),
          ),
          _ => handoff.build(
            scope,
            name,
            maxBytes: limit,
            includeDecisions: local.flag('include-decisions'),
          ),
        });
      default:
        throw const FormatException('Usage: devkit $syntax');
    }
  }

  Future<_Result> _editFeature(
    Project project,
    FeatureService service,
    Iterable<String> arguments,
    bool dryRun,
  ) async {
    final local =
        (ArgParser()
              ..addOption('expect-baseline')
              ..addOption('expect-candidate'))
            .parse(arguments);
    _requireCount(
      local.rest,
      3,
      'feature edit SCOPE NAME FILE [--dry-run | --expect-baseline SHA --expect-candidate SHA]',
    );
    final expectedBaseline = local.option('expect-baseline');
    final expectedCandidate = local.option('expect-candidate');
    if (!dryRun && expectedBaseline == null && expectedCandidate == null) {
      return _Result.error(
        7,
        'approval_required',
        'Preview the edit with --dry-run, then supply both reviewed SHA-256 digests.',
      );
    }
    final checksDigests = expectedBaseline != null || expectedCandidate != null;
    if (checksDigests &&
        (!_sha256Digest.hasMatch(expectedBaseline ?? '') ||
            !_sha256Digest.hasMatch(expectedCandidate ?? ''))) {
      throw const FormatException('Supply both reviewed SHA-256 digests.');
    }
    final [scope, name, candidate] = local.rest;
    final captured = service.captureEdit(
      scope,
      name,
      candidate,
      protectedPaths: _protectedPaths(_effectiveConfig(project)),
    );
    void verify(Map<String, Object?> evidence) {
      if (checksDigests &&
          (evidence['baseline_sha256'] != expectedBaseline ||
              evidence['candidate_sha256'] != expectedCandidate)) {
        throw const FormatException(
          'Feature edit no longer matches the reviewed digests.',
        );
      }
    }

    verify(captured.evidence);
    final evidence = {...captured.evidence, 'dry_run': dryRun};
    if (dryRun || evidence['status'] == 'unchanged') {
      return _Result.ok(evidence);
    }
    if (!ConfigEditWriter.isSupported) {
      return _Result.error(
        5,
        'unavailable',
        'Feature replacement is supported on Linux, macOS and Windows.',
        evidence,
      );
    }
    try {
      final backup = await ConfigEditWriter.forFeature(project, scope, name)
          .replace(
            originalBytes: captured.baselineBytes,
            candidateBytes: captured.candidateBytes,
            recheck: () {
              final protections = _protectedPaths(_effectiveConfig(project));
              verify(
                service.previewEdit(
                  scope,
                  name,
                  candidate,
                  protectedPaths: protections,
                ),
              );
              return protections;
            },
          );
      return _Result.ok({...evidence, 'status': 'applied', 'backup': backup});
    } on ConfigEditWriteFailure catch (error) {
      final backup = error.backupPath;
      return _Result.error(
        backup == null ? 6 : 4,
        'feature_edit_failed',
        error.reason,
        {...evidence, if (backup != null) 'backup': backup},
      );
    }
  }

  Future<_Result> _featureSpec(
    Project project,
    FeatureService service,
    List<String> arguments,
    bool dryRun,
  ) async {
    switch (arguments.firstOrNull) {
      case 'validate':
        return switch (arguments.length) {
          2 => _Result.ok(service.validateDraft(arguments[1])),
          3 => _Result.ok(service.validateStored(arguments[1], arguments[2])),
          _ => throw const FormatException(
            'Usage: devkit feature spec validate FILE | SCOPE NAME',
          ),
        };
      case 'migrate':
        const syntax = 'feature spec migrate FILE OUTPUT [--to VERSION]';
        final local = (ArgParser()..addOption('to', defaultsTo: '2')).parse(
          arguments.skip(1),
        );
        _requireCount(local.rest, 2, syntax);
        final targetVersion = switch (local.option('to')) {
          '2' => 2,
          '3' => 3,
          '4' => 4,
          '5' => 5,
          '6' => 6,
          '7' => 7,
          '8' => 8,
          '9' => 9,
          '10' => 10,
          '11' => 11,
          '12' => 12,
          _ => throw const FormatException(
            'Expected feature migration target 2 through 12.',
          ),
        };
        return _apply(
          project,
          _effectiveConfig(project),
          service.migrate(
            local.rest[0],
            local.rest[1],
            targetVersion: targetVersion,
          ),
          dryRun,
        );
      default:
        throw const FormatException(
          'Usage: devkit feature spec validate FILE | SCOPE NAME | migrate FILE OUTPUT [--to VERSION]',
        );
    }
  }

  Future<_Result> _core(
    Project project,
    List<String> arguments,
    bool dryRun,
  ) async {
    const syntax =
        'core discover | validate | graph [--snapshot ID] | find SYMBOL | inspect NAME_OR_ID | usage NAME_OR_ID | index ID [--include-graph] | snapshots | diff OLD NEW';
    if (arguments.isEmpty) throw const FormatException('Usage: devkit $syntax');
    final verb = arguments.first;
    final snapshots = CoreSnapshots(project);
    if (verb == 'inspect' || verb == 'usage') {
      if (arguments.length != 2 || arguments.last.trim().isEmpty) {
        throw FormatException('Usage: devkit core $verb NAME_OR_ID');
      }
      final query = arguments.last;
      final usage = verb == 'usage';
      final discovery = await _readScopedDiscovery(
        project,
        usageQuery: usage ? query : null,
      );
      return _inspectionResult(
        usage
            ? ProjectInspection.usage(discovery, query)
            : ProjectInspection.lookup(
                discovery,
                query,
                includeContracts: true,
              ),
      );
    }
    if (verb == 'graph') {
      final local =
          (ArgParser()
                ..addOption('snapshot')
                ..addFlag('check-current', negatable: false)
                ..addFlag('check-analyzer-inputs', negatable: false))
              .parse(arguments.skip(1).toList());
      _requireCount(
        local.rest,
        0,
        'core graph [--snapshot ID [--check-current] [--check-analyzer-inputs]]',
      );
      final id = local.option('snapshot');
      final checkCurrent = local.flag('check-current');
      final checkAnalyzerInputs = local.flag('check-analyzer-inputs');
      if (id == null && checkCurrent) {
        throw const FormatException('--check-current requires --snapshot.');
      }
      if (id == null && checkAnalyzerInputs) {
        throw const FormatException(
          '--check-analyzer-inputs requires --snapshot.',
        );
      }
      if (id == null) return _dependencyGraph(project);
      final currentGit = checkCurrent
          ? await MaintenanceService(project).graphRevision()
          : null;
      final graph = snapshots.graph(id, currentGit: currentGit);
      final gitComparison = graph['git_comparison'] as Map<String, Object?>?;
      final inputComparison = checkAnalyzerInputs
          ? AnalyzerInputs(
              project,
            ).compareCaptured(graph['analyzer_inputs'] as Map<String, Object?>?)
          : null;
      if (inputComparison != null) {
        graph['analyzer_input_comparison'] = inputComparison;
      }
      final String message;
      if (gitComparison != null &&
          gitComparison['status'] != 'same_revision_clean') {
        message =
            'The captured graph does not have matching clean Git evidence.';
      } else if (inputComparison != null &&
          inputComparison['status'] != 'matching') {
        message = 'Matching captured analyzer input evidence is unavailable.';
      } else if (graph['status'] != 'available') {
        message = 'Some historical graph evidence is unavailable.';
      } else {
        return _Result.ok(graph);
      }
      return _Result.error(4, 'partial', message, graph);
    }
    ArgResults? indexOptions;
    switch (verb) {
      case 'snapshots':
        _effectiveConfig(project);
        _requireCount(arguments, 1, 'core snapshots');
        return _Result.ok({'ids': snapshots.list()});
      case 'diff':
        final local = (ArgParser()..addFlag('include-graph', negatable: false))
            .parse(arguments.skip(1).toList());
        _requireCount(local.rest, 2, 'core diff OLD NEW [--include-graph]');
        final includeGraph = local.flag('include-graph');
        if (!includeGraph) _effectiveConfig(project);
        final report = snapshots.diff(
          local.rest[0],
          local.rest[1],
          includeGraph: includeGraph,
        );
        final graph = report['graph'] as Map<String, Object?>?;
        return graph == null || graph['status'] == 'available'
            ? _Result.ok(report)
            : _Result.error(
                4,
                'partial',
                'Some captured graph comparison evidence is unavailable.',
                report,
              );
      case 'discover':
      case 'validate':
        _requireCount(arguments, 1, syntax);
      case 'find':
        _requireCount(arguments, 2, syntax);
      case 'index':
        indexOptions = (ArgParser()..addFlag('include-graph', negatable: false))
            .parse(arguments.skip(1).toList());
        _requireCount(indexOptions.rest, 1, 'core index ID [--include-graph]');
      default:
        throw const FormatException('Usage: devkit $syntax');
    }
    if (indexOptions != null) {
      return _captureResolvedSnapshot(
        project,
        indexOptions.rest.single,
        dryRun,
        includeGraph: indexOptions.flag('include-graph'),
      );
    }
    final config = _effectiveConfig(project);
    final service = InfrastructureService(project, config);
    final widgets = verb == 'validate' && config.containsKey('api_widget_roles')
        ? WidgetRoleContracts(
            normalizeApiWidgetRoles(config['api_widget_roles']),
          )
        : null;
    final report = widgets == null
        ? await service.discover()
        : await service.discoverForClassContracts(widgets.checks);
    final widgetRoles = widgets?.assess(report);
    if (widgetRoles != null) report['api_widget_roles'] = widgetRoles;
    final findings = (report['findings'] as List).cast<Map>();
    final roles = (report['roles'] as List).cast<Map>();
    if (verb == 'find') {
      final symbols = (report['symbols'] as List)
          .cast<Map>()
          .where((symbol) => symbol['name'] == arguments[1])
          .toList();
      final data = {
        'symbols': symbols,
        'findings': findings,
        'limitations': report['limitations'],
      };
      if (findings.isNotEmpty) {
        return _Result.error(
          4,
          'partial',
          'Some infrastructure could not be resolved.',
          data,
        );
      }
      return _Result.ok(data);
    }
    if (verb == 'validate' &&
        (roles.any((role) => role['status'] != 'resolved') ||
            widgetRoles?.any((role) => role['status'] != 'resolved') == true)) {
      return _Result.error(
        3,
        'validation_failed',
        'One or more infrastructure roles did not resolve.',
        report,
      );
    }
    if (findings.isNotEmpty) {
      return _Result.error(
        4,
        'partial',
        'Some infrastructure could not be resolved.',
        report,
      );
    }
    return _Result.ok(report);
  }

  Future<_Result> _captureBoundResolvedGraph(
    Project project,
    String id,
    String base,
    bool dryRun,
  ) async {
    final sourceSnapshots = SourceSnapshots(project);
    final baseline = sourceSnapshots.inspect(base);
    final source = baseline['snapshot'] as Map<String, Object?>;
    final sourceGit = source['git'] as Map<String, Object?>?;
    final roots = (baseline['roots'] as List).cast<String>();
    Map<String, dynamic>? matchingConfig() =>
        ResolvedRefreshPlan.matchingConfig(
          () => _effectiveConfig(project),
          roots,
        );
    _Result blocked(
      List<String> reasons, {
      Map<String, Object?>? inputs,
    }) => _indexResult({
      'status': 'partial',
      'mode': 'resolved_rebuild',
      'blocked_reasons': reasons,
      if (inputs != null) 'analyzer_inputs': inputs,
    }, partialMessage: 'The graph could not be bound to the source baseline.');

    if (!const {'available', 'clean'}.contains(baseline['status'])) {
      return blocked(['baseline_fingerprints_incomplete']);
    }
    if (sourceGit?['status'] != 'clean') {
      return blocked(['baseline_revision_unavailable']);
    }
    final analyzerInputs = AnalyzerInputs(project);
    final inputsBefore = analyzerInputs.observe();
    if (inputsBefore['status'] != 'available') {
      return blocked(['analyzer_inputs_unavailable'], inputs: inputsBefore);
    }
    final config = matchingConfig();
    if (config == null) return blocked(['scope_mismatch']);

    final maintenance = MaintenanceService(project);
    final before = await maintenance.graphRevision();
    if (before.status != 'clean' || before.head != sourceGit!['head']) {
      return blocked(['current_revision_mismatch']);
    }
    final fingerprints = SourceFingerprints(project);
    Future<String?> fingerprintGap() async {
      final comparison = SourceSnapshots.compare(
        baseline,
        await fingerprints.initial(roots),
      );
      if (comparison['status'] != 'available') {
        return 'source_inventory_incomplete';
      }
      if ([
        'added',
        'removed',
        'changed',
      ].any((field) => (comparison[field] as List).isNotEmpty)) {
        return 'source_fingerprint_mismatch';
      }
      return null;
    }

    final initialGap = await fingerprintGap();
    if (initialGap != null) return blocked([initialGap]);
    final Map<String, Object?> report;
    try {
      report = await InfrastructureService(project, config).discover();
    } on FormatException {
      return blocked(['resolved_evidence_unavailable']);
    } on FileSystemException {
      return blocked(['resolved_evidence_unavailable']);
    }
    final expected = {
      for (final row in (baseline['paths'] as List).cast<Map>()) row['path'],
    };
    final resolved = {
      for (final row in (report['library_units'] as List).cast<Map>())
        row['source'],
    };
    final finalGap = await fingerprintGap();
    bool baselineUnchanged() {
      try {
        final latest = sourceSnapshots.inspect(base)['snapshot'] as Map;
        return latest['sha256'] == source['sha256'];
      } on FormatException {
        return false;
      }
    }

    final after = await maintenance.graphRevision();
    final latestConfig = matchingConfig();
    final inputsAfter = analyzerInputs.observe();
    final analyzerInputGap = AnalyzerInputs.blockingReason(
      inputsBefore,
      inputsAfter,
    );
    final gaps = [
      if ((report['findings'] as List).isNotEmpty)
        'resolved_evidence_incomplete',
      if (resolved.length != expected.length || !resolved.containsAll(expected))
        'resolved_membership_mismatch',
      if (finalGap != null) finalGap,
      if (!baselineUnchanged()) 'source_baseline_changed',
      if (after != before) 'current_revision_changed',
      if (latestConfig == null) 'scope_changed',
      if (analyzerInputGap != null) analyzerInputGap,
    ];
    if (latestConfig == null || gaps.isNotEmpty) {
      return blocked(gaps, inputs: inputsAfter);
    }

    final binding = {
      'id': base,
      'sha256': source['sha256'],
      'head': before.head,
    };
    final result = await _apply(
      project,
      latestConfig,
      CoreSnapshots(project).create(
        id,
        {
          ...report,
          'generator_role_bindings': CoreBindings.snapshotBindings(config),
          'api_widget_roles': config['api_widget_roles'] ?? const {},
        },
        includeGraph: true,
        git: capturedGitProvenance(before, after),
        sourceBaseline: binding,
        analyzerInputs: inputsAfter,
      ),
      dryRun,
    );
    return _Result.ok({
      for (final field in ['dry_run', 'files', 'sha256'])
        field: result.data[field],
      'snapshot': id,
      'mode': 'resolved_rebuild',
      'source_baseline': binding,
      'analyzer_inputs': inputsAfter,
      'inventory': ProjectInspection.summarize(report),
    });
  }

  Future<_Result> _captureResolvedSnapshot(
    Project project,
    String id,
    bool dryRun, {
    required bool includeGraph,
    bool rebuild = false,
  }) async {
    final maintenance = includeGraph ? MaintenanceService(project) : null;
    final before = await maintenance?.graphRevision();
    final config = _effectiveConfig(project);
    final report = await InfrastructureService(project, config).discover();
    final git = capturedGitProvenance(
      before,
      await maintenance?.graphRevision(),
    );
    final result = await _apply(
      project,
      config,
      CoreSnapshots(project).create(
        id,
        {
          ...report,
          'generator_role_bindings': CoreBindings.snapshotBindings(config),
          'api_widget_roles': config['api_widget_roles'] ?? const {},
        },
        includeGraph: includeGraph,
        git: git,
      ),
      dryRun,
    );
    if (rebuild) {
      final summary = ProjectInspection.summarize(report);
      return _indexResult(
        {
          for (final field in ['dry_run', 'files', 'sha256'])
            field: result.data[field],
          'snapshot': id,
          'mode': 'resolved_rebuild',
          'inventory': summary,
        },
        status: summary['status'],
        partialMessage: 'Some resolved index evidence is unavailable.',
      );
    }
    final findings = (report['findings'] as List).cast<Map>();
    final data = {...result.data, 'snapshot': id, 'findings': findings};
    return findings.isEmpty
        ? _Result.ok(data)
        : _Result.error(
            4,
            'partial',
            'The snapshot contains unresolved infrastructure.',
            data,
          );
  }

  Future<_Result> _dependencyGraph(
    Project project, {
    bool cyclesOnly = false,
  }) async {
    final config = _effectiveConfig(project);
    final evidence = await InfrastructureService(project, config).discover();
    final graph = DependencyGraph.fromInfrastructure(evidence);
    final findings = [
      ...(graph['findings'] as List),
      if ((graph['roots'] as List).isEmpty) {'status': 'no_configured_roots'},
    ];
    final report = cyclesOnly
        ? {
            'roots': graph['roots'],
            'cycles': graph['cycles'],
            'limitations': graph['limitations'],
            'findings': findings,
          }
        : {...graph, 'findings': findings};
    if (findings.isNotEmpty) {
      return _Result.error(
        4,
        'partial',
        'Some scoped dependency evidence is unavailable.',
        report,
      );
    }
    return _Result.ok(report);
  }

  Future<_Result> _impact(Project project, String symbol) async {
    final config = _effectiveConfig(project);
    final evidence = await InfrastructureService(project, config).discover();
    final report = DependencyImpact.fromInfrastructure(evidence, symbol);
    if (report['status'] == 'ambiguous') {
      return _Result.error(
        4,
        'partial',
        'Select a qualified symbol from the candidates.',
        report,
      );
    }
    if ((report['findings'] as List).isNotEmpty) {
      return _Result.error(
        4,
        'partial',
        'Some scoped dependency evidence is unavailable.',
        report,
      );
    }
    if (report['status'] == 'missing') {
      return _Result.error(
        5,
        'unavailable',
        'Symbol was not found in the configured index.',
        report,
      );
    }
    return _Result.ok(report);
  }

  Future<_Result> _impactGitDiff(
    Project project, {
    String? base,
    String? baseSnapshot,
    required bool includeDeclarations,
  }) async {
    final maintenance = MaintenanceService(project);
    final changes = base == null
        ? await maintenance.validationChanges()
        : await maintenance.committedChanges(base);
    final scope = base == null
        ? 'Git evidence is limited to local staged, unstaged and untracked paths within this project.'
        : 'Git paths compare the two local commits. Dependency evidence comes from the current project worktree.';
    final Map<String, Object?> impact;
    final Map<String, Object?>? evidence;
    if (changes.paths.isEmpty) {
      evidence = null;
      impact = {
        'status': switch (changes.status) {
          'available' => 'clean',
          'unavailable' => 'unavailable',
          _ => 'partial',
        },
        'changed_paths': [],
        'changed_libraries': [],
        'direct': [],
        'transitive': [],
        'outside_scope': [],
        'outside_scope_exports': [],
        'test_evidence': DependencyImpact.notEvaluatedTestEvidence,
        'roots': [],
        'findings': [],
        'limitations': [scope],
      };
    } else {
      final config = _effectiveConfig(project);
      evidence = await InfrastructureService(project, config).discover();
      impact = DependencyImpact.fromChangedPaths(
        evidence,
        changes.paths,
        changes.currentPaths,
      );
      if (changes.status == 'partial' || changes.worktreeDirty == true) {
        impact['status'] = 'partial';
      }
      impact['limitations'] = [...impact['limitations'] as List<String>, scope];
    }
    final historical = baseSnapshot == null
        ? null
        : _historicalImpact(project, baseSnapshot, changes);
    final report = {
      ...impact,
      'change_set': changes.summary,
      if (includeDeclarations)
        'declaration_evidence': DependencyImpact.changedDeclarations(
          evidence,
          (impact['changed_paths'] as List).cast<Map<String, Object?>>(),
          gitStatus: changes.status,
          worktreeDirty: changes.worktreeDirty == true,
        ),
      if (historical != null) 'historical_impact': historical,
    };
    return const {'resolved', 'clean'}.contains(impact['status']) &&
            (historical == null ||
                const {
                  'resolved',
                  'not_applicable',
                }.contains(historical['status']))
        ? _Result.ok(report)
        : _Result.error(
            4,
            'partial',
            'Some change impact evidence is unavailable.',
            report,
          );
  }

  Map<String, Object?> _historicalImpact(
    Project project,
    String id,
    GitChangeSet changes,
  ) {
    Map<String, Object?> unavailable(String reason, {Object? snapshot}) => {
      'status': 'unavailable',
      'reason': reason,
      if (snapshot != null) 'snapshot': snapshot,
    };

    if (changes.status == 'unavailable') {
      return unavailable('The exact Git comparison is unavailable.');
    }
    final Map<String, Object?> graph;
    try {
      graph = CoreSnapshots(project).graph(id);
    } on FormatException {
      return unavailable('The requested core snapshot is missing or invalid.');
    } on FileSystemException {
      return unavailable(
        'The requested core snapshot could not be read safely.',
      );
    }
    final snapshot = graph['snapshot'] as Map<String, Object?>;
    final git = snapshot['git'] as Map<String, Object?>?;
    if (git?['status'] != 'clean' || git?['head'] != changes.base) {
      return unavailable(
        'The snapshot needs clean Git provenance at the exact base commit.',
        snapshot: snapshot,
      );
    }
    final removed = changes.paths.difference(changes.currentPaths);
    if (removed.isEmpty && changes.status == 'available') {
      return {'status': 'not_applicable', 'snapshot': snapshot};
    }
    final impact = DependencyImpact.fromRemovedPaths(graph, removed);
    return {
      ...impact,
      if (graph['status'] == 'partial' || changes.status == 'partial')
        'status': 'partial',
      'snapshot': snapshot,
      'limitations': [
        ...impact['limitations'] as List<String>,
        'Git provenance is an observation of worktree cleanliness during capture.',
        if (changes.status == 'partial') 'Git path coverage is incomplete.',
      ],
    };
  }

  Future<_Result> _upgrade(
    Project project,
    List<String> arguments, {
    required bool offline,
    required bool dryRun,
  }) async {
    if (arguments.firstOrNull == 'fetch-guidance') {
      _requireCount(
        arguments,
        4,
        'upgrade fetch-guidance SOURCE VERSION OUTPUT [--dry-run]',
      );
      final sdk = arguments[1];
      final version = arguments[2];
      final uri = SdkGuidanceCapture.initialSource(sdk, version);
      return _captureUpgradeEvidence(
        project,
        arguments[3],
        sourceName: 'SDK release guidance',
        evidence: {
          'sdk': sdk,
          'version': version,
          'official_url': uri.toString(),
        },
        offline: offline,
        dryRun: dryRun,
        acquire: () => SdkGuidanceCapture.capture(sdk, version),
      );
    }
    if (arguments.firstOrNull == 'fetch-dart-archive') {
      _requireCount(
        arguments,
        2,
        'upgrade fetch-dart-archive OUTPUT [--dry-run]',
      );
      return _captureUpgradeEvidence(
        project,
        arguments[1],
        sourceName: 'Dart stable release inventory',
        evidence: {'official_url': DartReleaseInventory.officialUrl},
        offline: offline,
        dryRun: dryRun,
        acquire: DartReleaseInventory.capture,
      );
    }
    if (arguments.firstOrNull == 'fetch-archive') {
      _requireCount(
        arguments,
        3,
        'upgrade fetch-archive HOST OUTPUT [--dry-run]',
      );
      return _fetchFlutterArchive(
        project,
        arguments[1],
        arguments[2],
        offline: offline,
        dryRun: dryRun,
      );
    }
    if (arguments.firstOrNull == 'fetch-package-guidance-range') {
      const syntax =
          'upgrade fetch-package-guidance-range FILE --package-guidance-directory DIR [--dry-run]';
      final local = (ArgParser()..addOption('package-guidance-directory'))
          .parse(arguments.skip(1));
      _requireCount(local.rest, 1, syntax);
      final directory = local.option('package-guidance-directory');
      if (directory == null) {
        throw const FormatException('Select a --package-guidance-directory.');
      }
      return _capturePackageGuidanceRange(
        project,
        local.rest.single,
        directory,
        offline: offline,
        dryRun: dryRun,
      );
    }
    if (arguments.firstOrNull == 'package-locks') {
      _requireCount(
        arguments.skip(1).toList(),
        1,
        'upgrade package-locks FILE',
      );
      final data = MaintenanceService(project)
          .packageLockfileChanges(arguments[1]);
      if (data['status'] == 'partial') {
        return _Result.error(
          4,
          'partial',
          'Some package lockfile evidence needs review.',
          data,
        );
      }
      return _Result.ok(data);
    }
    if (arguments.firstOrNull == 'package-releases') {
      const syntax =
          'upgrade package-releases FILE --from VERSION --to VERSION [--guidance FILE ...]';
      final local =
          (ArgParser()
                ..addOption('from')
                ..addOption('to')
                ..addMultiOption('guidance', splitCommas: false))
              .parse(arguments.skip(1).toList());
      _requireCount(local.rest, 1, syntax);
      final from = local.option('from');
      final to = local.option('to');
      if (from == null || to == null) {
        throw const FormatException(
          'Provide exact package --from and --to versions.',
        );
      }
      final data = SdkGuidanceCapture.inspectPubPackageRange(
        project,
        local.rest.single,
        from: from,
        to: to,
        guidance: local.multiOption('guidance'),
      );
      return data['status'] == 'partial'
          ? _Result.error(
              4,
              'partial',
              'Some package guidance needs review.',
              data,
            )
          : _Result.ok(data);
    }
    final acquireRange = arguments.firstOrNull == 'fetch-guidance-range';
    if (arguments.firstOrNull == 'releases' || acquireRange) {
      final syntax =
          'upgrade ${arguments.first} FILE --from VERSION --to VERSION '
          '[--arch ARCH] [--platform HOST] [--dart-archive FILE] [--guidance FILE ...] '
          '${acquireRange ? '--guidance-directory DIR [--dry-run]' : '[--guidance-directory DIR]'}';
      final local =
          (ArgParser()
                ..addOption('from')
                ..addOption('to')
                ..addOption('dart-archive')
                ..addMultiOption('guidance', splitCommas: false)
                ..addOption('guidance-directory')
                ..addOption(
                  'platform',
                  allowed: FlutterReleaseCatalog.supportedPlatforms,
                  defaultsTo: 'linux',
                )
                ..addOption(
                  'arch',
                  allowed: ['x64', 'arm64'],
                  defaultsTo: 'x64',
                ))
              .parse(arguments.skip(1).toList());
      _requireCount(local.rest, 1, syntax);
      final from = local.option('from');
      final to = local.option('to');
      if (from == null || to == null) {
        throw const FormatException('Provide --from and --to stable versions.');
      }
      final directory = local.option('guidance-directory');
      if (acquireRange && directory == null) {
        throw const FormatException('Select a --guidance-directory.');
      }
      final guidance = local.multiOption('guidance');
      final data = FlutterReleaseCatalog(project).inspect(
        local.rest.single,
        from: from,
        to: to,
        architecture: local.option('arch')!,
        platform: local.option('platform')!,
        dartArchive: local.option('dart-archive'),
        guidance: guidance,
        guidanceDirectory: directory,
      );
      if (acquireRange) {
        return _captureSdkGuidanceRange(
          project,
          data,
          explicitCount: guidance.length,
          offline: offline,
          dryRun: dryRun,
        );
      }
      if (data['status'] == 'partial') {
        return _Result.error(
          4,
          'partial',
          'Some archive evidence needs review.',
          data,
        );
      }
      return _Result.ok(data);
    }
    const syntax =
        'upgrade flutter [--mode safe|modernize|full] [--to VERSION] '
        '[--release-archive FILE [--from VERSION] [--arch ARCH] [--archive-platform HOST] [--dart-archive FILE] [--guidance FILE ...] [--guidance-directory DIR]] '
        '[--package-listing FILE --package-from VERSION --package-to VERSION '
        '[--package-guidance FILE ...] | --package-intervals FILE] '
        '[--candidate-lockfile FILE [--package-guidance-directory DIR]]';
    if (arguments.isEmpty || arguments.first != 'flutter') {
      throw const FormatException('Usage: devkit $syntax');
    }
    final local =
        (ArgParser()
              ..addOption(
                'mode',
                allowed: ['safe', 'modernize', 'full'],
                defaultsTo: 'safe',
              )
              ..addOption('to')
              ..addOption('release-archive')
              ..addOption('dart-archive')
              ..addMultiOption('guidance', splitCommas: false)
              ..addOption('guidance-directory')
              ..addOption('package-listing')
              ..addOption('package-from')
              ..addOption('package-to')
              ..addMultiOption('package-guidance', splitCommas: false)
              ..addOption('package-intervals')
              ..addOption('candidate-lockfile')
              ..addOption('package-guidance-directory')
              ..addOption(
                'archive-platform',
                allowed: FlutterReleaseCatalog.supportedPlatforms,
                defaultsTo: 'linux',
              )
              ..addOption('from')
              ..addOption('arch', allowed: ['x64', 'arm64'], defaultsTo: 'x64'))
            .parse(arguments.skip(1).toList());
    _requireCount(local.rest, 0, syntax);
    final archive = local.option('release-archive');
    final guidanceDirectory = local.option('guidance-directory');
    if (archive == null && guidanceDirectory != null) {
      throw const FormatException(
        '--guidance-directory requires --release-archive.',
      );
    }
    if (archive == null &&
        (local.wasParsed('from') ||
            local.wasParsed('arch') ||
            local.wasParsed('dart-archive') ||
            local.wasParsed('guidance') ||
            local.wasParsed('archive-platform'))) {
      throw const FormatException(
        '--from, --arch, --archive-platform, --dart-archive and --guidance require --release-archive.',
      );
    }
    final listing = local.option('package-listing');
    final packageFrom = local.option('package-from');
    final packageTo = local.option('package-to');
    final packageGuidance = local.multiOption('package-guidance');
    final packageIntervals = local.option('package-intervals');
    final hasSingleInterval =
        listing != null ||
        packageFrom != null ||
        packageTo != null ||
        packageGuidance.isNotEmpty;
    if (packageIntervals != null && hasSingleInterval) {
      throw const FormatException(
        '--package-intervals cannot be combined with single-interval options.',
      );
    }
    final packageRange = hasSingleInterval
        ? switch ((listing, packageFrom, packageTo)) {
            (final String file, final String from, final String to) => (
              listing: file,
              from: from,
              to: to,
              guidance: packageGuidance,
            ),
            _ => throw const FormatException(
              'Provide --package-listing, --package-from and --package-to together.',
            ),
          }
        : null;
    final data = await MaintenanceService(project).upgradePlan(
      mode: local.option('mode')!,
      target: local.option('to'),
      releaseArchive: archive,
      releaseBaseline: local.option('from'),
      releaseArchitecture: local.option('arch')!,
      releasePlatform: local.option('archive-platform')!,
      dartArchive: local.option('dart-archive'),
      sdkGuidance: local.multiOption('guidance'),
      sdkGuidanceDirectory: guidanceDirectory,
      packageRange: packageRange,
      packageIntervals: packageIntervals,
      candidateLockfile: local.option('candidate-lockfile'),
      packageGuidanceDirectory: local.option('package-guidance-directory'),
    );
    return _Result.error(
      4,
      'partial',
      'Compatibility evidence is pending. The upgrade plan is read-only.',
      data,
    );
  }

  Future<_Result> _fetchFlutterArchive(
    Project project,
    String platform,
    String destination, {
    required bool offline,
    required bool dryRun,
  }) async {
    final uri = FlutterReleaseCatalog.snapshotUri(platform);
    return _captureUpgradeEvidence(
      project,
      destination,
      sourceName: 'Flutter archive',
      evidence: {'archive_platform': platform, 'official_url': uri.toString()},
      offline: offline,
      dryRun: dryRun,
      acquire: () async {
        final bytes = await downloadSdkReleaseEvidence(
          uri,
          maxBytes: FlutterReleaseCatalog.maxSnapshotBytes,
          sourceName: 'Flutter archive index',
        );
        final retrievedAt = DateTime.now().toUtc();
        final captured = FlutterReleaseCatalog.captureCache(
          bytes,
          platform: platform,
          retrievedAt: retrievedAt,
        );
        return (
          content: captured.content,
          report: {
            'retrieved_at': retrievedAt.toIso8601String(),
            'snapshot_sha256': captured.sha256,
          },
        );
      },
    );
  }

  Future<_Result> _captureSdkGuidanceRange(
    Project project,
    Map<String, Object?> archive, {
    required int explicitCount,
    required bool offline,
    required bool dryRun,
  }) async {
    final selection = archive['guidance_selection'] as Map<String, Object?>;
    final sources = selection['sources'] as List<Map<String, Object?>>;
    final directoryCount = sources
        .where(
          (source) => const {'loaded', 'missing'}.contains(source['status']),
        )
        .length;
    if (directoryCount + explicitCount > 64) {
      throw const FormatException('Select up to 64 SDK guidance captures.');
    }

    final (:files, :results) = await _captureGuidanceSources(
      project,
      sources,
      sourceName: 'SDK release guidance',
      offline: offline,
      dryRun: dryRun,
    );
    final data = {
      'archive_status': archive['status'],
      'archive_source': archive['source'],
      'from': archive['from'],
      'to': archive['to'],
      'guidance_directory': selection['path'],
      'dry_run': dryRun,
      'files': files,
      'sources': results,
    };
    if (results.any((source) => source['status'] == 'offline')) {
      return _Result.error(
        5,
        'unavailable',
        'Missing SDK guidance acquisition requires network access.',
        data,
      );
    }
    if (results.any(
      (source) => !const {
        'loaded',
        'explicit',
        'planned',
        'captured',
      }.contains(source['status']),
    )) {
      return _Result.error(
        4,
        'partial',
        'Some SDK guidance needs review.',
        data,
      );
    }
    return _Result.ok(data);
  }

  Future<({List<String> files, List<Map<String, Object?>> results})>
  _captureGuidanceSources(
    Project project,
    Iterable<Map<String, Object?>> sources, {
    required String sourceName,
    required bool offline,
    required bool dryRun,
  }) async {
    final files = <String>[];
    final results = <Map<String, Object?>>[];
    for (final source in sources) {
      if (source['status'] != 'missing') {
        results.add(source);
        continue;
      }
      final path = source['path'] as String;
      final sdk = source['sdk'] as String;
      final version = source['version'] as String;
      try {
        final capture = await _captureUpgradeEvidence(
          project,
          path,
          sourceName: sourceName,
          evidence: const {},
          offline: offline,
          dryRun: dryRun,
          acquire: () => SdkGuidanceCapture.capture(sdk, version),
        );
        if (capture.code == 0) {
          files.add(path);
          final hashes = capture.data['sha256'] as Map?;
          results.add({
            ...source,
            'status': dryRun ? 'planned' : 'captured',
            if (hashes?[path] case final String digest) 'sha256': digest,
            if (capture.data['retrieved_at'] case final String date)
              'retrieved_at': date,
          });
        } else {
          results.add({
            ...source,
            'status': offline ? 'offline' : 'acquisition_unavailable',
            if (capture.message case final String reason) 'reason': reason,
          });
        }
      } on WriteFailure catch (error) {
        results.add({
          ...source,
          'status': error.created.isEmpty
              ? 'destination_unavailable'
              : 'write_incomplete',
          if (error.created.isNotEmpty) 'incomplete_files': error.created,
        });
      } on FormatException {
        results.add({...source, 'status': 'destination_unavailable'});
      } on FileSystemException {
        results.add({...source, 'status': 'destination_unavailable'});
      }
    }
    return (files: files, results: results);
  }

  Future<_Result> _capturePackageGuidanceRange(
    Project project,
    String candidate,
    String directory, {
    required bool offline,
    required bool dryRun,
  }) async {
    final comparison = MaintenanceService(project)
        .packageLockfileChanges(candidate);
    Map<String, Object?> inspect() =>
        PackageGuidanceDirectory.load(project, directory, comparison).report;
    var selection = inspect();
    Future<({List<String> files, List<Map<String, Object?>> results})> capture(
      Iterable<Map<String, Object?>> sources,
    ) => _captureGuidanceSources(
      project,
      sources,
      sourceName: 'Public package guidance',
      offline: offline,
      dryRun: dryRun,
    );

    final listings = await capture(
      _packageGuidanceSources(selection, listings: true),
    );
    if (!offline && !dryRun && listings.files.isNotEmpty) selection = inspect();
    final archives = await capture(
      _packageGuidanceSources(selection, listings: false),
    );
    if (!offline && !dryRun && archives.files.isNotEmpty) selection = inspect();
    final sources = [...listings.results, ...archives.results];
    final packages = selection['packages'] as List<Map<String, Object?>>;
    final data = {
      'guidance_directory': directory,
      'dry_run': dryRun,
      'files': [...listings.files, ...archives.files],
      'sources': sources,
      'lockfile_changes': comparison,
      'package_guidance_selection': selection,
    };
    if (sources.any((source) => source['status'] == 'offline')) {
      return _Result.error(
        5,
        'unavailable',
        'Missing public package guidance acquisition requires network access.',
        data,
      );
    }
    final hasSourceGaps = sources.any(
      (source) =>
          !const {'loaded', 'planned', 'captured'}.contains(source['status']),
    );
    final hasSelectionGaps =
        comparison['reason'] != null ||
        selection['omitted_count'] != 0 ||
        packages.any(
          (entry) => const {
            'unsupported_version',
            'range_unavailable',
          }.contains(entry['status']),
        ) ||
        (!dryRun && selection['status'] == 'partial');
    return hasSourceGaps || hasSelectionGaps
        ? _Result.error(
            4,
            'partial',
            'Some public package guidance needs review.',
            data,
          )
        : _Result.ok(data);
  }

  static Iterable<Map<String, Object?>> _packageGuidanceSources(
    Map<String, Object?> selection, {
    required bool listings,
  }) sync* {
    for (final row in selection['packages'] as List<Map<String, Object?>>) {
      final name = row['name'];
      if (listings) {
        if (row['listing'] case final Map<String, Object?> listing) {
          yield {
            ...listing,
            'sdk': '$pubPackageSourcePrefix$name',
            'version': row['to'],
          };
        }
      } else if (row['archives']
          case final List<Map<String, Object?>> archives) {
        for (final archive in archives) {
          yield {...archive, 'sdk': '$pubArchiveSourcePrefix$name'};
        }
      }
    }
  }

  Future<_Result> _captureUpgradeEvidence(
    Project project,
    String destination, {
    required String sourceName,
    required Map<String, Object?> evidence,
    required bool offline,
    required bool dryRun,
    required Future<({String content, Map<String, Object?> report})> Function()
    acquire,
  }) async {
    if (p.extension(destination).toLowerCase() != '.json') {
      throw FormatException('$sourceName cache output must be JSON.');
    }
    final catalog = ProfileCatalog(project);
    Map<String, dynamic> effective() =>
        catalog.effectiveConfig(project.config(required: false));
    final paths = CreateFiles(
      project,
      protectedPaths: _protectedPaths(effective()),
    ).preflight([destination]);
    if (dryRun) {
      return _Result.ok({...evidence, 'dry_run': true, 'files': paths});
    }
    if (offline) {
      return _Result.error(
        5,
        'unavailable',
        '$sourceName acquisition requires network access.',
        evidence,
      );
    }

    final ({String content, Map<String, Object?> report}) captured;
    try {
      captured = await acquire();
    } on FormatException catch (error) {
      return _Result.error(5, 'unavailable', error.message, evidence);
    }
    final result = await _apply(project, effective(), {
      destination: captured.content,
    }, false);
    return _Result.ok({...result.data, ...evidence, ...captured.report});
  }

  Future<_Result> _api(
    Project project,
    List<String> arguments,
    bool dryRun,
  ) async {
    const syntax =
        'api import FILE | inspect FILE | validate FILE | operations CONTRACT | model CONTRACT COMPONENT NAME | generate KIND NAME';
    if (arguments.isEmpty) throw const FormatException('Usage: devkit $syntax');
    final rest = arguments.skip(1).toList();
    if (arguments.first == 'validate') {
      final local = (ArgParser()..addFlag('stored', negatable: false)).parse(
        rest,
      );
      _requireCount(local.rest, 1, 'api validate FILE | CONTRACT --stored');
      final selected = local.rest.single;
      final Map<String, Object?> data;
      if (local.flag('stored')) {
        data = _validateStoredApiContract(project, selected);
      } else {
        final (:input, :sha256) = _readApiSource(project, selected);
        data = OpenApiDraftValidation.inspect(input, selected, sha256);
      }
      return data['status'] == 'partial'
          ? _Result.error(
              4,
              'partial',
              'Some API declarations need review.',
              data,
            )
          : _Result.ok(data);
    }
    if (arguments.first == 'inspect') {
      final local =
          (ArgParser()
                ..addFlag('example', negatable: false)
                ..addFlag('stored', negatable: false))
              .parse(rest);
      _requireCount(
        local.rest,
        1,
        'api inspect FILE [--example] | CONTRACT --stored',
      );
      final path = local.rest.single;
      if (local.flag('stored')) {
        if (local.flag('example')) {
          throw const FormatException(
            'Select either a local example or a stored inventory.',
          );
        }
        return _Result.ok({
          'contract': path,
          ...ContractCatalog(project).example(path),
        });
      }
      if (local.flag('example')) {
        return _Result.ok(JsonExampleInventory.inspect(project, path));
      }
      final (:input, :sha256) = _readApiSource(project, path);
      final postman = PostmanRequestInventory.recognizes(input);
      final manual = ManualApiInventory.recognizes(input);
      final data = manual
          ? ManualApiInventory.inspect(input, path, sha256)
          : postman
          ? PostmanRequestInventory.inspect(input, path, sha256)
          : SwaggerOperationInventory.capture(input, path, sha256).report;
      return data['status'] == 'partial'
          ? _Result.error(
              4,
              'partial',
              manual
                  ? 'Some manual API declarations need review.'
                  : postman
                  ? 'Some Postman request evidence needs review.'
                  : 'Some Swagger operation evidence needs review.',
              data,
            )
          : _Result.ok(data);
    }
    final config = _effectiveConfig(project);
    final catalog = ContractCatalog(project);
    switch (arguments.first) {
      case 'list':
        _requireCount(rest, 0, 'api list');
        return _Result.ok({'contracts': catalog.list()});
      case 'diff':
        _requireCount(rest, 2, 'api diff OLD NEW');
        final data = catalog.diff(rest[0], rest[1]);
        if (data['review_required'] == true) {
          return _Result.error(
            4,
            'partial',
            'Contract changes need compatibility review.',
            data,
          );
        }
        return _Result.ok(data);
      case 'import':
        final local =
            (ArgParser()
                  ..addOption('name')
                  ..addFlag('example', negatable: false))
                .parse(rest);
        _requireCount(
          local.rest,
          1,
          'api import FILE [--name NAME] [--example]',
        );
        final source = local.rest.single;
        final name = local.option('name') ?? p.basenameWithoutExtension(source);
        final destination = ContractCatalog.pathFor(name);
        final file = File(project.resolve(source));
        if (!file.existsSync()) {
          throw const FormatException(
            'API contract source file was not found.',
          );
        }
        if (local.flag('example')) {
          final report = JsonExampleInventory.inspect(project, source);
          return _saveApiInventory(project, config, name, (
            record: JsonExampleInventory.record(report),
            report: report,
          ), dryRun);
        }
        final (:input, :sha256) = _readApiSource(project, source);
        if (input is! Map) {
          throw const FormatException(
            'The API contract must contain a mapping.',
          );
        }
        if (ManualApiInventory.recognizes(input)) {
          return _saveApiInventory(
            project,
            config,
            name,
            ManualApiInventory.capture(input, source, sha256),
            dryRun,
          );
        }
        if (PostmanRequestInventory.recognizes(input)) {
          final report = PostmanRequestInventory.inspect(input, source, sha256);
          return _saveApiInventory(project, config, name, (
            record: PostmanRequestInventory.record(report),
            report: report,
          ), dryRun);
        }
        if (input.containsKey('swagger')) {
          return _saveApiInventory(
            project,
            config,
            name,
            SwaggerOperationInventory.capture(input, source, sha256),
            dryRun,
          );
        }
        final document = normalizeProjectDocument(input);
        if (secretFindings(jsonEncode(document), source).isNotEmpty) {
          throw const FormatException(
            'Remove credential-shaped values from the contract before import.',
          );
        }
        final operations = ContractService(document).operations();
        final captured = OpenApiCatalogRecord.capture(document, source, sha256);
        final content = const JsonEncoder.withIndent('  ')
            .convert(captured.record);
        if (utf8.encode(content).length > maxProjectDocumentBytes) {
          throw const FormatException(
            'Stored OpenAPI contract exceeds its document limit.',
          );
        }
        final changes = await _apply(project, config, {
          destination: content,
        }, dryRun);
        return _Result.ok({
          ...changes.data,
          'contract': name,
          'source': captured.source,
          'api_version': describeDeclaredApiVersion(document),
          'operations': operations,
        });
      case 'operations':
        _requireCount(rest, 1, 'api operations CONTRACT');
        final (:operations, :metadata) = catalog.operationInventory(
          rest.single,
        );
        final data = {
          'contract': rest.single,
          ...metadata,
          'operations': operations,
        };
        final format = (metadata['source'] as Map?)?['format'];
        if (format == 'postman' || format == 'manual_api') {
          return operations.any(
                (operation) => (operation['diagnostics'] as List).isNotEmpty,
              )
              ? _Result.error(
                  4,
                  'partial',
                  _inventoryReviewMessage(format),
                  data,
                )
              : _Result.ok(data);
        }
        if (format == 'swagger' &&
            operations.any(
              (operation) =>
                  (operation['parameter_diagnostics'] as List).isNotEmpty ||
                  (operation['response_diagnostics'] as List).isNotEmpty ||
                  swaggerDeclarationNeedsReview(operation),
            )) {
          return _Result.error(
            4,
            'partial',
            'Some Swagger operation evidence needs review.',
            data,
          );
        }
        if (operations.any(
          (operation) =>
              (operation['parameter_diagnostics'] as List).isNotEmpty,
        )) {
          return _Result.error(
            4,
            'parameter_review_required',
            'Some operation parameters need review.',
            data,
          );
        }
        return _Result.ok(data);
      case 'model':
        _requireCount(rest, 3, 'api model CONTRACT COMPONENT NAME');
        final models = ApiModelService(catalog.document(rest[0]));
        return _apply(project, config, models.render(rest[1], rest[2]), dryRun);
      case 'generate':
        const widgetSlots = [
          'loading',
          'empty',
          'submitting',
          'error',
          'success',
          'retry',
          'submit',
        ];
        final parser = ArgParser()
          ..addOption('contract')
          ..addOption('operation');
        for (final slot in widgetSlots) {
          parser.addMultiOption('$slot-role', splitCommas: false);
        }
        final local = parser.parse(rest);
        _requireCount(
          local.rest,
          2,
          'api generate KIND NAME --contract ID --operation ID [--loading-role ROLE] [--empty-role ROLE] [--submitting-role ROLE] [--error-role ROLE] [--success-role ROLE] [--retry-role ROLE] [--submit-role ROLE]',
        );
        final contract = local.option('contract');
        final operation = local.option('operation');
        if (contract == null || operation == null) {
          throw const FormatException('Provide --contract and --operation.');
        }
        final kind = local.rest.first;
        final defaults = config['api_widget_roles'] as Map?;
        final selected = <String, String>{
          if (defaults?[kind] case final Map slots)
            ...slots.cast<String, String>(),
        };
        for (final slot in widgetSlots) {
          final values = local.multiOption('$slot-role');
          if (values.isEmpty) continue;
          if (values.length != 1) {
            throw FormatException('Supply one --$slot-role.');
          }
          selected[slot] = values.single;
        }
        // Command overrides follow the same validation as pinned defaults.
        final slots = normalizeApiWidgetRoles({kind: selected})[kind]!;
        final loading = slots['loading'];
        final empty = slots['empty'];
        final submitting = slots['submitting'];
        final error = slots['error'];
        final success = slots['success'];
        final action = slots['retry'] ?? slots['submit'];
        final dependencies = _flutterDependencies(project);
        final service = catalog.load(contract);
        final checks = WidgetRoleContracts({kind: slots}).checks;
        final widgets = checks.isEmpty
            ? const <String, ({String name, String importUri})>{}
            : await CoreBindings(project, config).resolveClassContracts(checks);
        final files = service.render(
          operation,
          local.rest[1],
          loadingWidget: widgets[loading],
          emptyWidget: widgets[empty],
          submittingWidget: widgets[submitting],
          errorWidget: widgets[error],
          successWidget: widgets[success],
          actionWidget: widgets[action],
          kind: kind,
          useMaterialUi: dependencies.containsKey('material_ui'),
        );
        return _apply(project, config, files, dryRun);
      default:
        throw const FormatException('Usage: devkit $syntax');
    }
  }

  static Map _flutterDependencies(Project project) {
    final pubspec = File(project.resolve('pubspec.yaml'));
    final dependencies = pubspec.existsSync()
        ? readYamlObject(pubspec)['dependencies']
        : null;
    if (dependencies is! Map ||
        dependencies['flutter'] is! Map ||
        (dependencies['flutter'] as Map)['sdk'] != 'flutter') {
      throw const FormatException(
        'A Flutter SDK dependency is required for UI generation.',
      );
    }
    return dependencies;
  }

  Future<_Result> _preview(
    Project project,
    List<String> arguments,
    bool dryRun,
  ) async {
    const syntax =
        'preview SCOPE NAME (--contract ID --operation ID | --api-binding ID) [--kind list|form] [--feature-presentation]';
    final local =
        (ArgParser()
              ..addOption('contract')
              ..addOption('operation')
              ..addOption('api-binding')
              ..addFlag('feature-presentation', negatable: false)
              ..addOption('kind', allowed: ['list', 'form'], defaultsTo: 'list')
              ..addOption('status')
              ..addOption('seed', defaultsTo: '0'))
            .parse(arguments);
    _requireCount(local.rest, 2, syntax);
    final contract = local.option('contract');
    final operation = local.option('operation');
    final apiBinding = local.option('api-binding');
    final status = local.option('status');
    final seed = int.tryParse(local.option('seed')!, radix: 10);
    final kind = local.option('kind')!;
    final useFeaturePresentation = local.flag('feature-presentation');
    if (kind == 'form' && useFeaturePresentation) {
      throw const FormatException(
        '--feature-presentation applies to list previews.',
      );
    }
    if (kind == 'form' && (status != null || local.wasParsed('seed'))) {
      throw const FormatException(
        '--status and --seed apply to list previews.',
      );
    }
    final [scope, name] = local.rest;
    if (apiBinding != null && (contract != null || operation != null)) {
      throw const FormatException(
        'Select an API binding or an explicit contract and operation.',
      );
    }
    if (apiBinding == null && (contract == null || operation == null)) {
      throw const FormatException('Select a contract and operation.');
    }
    final feature = FeatureService(project).capturePreview(
      scope,
      name,
      apiBinding: apiBinding,
      useFeaturePresentation: useFeaturePresentation,
    );
    final selectedContract = feature.contract ?? contract!;
    final selectedOperation = feature.operation ?? operation!;
    final dependencies = _flutterDependencies(project);
    final catalog = ContractCatalog(project);
    final useMaterialUi = dependencies.containsKey('material_ui');
    final String entrypoint;
    final String content;
    final Map<String, Object?> evidence;
    if (kind == 'form') {
      entrypoint = 'tool/devkit_preview/$scope/${name}_form_preview.dart';
      final selected = catalog.formPreview(
        selectedContract,
        operation: selectedOperation,
        useMaterialUi: useMaterialUi,
      );
      content = selected.content;
      evidence = {
        'source': selected.source,
        'submission': 'simulated',
        'scenarios': ['validation', 'success', 'error'],
      };
    } else {
      if (status == null || seed == null) {
        throw const FormatException(
          'Select a status and decimal seed for the list.',
        );
      }
      entrypoint = 'tool/devkit_preview/$scope/${name}_preview.dart';
      final list = _listPreview(
        catalog,
        selectedContract,
        selectedOperation,
        status,
        seed,
        useMaterialUi,
        displayFields: feature.presentation,
      );
      content = list.content;
      evidence = list.evidence;
    }
    final result = await _apply(project, _effectiveConfig(project), {
      entrypoint: content,
    }, dryRun);
    return _Result.ok({
      ...result.data,
      'entrypoint': entrypoint,
      'feature': feature.feature,
      'selection': apiBinding == null
          ? 'caller_selected'
          : 'recorded_api_binding',
      if (apiBinding != null) 'api_binding': apiBinding,
      if (feature.presentation case final presentation?)
        'presentation': {
          'source': 'feature_specification',
          'title_field': presentation.title,
          'subtitle_field': presentation.subtitle,
        },
      'synthetic': true,
      'kind': kind,
      'variants': {
        'theme': ['light', 'dark'],
        'direction': ['ltr', 'rtl'],
      },
      ...evidence,
    });
  }

  ({String content, Map<String, Object?> evidence}) _listPreview(
    ContractCatalog catalog,
    String contract,
    String operation,
    String status,
    int seed,
    bool useMaterialUi, {
    ({String title, String? subtitle})? displayFields,
  }) {
    final selected = catalog.responseFixtureSchema(
      contract,
      operation: operation,
      status: status,
      media: 'application/json',
      scenario: 'success',
    );
    final fixture = MockDataGenerator.generateResponseSchema(
      selected.schema,
      seed: seed,
      scenario: 'success',
      resolveSchema: selected.resolveSchema,
    );
    if (fixture is! List<Map<String, Object?>>) {
      throw const FormatException(
        'Preview requires a stored object-list response.',
      );
    }
    final allowsEmpty = (selected.schema['minItems'] ?? 0) == 0;
    final source = selected.service.renderListPreview(
      operation,
      status: status,
      rows: fixture,
      allowsEmpty: allowsEmpty,
      useMaterialUi: useMaterialUi,
      displayFields: displayFields,
    );
    return (
      content: source,
      evidence: {
        'seed': seed,
        'source': selected.source,
        'scenarios': [
          'success',
          'loading',
          if (allowsEmpty) 'empty',
          'error',
          'refresh_failure',
        ],
      },
    );
  }

  static Map<String, Object?> _validateStoredApiContract(
    Project project,
    String id,
  ) {
    final (:document, :path, :sha256) = ContractCatalog(project).capture(id);
    final kind = document['devkit_kind'];
    if (kind == JsonExampleInventory.storageKind) {
      throw const FormatException(
        'Inspect JSON example evidence with api inspect CONTRACT --stored.',
      );
    }
    final openApi = kind == OpenApiCatalogRecord.storageKind
        ? OpenApiCatalogRecord.replay(document)
        : null;
    final report = switch (kind) {
      ManualApiInventory.storageKind => {
        ...ManualApiInventory.replay(document),
        'validation_scope': 'manual_operation_declarations',
      },
      SwaggerOperationInventory.storageKind => {
        ...SwaggerOperationInventory.replay(document),
        'validation_scope': 'operation_inventory',
        'schema_validation': 'unverified',
      },
      PostmanRequestInventory.storageKind => {
        ...PostmanRequestInventory.replay(document),
        'validation_scope': 'request_inventory',
        'schema_validation': 'unverified',
      },
      _ => OpenApiDraftValidation.inspect(
        openApi?.document ?? document,
        path,
        sha256,
      ),
    };
    final source = report['source'] as Map;
    return {
      'contract': id,
      'stored_record': {
        'path': path,
        'sha256': sha256,
        'format': source['format'],
        if (kind == ManualApiInventory.storageKind)
          'schema_version': source['schema_version']
        else
          'version': source['version'],
      },
      for (final entry in report.entries)
        if (entry.key != 'source' ||
            kind == ManualApiInventory.storageKind ||
            kind == SwaggerOperationInventory.storageKind ||
            kind == PostmanRequestInventory.storageKind)
          entry.key: entry.value,
      if (openApi != null) 'source': openApi.source,
    };
  }

  Future<_Result> _saveApiInventory(
    Project project,
    Map<String, dynamic> config,
    String name,
    ({Map<String, Object?> record, Map<String, Object?> report}) inventory,
    bool dryRun,
  ) async {
    final content = const JsonEncoder.withIndent('  ')
        .convert(inventory.record);
    if (utf8.encode(content).length > maxProjectDocumentBytes) {
      throw const FormatException(
        'Stored API inventory exceeds its document limit.',
      );
    }
    final changes = await _apply(project, config, {
      ContractCatalog.pathFor(name): content,
    }, dryRun);
    final data = {...changes.data, 'contract': name, ...inventory.report};
    if (data['status'] == 'partial') {
      return _Result.error(
        4,
        'partial',
        _inventoryReviewMessage((data['source'] as Map)['format']),
        data,
      );
    }
    return _Result.ok(data);
  }

  static String _inventoryReviewMessage(Object? format) => switch (format) {
    'manual_api' => 'Some manual API declarations need review.',
    'postman' => 'Some Postman request evidence needs review.',
    _ => 'Some Swagger operation evidence needs review.',
  };

  static ({Object? input, String sha256}) _readApiSource(
    Project project,
    String path,
  ) {
    final captured = readSnapshotRecord(
      project,
      path,
      (bytes) => {'bytes': bytes},
      const FormatException('Expected a bounded local API contract.'),
    );
    return (
      input: loadYaml(utf8.decode(captured.record['bytes'] as List<int>)),
      sha256: captured.sha256,
    );
  }

  _Result _mock(Project project, List<String> command) {
    const syntax =
        'mock generate FILE [--seed N] [--scenario success|empty|nullables|error]';
    if (command.elementAtOrNull(1) != 'generate') {
      throw const FormatException('Usage: devkit $syntax');
    }
    final local =
        (ArgParser()
              ..addOption('seed', defaultsTo: '0')
              ..addFlag('stored', negatable: false)
              ..addOption('operation')
              ..addOption('feature')
              ..addOption('api-binding')
              ..addOption('status')
              ..addOption('media')
              ..addOption('rows')
              ..addOption('items-property')
              ..addFlag('null-continuation', negatable: false)
              ..addOption('bound', allowed: ['minimum', 'maximum'])
              ..addOption('property')
              ..addOption('omit-property')
              ..addOption(
                'scenario',
                allowed: [
                  'success',
                  'empty',
                  'nullables',
                  'error',
                  'pagination',
                  'boundary',
                  'missing_optional',
                ],
                defaultsTo: 'success',
              ))
            .parse(command.skip(2).toList());
    _requireCount(local.rest, 1, syntax);
    final seed = int.tryParse(local.option('seed')!, radix: 10);
    if (seed == null) {
      throw const FormatException('--seed must be a decimal integer.');
    }
    final scenario = local.option('scenario')!;
    var path = local.rest.single;
    var operation = local.option('operation');
    final status = local.option('status');
    final media = local.option('media');
    final featureId = local.option('feature');
    final apiBinding = local.option('api-binding');
    final stored = local.flag('stored') || apiBinding != null;
    Map<String, Object?>? feature;
    if (apiBinding != null) {
      final parts = path.split('/');
      if (parts.length != 2 || featureId != null || operation != null) {
        throw const FormatException(
          '--api-binding requires SCOPE/NAME as the only feature and operation selection.',
        );
      }
      final selected = FeatureService(project)
          .captureApiBinding(parts[0], parts[1], apiBinding);
      feature = selected.feature;
      path = selected.contract;
      operation = selected.operation;
    } else if (featureId != null) {
      final parts = featureId.split('/');
      if (!stored || parts.length != 2) {
        throw const FormatException(
          '--feature requires --stored and SCOPE/NAME.',
        );
      }
      feature = FeatureService(project).captureIdentity(parts[0], parts[1]);
    }
    final rowCount = local.option('rows');
    final itemsProperty = local.option('items-property');
    final nullContinuation = local.flag('null-continuation');
    final boundName = local.option('bound');
    final boundary = boundName == null
        ? null
        : FixtureBoundary.values.byName(boundName);
    final boundaryProperty = local.option('property');
    final omittedProperty = local.option('omit-property');
    if ((scenario == 'missing_optional') != (omittedProperty != null)) {
      throw const FormatException(
        'Select --omit-property with --scenario missing_optional.',
      );
    }
    if (scenario == 'boundary') {
      if (boundary == null) {
        throw const FormatException('--scenario boundary requires --bound.');
      }
    } else if (boundName != null || boundaryProperty != null) {
      throw const FormatException(
        '--bound and --property require --scenario boundary.',
      );
    }
    final int? rows;
    if (scenario == 'pagination') {
      rows = rowCount == null ? null : int.tryParse(rowCount, radix: 10);
      if (!stored || rows == null || rows < 0) {
        throw const FormatException(
          'Pagination requires a stored response and a nonnegative integer --rows.',
        );
      }
    } else {
      rows = null;
      if (rowCount != null || itemsProperty != null || nullContinuation) {
        throw const FormatException(
          '--rows, --items-property and --null-continuation require --scenario pagination.',
        );
      }
    }
    final Object fixture;
    final Map<String, Object?> source;
    final Map<String, Object?>? pagination;
    if (stored) {
      if (!const {
            'success',
            'empty',
            'nullables',
            'error',
            'pagination',
            'boundary',
            'missing_optional',
          }.contains(scenario) ||
          operation == null ||
          status == null ||
          media == null) {
        throw const FormatException(
          'Select --operation, --status and --media for a stored response fixture.',
        );
      }
      final selected = ContractCatalog(project).responseFixtureSchema(
        path,
        operation: operation,
        status: status,
        media: media,
        scenario: scenario,
        itemsProperty: itemsProperty,
        nullContinuation: nullContinuation,
      );
      fixture = MockDataGenerator.generateResponseSchema(
        selected.schema,
        seed: seed,
        scenario: scenario,
        rows: rows,
        itemsProperty: itemsProperty,
        nullContinuationProperty: selected.nullContinuationProperty,
        boundary: boundary,
        boundaryProperty: boundaryProperty,
        omittedProperty: omittedProperty,
        resolveSchema: selected.resolveSchema,
      );
      source = selected.source;
      pagination = selected.pagination;
    } else {
      if (operation != null || status != null || media != null) {
        throw const FormatException(
          'Operation, status and media require --stored.',
        );
      }
      final captured = MockDataGenerator(project).capture(
        path,
        scenario: scenario,
        seed: seed,
        boundary: boundary,
        boundaryProperty: boundaryProperty,
        omittedProperty: omittedProperty,
      );
      fixture = captured.fixture;
      pagination = null;
      source = {
        'format': 'standalone_schema',
        'path': path,
        'sha256': captured.sha256,
      };
    }
    return _Result.ok({
      'synthetic': true,
      'scenario': scenario,
      'seed': seed,
      'fixture': fixture,
      'source': source,
      'assumptions': {
        'undeclared_constraints': 'unknown',
        'service_behavior': 'unknown',
      },
      if (feature != null) ...{
        'feature': feature,
        'selection': apiBinding == null
            ? 'caller_selected'
            : 'recorded_api_binding',
        if (apiBinding != null) 'api_binding': apiBinding,
      },
      if (omittedProperty != null) 'omitted_property': omittedProperty,
      if (pagination != null) 'pagination': {...pagination, 'rows': rows},
      if (boundName != null)
        'boundary': {
          'bound': boundName,
          if (boundaryProperty != null) 'property': boundaryProperty,
        },
    });
  }

  List<String> _protectedPaths(Map<String, dynamic> config) => [
    ...stringList(config['infrastructure_roots'], 'infrastructure_roots'),
    ...stringList(config['protected_paths'], 'protected_paths'),
  ];

  Future<_Result> _apply(
    Project project,
    Map<String, dynamic> config,
    Map<String, String> files,
    bool dryRun, {
    bool journal = false,
    void Function(Directory)? validateStage,
    String Function(Map<String, String>)? reviewPlan,
  }) async {
    final protectedPaths = _protectedPaths(config);
    if (journal) _ensureJournalAllowed(protectedPaths);
    final changes = CreateFiles(project, protectedPaths: protectedPaths);
    final planned = changes.preflight(files.keys);
    final formatted = await formatDartFiles(
      files,
      validateStage: validateStage,
    );
    final digests = {
      for (final path in planned)
        path: sha256.convert(utf8.encode(formatted[path]!)).toString(),
    };
    final planDigest = reviewPlan?.call(digests);
    final operation = journal && !dryRun
        ? CreateJournal(project).begin(digests)
        : null;
    final List<String> paths;
    try {
      paths = dryRun
          ? changes.preflight(formatted.keys)
          : changes.apply(formatted, onCreated: operation?.markCreated);
    } on WriteFailure catch (error) {
      if (operation == null) rethrow;
      throw WriteFailure(
        error.path,
        error.created,
        error.reason,
        transactionId: operation.id,
      );
    } on FormatException catch (error) {
      if (operation == null) rethrow;
      return _Result.error(2, 'write_conflict', error.message, {
        'transaction_id': operation.id,
      });
    }
    if (operation != null) {
      try {
        operation.complete();
      } on Exception catch (error) {
        if (error is! FileSystemException && error is! FormatException) rethrow;
        return _Result.error(
          4,
          'journal_incomplete',
          'Files were created, but the journal could not be finalized.',
          {'transaction_id': operation.id, 'files': paths},
        );
      }
    }
    return _Result.ok({
      'project': project.path,
      'dry_run': dryRun,
      'files': paths,
      'sha256': digests,
      if (planDigest != null) 'plan_sha256': planDigest,
      if (operation != null) 'transaction_id': operation.id,
    });
  }

  void _ensureJournalAllowed(Iterable<String> protectedPaths) {
    const storage = CreateJournal.storagePath;
    if (protectedPaths.any((path) {
      final key = path.toLowerCase();
      return key == storage ||
          key.startsWith('$storage/') ||
          storage.startsWith('$key/');
    })) {
      throw const FormatException(
        'Transaction storage overlaps a protected path.',
      );
    }
  }

  _Result _doctor(Project project) {
    return _Result.ok({
      'project': project.path,
      'initialized': project.initialized,
      'dart': Project.runningDartVersion,
      'host': Platform.operatingSystem,
      'flutter': _executableOnPath('flutter'),
      'flutter_sdk': MaintenanceService(project).flutterSdkEvidence(),
      'git': _executableOnPath('git'),
      'ai': 'unavailable',
      'platform_directories': project.platformDirectories(),
      'infrastructure_candidates': project.infrastructureCandidates(),
    });
  }

  int _write(
    _Result result,
    bool json,
    String operationId, {
    required bool quiet,
    required bool color,
  }) {
    if (json) {
      stdout.writeln(
        jsonEncode({
          'operation_id': operationId,
          'exit_code': result.code,
          'status': result.status,
          if (result.message != null) 'message': result.message,
          'data': result.data,
        }),
      );
    } else if (result.code != 0) {
      final message = result.message ?? result.status;
      stderr.writeln(color ? '\x1b[31m$message\x1b[0m' : message);
      if (result.data.isNotEmpty) {
        stderr.writeln(const JsonEncoder.withIndent('  ').convert(result.data));
      }
    } else if (!quiet) {
      stdout.writeln(
        result.message ??
            const JsonEncoder.withIndent('  ').convert(result.data),
      );
    }
    return result.code;
  }
}

String? _executableOnPath(String executable) {
  final windows = Platform.isWindows;
  final suffixes = windows ? ['.exe', '.bat', '.cmd'] : [''];
  for (final directory in (Platform.environment['PATH'] ?? '').split(
    windows ? ';' : ':',
  )) {
    if (directory.isEmpty) continue;
    for (final suffix in suffixes) {
      final candidate = File(p.join(directory, '$executable$suffix'));
      if (candidate.existsSync() &&
          (windows || candidate.statSync().mode & 0x49 != 0)) {
        return candidate.absolute.path;
      }
    }
  }
  return null;
}

_Invocation _parse(List<String> arguments) {
  final parser = ArgParser()..addOption('project');
  for (final flag in _globalFlags) {
    parser.addFlag(flag, negatable: false, abbr: flag == 'help' ? 'h' : null);
  }
  final globals = <String>[];
  final command = <String>[];
  for (var i = 0; i < arguments.length; i++) {
    final argument = arguments[i];
    if (argument == '--') {
      command.addAll(arguments.skip(i));
      break;
    } else if (argument == '--project') {
      globals.add(argument);
      if (i + 1 < arguments.length) globals.add(arguments[++i]);
    } else if (argument.startsWith('--project=') ||
        argument == '-h' ||
        argument.startsWith('--') &&
            _globalFlags.contains(argument.substring(2))) {
      globals.add(argument);
    } else {
      command.add(argument);
    }
  }
  final options = parser.parse(globals);
  if (options.flag('ai-required') && options.flag('no-ai')) {
    throw const FormatException(
      '--ai-required and --no-ai are mutually exclusive.',
    );
  }
  if (options.flag('quiet') && options.flag('verbose')) {
    throw const FormatException(
      '--quiet and --verbose are mutually exclusive.',
    );
  }
  return _Invocation(options, command);
}

void _requireCount(List<String> command, int count, String syntax) {
  if (command.length != count) throw FormatException('Usage: devkit $syntax');
}

typedef _ConfigEdit = ({
  List<int> baselineBytes,
  List<int> candidateBytes,
  String baselineSha256,
  String candidateSha256,
  List<String> protectedPaths,
  Map<String, Object?> evidence,
});

final class _Invocation {
  _Invocation(this.options, this.command);
  final ArgResults options;
  final List<String> command;
}

final class _Result {
  _Result.ok(this.data, [this.message]) : code = 0, status = 'ok';

  _Result.error(this.code, this.status, this.message, [this.data = const {}]);

  final int code;
  final String status;
  final String? message;
  final Map<String, Object?> data;
}
