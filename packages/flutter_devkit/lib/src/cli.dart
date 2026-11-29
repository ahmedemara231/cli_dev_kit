import 'dart:convert';
import 'dart:io';

import 'package:args/args.dart';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

import 'build_info.dart';
import 'changes.dart';
import 'contracts.dart';
import 'generation.dart';
import 'guidance.dart';
import 'project.dart';

const _usage =
    '''
DevKit $version

Usage: devkit [options] <command>

Commands
  init [--protect PATH] [--core-root PATH]   Initialize project configuration
  doctor                                    Report local tool and project availability
  status                                    Report project configuration state
  config show | validate                    Read or validate devkit.yaml
  profile list | inspect                    Show bundled and configured profiles
  make list | TYPE NAME [--var KEY=VALUE]   List or run local generators
  generator list                            List available generator types
  skill list                                Discover locally configured skills
  rule list | validate                      List or evaluate project rules
  validate [--fast | --deep]                Evaluate rules and report evidence gaps
  api import FILE [--name NAME]             Import a local OpenAPI contract
  api operations CONTRACT                   List imported operations
  api generate KIND NAME --contract CONTRACT --operation ID
                                            Generate a Flutter list or form

Options
  --project PATH                            Use this project root
  --json                                    Write one JSON result to stdout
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
  'dry-run',
  'non-interactive',
  'no-ai',
  'offline',
  'ai-required',
};

final class DevKitCli {
  DevKitCli({required this.stdout, required this.stderr});

  final StringSink stdout;
  final StringSink stderr;

  Future<int> run(List<String> arguments) async {
    final json = arguments
        .takeWhile((argument) => argument != '--')
        .contains('--json');
    final operationId =
        '${pid.toRadixString(36)}-${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';
    late final _Result result;
    try {
      result = await _dispatch(_parse(arguments));
    } on YamlException {
      return _write(
        _Result.error(2, 'invalid_yaml', 'Invalid YAML syntax.'),
        json,
        operationId,
      );
    } on FormatException catch (error) {
      return _write(
        _Result.error(2, 'invalid_input', error.message),
        json,
        operationId,
      );
    } on WriteFailure catch (error) {
      return _write(
        _Result.error(
          error.created.isEmpty ? 6 : 4,
          'write_failed',
          'Could not finish writing ${error.path}.',
          {
            'created': error.created,
            'path': error.path,
            'reason': error.reason,
          },
        ),
        json,
        operationId,
      );
    } on FileSystemException catch (error) {
      return _write(
        _Result.error(6, 'filesystem_error', error.message),
        json,
        operationId,
      );
    } on ProcessException catch (error) {
      return _write(
        _Result.error(6, 'process_error', error.message),
        json,
        operationId,
      );
    }
    return _write(result, json, operationId);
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
            verb == 'make' && command.length > 2 ||
            verb == 'api' &&
                command.length > 1 &&
                ['import', 'generate'].contains(command[1]))) {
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
      case 'profile':
        _requireCount(command, 2, 'profile list | inspect');
        final config = project.config(required: false);
        final active = config['profile'] as String? ?? 'minimal';
        if (command[1] == 'list') {
          return _Result.ok({
            'profiles': {'minimal', active}.toList(),
            'active': active,
          });
        }
        if (command[1] == 'inspect') {
          return _Result.ok({
            'id': active,
            'source': active == 'minimal' ? 'built-in' : 'project',
            'generators': GenerationService(project.root, config).types,
          });
        }
        throw const FormatException('Usage: devkit profile list | inspect');
      case 'make':
        return _make(
          project,
          command.skip(1).toList(),
          options.flag('dry-run'),
        );
      case 'generator':
        _requireCount(command, 2, 'generator list');
        if (command[1] != 'list') {
          throw const FormatException('Usage: devkit generator list');
        }
        return _generatorList(project);
      case 'skill':
        _requireCount(command, 2, 'skill list');
        if (command[1] != 'list') {
          throw const FormatException('Usage: devkit skill list');
        }
        return _Result.ok({
          'skills': GuidanceService(
            project.root,
            project.config(),
          ).listSkills(),
        });
      case 'rule':
        _requireCount(command, 2, 'rule list | validate');
        switch (command[1]) {
          case 'list':
            return _Result.ok({
              'rules': GuidanceService(
                project.root,
                project.config(),
              ).listRules(),
            });
          case 'validate':
            return _validate(project, ['--fast']);
          default:
            throw const FormatException('Usage: devkit rule list | validate');
        }
      case 'validate':
        return _validate(project, command.skip(1).toList());
      case 'api':
        return _api(project, command.skip(1).toList(), options.flag('dry-run'));
      case 'config':
        _requireCount(command, 2, 'config show | validate');
        final config = project.config();
        switch (command[1]) {
          case 'show':
            return _Result.ok({'project': project.path, 'config': config});
          case 'validate':
            GenerationService(project.root, config).types;
            GuidanceService(project.root, config).listRules();
            return _Result.ok({
              'valid': true,
              'schema_version': config['schema_version'],
            });
          default:
            throw const FormatException('Usage: devkit config show | validate');
        }
      default:
        throw FormatException('Unknown command: $verb');
    }
  }

  _Result _init(Project project, List<String> arguments, ArgResults options) {
    final parser = ArgParser()
      ..addMultiOption('core-root', splitCommas: false)
      ..addMultiOption('protect', splitCommas: false)
      ..addOption('profile', defaultsTo: 'minimal');
    final local = parser.parse(arguments);
    _requireCount(local.rest, 0, 'init [--core-root PATH] [--protect PATH]');
    final roots = local.multiOption('core-root');
    final profile = local.option('profile')!;
    if (!RegExp(r'^[a-z][a-z0-9_-]*$').hasMatch(profile)) {
      throw const FormatException('Profile must be a profile identifier.');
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
      'infrastructure_roots': roots,
      'protected_paths': protected.toList(),
    };
    // A JSON value on each line is valid YAML and escapes path literals safely.
    final content = StringBuffer();
    for (final entry in config.entries) {
      content.writeln('${entry.key}: ${jsonEncode(entry.value)}');
    }
    final changes = CreateFiles(project);
    final files = {configurationFile: content.toString()};
    final dryRun = options.flag('dry-run');
    final paths = dryRun ? changes.preflight(files.keys) : changes.apply(files);
    return _Result.ok({
      'project': project.path,
      'dry_run': dryRun,
      'files': paths,
      'config': config,
    });
  }

  _Result _generatorList(Project project) {
    final generation = GenerationService(project.root, project.config());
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
    final parser = ArgParser()..addMultiOption('var', splitCommas: false);
    final local = parser.parse(arguments);
    _requireCount(local.rest, 2, 'make TYPE NAME [--var KEY=VALUE]');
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
    final config = project.config();
    final files = GenerationService(
      project.root,
      config,
    ).render(local.rest[0], local.rest[1], variables: variables);
    return _apply(project, config, files, dryRun);
  }

  _Result _validate(Project project, List<String> arguments) {
    final parser = ArgParser()
      ..addFlag('fast', negatable: false)
      ..addFlag('deep', negatable: false);
    final local = parser.parse(arguments);
    _requireCount(local.rest, 0, 'validate [--fast | --deep]');
    final deep = local.flag('deep');
    if (deep && local.flag('fast')) {
      throw const FormatException('--fast and --deep are mutually exclusive.');
    }
    final findings = GuidanceService(project.root, project.config()).validate();
    final failed = findings.any(
      (item) => item['status'] == 'failed' && item['severity'] == 'error',
    );
    final pending = findings.any(
      (item) => item['status'] == 'pending' && item['severity'] == 'error',
    );
    final data = {
      'mode': deep ? 'deep' : 'fast',
      'findings': findings,
      if (deep)
        'missing_evidence': [
          'Behavioral and complete project acceptance checks.',
        ],
    };
    if (failed) {
      return _Result.error(
        3,
        'validation_failed',
        'One or more rules failed.',
        data,
      );
    }
    if (pending || deep) {
      return _Result.error(
        4,
        'partial',
        'Required verification evidence is missing.',
        data,
      );
    }
    return _Result.ok(data);
  }

  Future<_Result> _api(
    Project project,
    List<String> arguments,
    bool dryRun,
  ) async {
    const syntax = 'api import FILE | operations CONTRACT | generate KIND NAME';
    if (arguments.isEmpty) throw const FormatException('Usage: devkit $syntax');
    final config = project.config();
    final rest = arguments.skip(1).toList();
    switch (arguments.first) {
      case 'import':
        final local = (ArgParser()..addOption('name')).parse(rest);
        _requireCount(local.rest, 1, 'api import FILE [--name NAME]');
        final source = local.rest.single;
        final name = _identifier(
          local.option('name') ?? p.basenameWithoutExtension(source),
        );
        final file = File(project.resolve(source));
        if (!file.existsSync())
          throw const FormatException('OpenAPI source file was not found.');
        final document = readYamlObject(file);
        final operations = ContractService(document).operations();
        final changes = await _apply(project, config, {
          _contractPath(name): const JsonEncoder.withIndent('  ')
              .convert(document),
        }, dryRun);
        return _Result.ok({
          ...changes.data,
          'contract': name,
          'operations': operations,
        });
      case 'operations':
        _requireCount(rest, 1, 'api operations CONTRACT');
        final service = _loadContract(project, rest.single);
        return _Result.ok({
          'contract': rest.single,
          'operations': service.operations(),
        });
      case 'generate':
        final local =
            (ArgParser()
                  ..addOption('contract')
                  ..addOption('operation'))
                .parse(rest);
        _requireCount(
          local.rest,
          2,
          'api generate KIND NAME --contract ID --operation ID',
        );
        final contract = local.option('contract');
        final operation = local.option('operation');
        if (contract == null || operation == null) {
          throw const FormatException('Provide --contract and --operation.');
        }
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
        final files = _loadContract(project, contract).render(
          operation,
          local.rest[1],
          kind: local.rest[0],
          useMaterialUi: dependencies.containsKey('material_ui'),
        );
        return _apply(project, config, files, dryRun);
      default:
        throw const FormatException('Usage: devkit $syntax');
    }
  }

  ContractService _loadContract(Project project, String name) {
    final path = _contractPath(_identifier(name));
    final file = File(project.resolve(path));
    if (!file.existsSync()) {
      throw FormatException('Unknown imported contract: $name');
    }
    return ContractService(readYamlObject(file));
  }

  String _contractPath(String name) => '.devkit/contracts/$name.json';

  String _identifier(String value) {
    if (!RegExp(r'^[a-z][a-z0-9_]*$').hasMatch(value)) {
      throw const FormatException('Expected a lower_snake_case identifier.');
    }
    return value;
  }

  Future<_Result> _apply(
    Project project,
    Map<String, dynamic> config,
    Map<String, String> files,
    bool dryRun,
  ) async {
    final changes = CreateFiles(
      project,
      protectedPaths: [
        ...stringList(config['infrastructure_roots'], 'infrastructure_roots'),
        ...stringList(config['protected_paths'], 'protected_paths'),
      ],
    );
    changes.preflight(files.keys);
    final formatted = await formatDartFiles(files);
    final paths = dryRun
        ? changes.preflight(formatted.keys)
        : changes.apply(formatted);
    return _Result.ok({
      'project': project.path,
      'dry_run': dryRun,
      'files': paths,
    });
  }

  _Result _doctor(Project project) {
    return _Result.ok({
      'project': project.path,
      'initialized': project.initialized,
      'dart': Platform.version.split(' ').first,
      'host': Platform.operatingSystem,
      'flutter': _executableOnPath('flutter'),
      'git': _executableOnPath('git'),
      'ai': 'unavailable',
      'platform_directories': [
        for (final name in [
          'android',
          'ios',
          'linux',
          'macos',
          'web',
          'windows',
        ])
          if (Directory(p.join(project.path, name)).existsSync()) name,
      ],
    });
  }

  int _write(_Result result, bool json, String operationId) {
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
      stderr.writeln(result.message ?? result.status);
      if (result.data.isNotEmpty) {
        stderr.writeln(const JsonEncoder.withIndent('  ').convert(result.data));
      }
    } else {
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
  return _Invocation(options, command);
}

void _requireCount(List<String> command, int count, String syntax) {
  if (command.length != count) throw FormatException('Usage: devkit $syntax');
}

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
