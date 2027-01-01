import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory executableDirectory;
  late String executable;
  late Directory root;
  late Map<String, String> gitEnvironment;
  final gitAvailable = _gitAvailable();
  const project = 'packages/app';
  const packageName = 'impact_fixture';
  const indexRegistry = '.devkit/registry/index';
  const refreshRegistry = '.devkit/registry/index-refresh';
  const privateToolingContent = 'unshared_tooling_content';

  setUpAll(() async {
    executableDirectory = Directory.systemTemp.createTempSync('devkit-cli-');
    executable = p.join(executableDirectory.path, 'devkit.dill');
    final result = await Process.run(Platform.resolvedExecutable, [
      'compile',
      'kernel',
      'bin/devkit.dart',
      '-o',
      executable,
    ]);
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
  });
  tearDownAll(() => executableDirectory.deleteSync(recursive: true));

  setUp(() {
    root = Directory.systemTemp.createTempSync('devkit-git-impact-');
    gitEnvironment = {
      for (final entry in Platform.environment.entries)
        if (!entry.key.toUpperCase().startsWith('GIT_')) entry.key: entry.value,
      'GIT_CONFIG_NOSYSTEM': '1',
      'GIT_CONFIG_GLOBAL': Platform.isWindows ? 'NUL' : '/dev/null',
      'GIT_CEILING_DIRECTORIES': root.parent.resolveSymbolicLinksSync(),
    };
  });
  tearDown(() => root.deleteSync(recursive: true));

  String absolute(String path) => p.joinAll([root.path, ...path.split('/')]);

  Set<String> projectEntries() =>
      Directory(absolute(project))
          .listSync(recursive: true, followLinks: false)
          .map((entry) => entry.path)
          .toSet();

  File write(String path, String content) => File(absolute(path))
    ..createSync(recursive: true)
    ..writeAsStringSync(content);

  String git(List<String> arguments) {
    final result = Process.runSync(
      'git',
      arguments,
      workingDirectory: root.path,
      environment: gitEnvironment,
      includeParentEnvironment: false,
    );
    expect(result.exitCode, 0, reason: result.stderr as String);
    return (result.stdout as String).trim();
  }

  void commitBaseline() {
    git(['init', '-q']);
    git(['config', 'user.email', 'fixture@example.invalid']);
    git(['config', 'user.name', 'Fixture']);
    git(['config', 'commit.gpgsign', 'false']);
    git(['config', 'core.autocrlf', 'false']);
    git(['add', '.']);
    git(['commit', '-qm', 'Fixture baseline']);
  }

  Future<Map<String, dynamic>> cli(int expected, List<String> command) async {
    final result = await Process.run(
      Platform.resolvedExecutable,
      [
        executable,
        '--project',
        absolute(project),
        '--json',
        '--offline',
        '--no-ai',
        ...command,
      ],
      environment: gitEnvironment,
      includeParentEnvironment: false,
    );
    expect(result.stderr, isEmpty);
    final report = jsonDecode(result.stdout as String) as Map<String, dynamic>;
    expect(result.exitCode, expected, reason: report.toString());
    expect(report['exit_code'], expected);
    if (command.contains('--include-declarations') ||
        (command.first == 'index' &&
            command.elementAtOrNull(1) != '--snapshot')) {
      expect(report.toString(), isNot(contains(root.path)));
    }
    if (command.first == 'index') {
      expect(report.toString(), isNot(contains(privateToolingContent)));
    }
    return report['data'] as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> impact(
    int expected, {
    bool includeDeclarations = false,
    String? base,
    String? baseSnapshot,
  }) => cli(expected, [
    'impact',
    '--git-diff',
    if (base != null) ...['--base', base],
    if (baseSnapshot != null) ...['--base-snapshot', baseSnapshot],
    if (includeDeclarations) '--include-declarations',
  ]);

  Future<Map<String, dynamic>> changedIndex(int expected) =>
      cli(expected, ['index', '--changed-only']);

  Map<String, Object?> fingerprinted(String path, List<int> bytes) => {
    'path': path,
    'status': 'fingerprinted',
    'sha256': sha256.convert(bytes).toString(),
    'bytes': bytes.length,
  };

  Map<String, String> invalidationInput(
    String path,
    String kind, {
    String status = 'changed',
  }) => {'path': path, 'kind': kind, 'status': status};

  Map<String, dynamic> declarationEvidence(
    Map<String, dynamic> report,
    Map<String, dynamic> baseline,
  ) {
    final evidence =
        report.remove('declaration_evidence') as Map<String, dynamic>;
    expect(report, baseline);
    expect(evidence['limitations'], isNotEmpty);
    return evidence;
  }

  String library(String name) => 'package:$packageName/core/$name.dart';

  Map<String, Object?> declaration(
    String libraryName,
    String name,
    int line, {
    String kind = 'class',
  }) => {
    'id': '${library(libraryName)}#$name',
    'name': name,
    'kind': kind,
    'library_uri': library(libraryName),
    'line': line,
  };

  Map<String, Object?> node(String name) => {
    'id': library(name),
    'sources': ['lib/core/$name.dart'],
  };

  Map<String, Object?> indexed(String name) => {
    'path': 'lib/core/$name.dart',
    'status': 'indexed',
    'libraries': [library(name)],
  };

  void createIndexedProject({bool includeTests = false}) {
    write('.gitignore', '$project/.dart_tool/\n');
    write('$project/devkit.yaml', '''
schema_version: 1
profile: minimal
infrastructure_roots: [lib/core${includeTests ? ', test' : ''}]
''');
    write(
      '$project/pubspec.yaml',
      'name: $packageName\nenvironment:\n  sdk: ^3.13.0\n',
    );
    write(
      '$project/.dart_tool/package_config.json',
      jsonEncode({
        'configVersion': 2,
        'packages': [
          {
            'name': packageName,
            'rootUri': '../',
            'packageUri': 'lib/',
            'languageVersion': '3.13',
          },
        ],
      }),
    );
    write('$project/lib/core/base.dart', 'class Base {}\n');
    write(
      '$project/lib/core/working.dart',
      "import 'base.dart';\nclass Working extends Base {}\n",
    );
    write('$project/lib/core/direct.dart', '''
import 'dart:async';
import 'working.dart';
Future<Working> create() async => Working();
''');
    write(
      '$project/lib/core/screen.dart',
      "import 'direct.dart';\nObject show() => create();\n",
    );
  }

  test(
    'fingerprints exact current Git bytes only within scoped Dart paths',
    () async {
      createIndexedProject();
      File(absolute('.gitignore')).writeAsStringSync(
        '$project/lib/core/ignored.dart\n',
        mode: FileMode.append,
      );
      const sibling = 'packages/other/lib/core/base.dart';
      write(sibling, 'class Outside {}\n');
      write('$project/lib/core/old.dart', 'class Moved {}\n');
      write('$project/lib/core/deleted.dart', 'class Removed {}\n');
      commitBaseline();
      final clean = await changedIndex(0);
      expect(clean['status'], 'clean');
      expect(clean['source_scope'], 'available');
      expect(clean['paths'], isEmpty);
      expect(clean['invalidation_inputs'], isEmpty);

      const sourceMarker = 'unshared_source_content';
      final modelBytes = utf8.encode(
        "class Base {}\r\n// café $sourceMarker\r\n",
      );
      final renameBytes = utf8.encode('class Moved {}\n// current rename\n');
      const newBytes = [0xff, 0x00, 0x0d, 0x0a];
      final model = write('$project/lib/core/base.dart', 'class Staged {}\n');
      git(['add', '$project/lib/core/base.dart']);
      model.writeAsBytesSync(modelBytes);
      git([
        'mv',
        '$project/lib/core/old.dart',
        '$project/lib/core/renamed.dart',
      ]);
      final renamed = File(absolute('$project/lib/core/renamed.dart'))
        ..writeAsBytesSync(renameBytes);
      final untracked = write('$project/lib/core/untracked.dart', '')
        ..writeAsBytesSync(newBytes);
      File(absolute('$project/lib/core/deleted.dart')).deleteSync();
      write(sibling, 'class OutsideChanged {}\n');
      write('$project/lib/core/ignored.dart', 'class Ignored {}\n');
      write('$project/lib/core/notes.txt', 'Non-Dart file\n');
      write('$project/lib/core_extra/other.dart', 'class Adjacent {}\n');
      write('$project/test/support.dart', 'class Support {}\n');
      write('$project/.dart_tool/package_config.json', privateToolingContent);
      File(absolute('$project/devkit.yaml')).writeAsStringSync(
        '# Configuration-only change\n',
        mode: FileMode.append,
      );

      final entriesBefore = projectEntries();
      final head = git(['rev-parse', 'HEAD']);
      final index = File(absolute('.git/index'));
      final indexBefore = index.readAsBytesSync();
      final report = await changedIndex(0);
      expect(report['status'], 'available');
      expect(report['roots'], ['lib/core']);
      expect(report['source_scope'], 'available');
      expect(
        report['change_set'],
        allOf(
          containsPair('source', 'git_worktree'),
          containsPair('status', 'available'),
        ),
      );
      expect(report['limits'], {
        'max_files': 128,
        'max_bytes_per_file': 1024 * 1024,
      });
      expect(report['limitations'], isNotEmpty);
      expect(report['paths'], [
        fingerprinted('lib/core/base.dart', modelBytes),
        {'path': 'lib/core/deleted.dart', 'status': 'removed'},
        {'path': 'lib/core/old.dart', 'status': 'removed'},
        fingerprinted('lib/core/renamed.dart', renameBytes),
        fingerprinted('lib/core/untracked.dart', newBytes),
      ]);
      expect(report['invalidation_inputs'], [
        invalidationInput('devkit.yaml', 'devkit_configuration'),
      ]);
      expect(report.toString(), isNot(contains(sourceMarker)));
      expect(await changedIndex(0), report);
      expect(model.readAsBytesSync(), modelBytes);
      expect(renamed.readAsBytesSync(), renameBytes);
      expect(untracked.readAsBytesSync(), newBytes);
      expect(projectEntries(), entriesBefore);
      expect(index.readAsBytesSync(), indexBefore);
      expect(git(['rev-parse', 'HEAD']), head);
      await cli(2, ['index', '--changed-only', 'unexpected']);
    },
    skip: gitAvailable ? false : 'Git is unavailable.',
  );

  test('captures exact scoped Git provenance in source baselines', () async {
    createIndexedProject();
    File(absolute('.gitignore'))
        .writeAsStringSync('$project/$indexRegistry/\n', mode: FileMode.append);
    const siblingPath = 'packages/other/lib/core/sibling.dart';
    write(siblingPath, 'class Sibling {}\n');
    commitBaseline();
    write(siblingPath, 'class ChangedSibling {}\n');
    const sourcePath = 'lib/core/base.dart';
    final source = File(absolute('$project/$sourcePath'));
    final sourceBytes = source.readAsBytesSync();
    final index = File(absolute('.git/index'));
    final indexBytes = index.readAsBytesSync();
    final head = git(['rev-parse', 'HEAD']);
    final cleanGit = {'status': 'clean', 'head': head};

    const cleanId = 'clean_source_baseline';
    const cleanPath = '$indexRegistry/$cleanId.json';
    const capture = ['index', '--snapshot', cleanId, '--include-git'];
    final cleanFile = File(absolute('$project/$cleanPath'));
    final entries = projectEntries();
    final preview = await cli(0, [...capture, '--dry-run']);
    expect(preview['git'], cleanGit);
    expect(preview['dry_run'], isTrue);
    expect(preview['files'], [cleanPath]);
    expect(projectEntries(), entries);
    expect(cleanFile.existsSync(), isFalse);

    final applied = await cli(0, capture);
    final cleanBytes = cleanFile.readAsBytesSync();
    final digest = sha256.convert(cleanBytes).toString();
    final cleanMetadata = {
      'id': cleanId,
      'schema_version': 2,
      'sha256': digest,
      'git': cleanGit,
    };
    expect(applied['git'], cleanGit);
    expect(applied['inventory'], preview['inventory']);
    expect(applied['sha256'], {cleanPath: digest});
    expect(applied['sha256'], preview['sha256']);
    final clean = await cli(0, ['index', 'inspect', cleanId]);
    expect(clean['snapshot'], cleanMetadata);
    expect(
      clean['paths'],
      contains(equals(fingerprinted(sourcePath, sourceBytes))),
    );
    expect(source.readAsBytesSync(), sourceBytes);
    expect(index.readAsBytesSync(), indexBytes);

    const legacyId = 'legacy_source_baseline';
    final legacy = await cli(0, ['index', '--snapshot', legacyId]);
    final legacyFile = File(absolute('$project/$indexRegistry/$legacyId.json'));
    final legacyDigest = sha256
        .convert(legacyFile.readAsBytesSync())
        .toString();
    expect(legacy, isNot(contains('git')));
    final earlier = await cli(0, ['index', 'inspect', legacyId]);
    expect(earlier['snapshot'], {
      'id': legacyId,
      'schema_version': 1,
      'sha256': legacyDigest,
    });
    expect(earlier['paths'], clean['paths']);

    final dirtySource = utf8.encode(
      'class Base {}\r\n// $privateToolingContent\r\n',
    );
    source.writeAsBytesSync(dirtySource);
    const dirtyId = 'dirty_source_baseline';
    const dirtyPath = '$indexRegistry/$dirtyId.json';
    final dirtyGit = {'status': 'dirty', 'head': head};
    final captured = await cli(0, [
      'index',
      '--snapshot',
      dirtyId,
      '--include-git',
    ]);
    final dirtyBytes = File(absolute('$project/$dirtyPath')).readAsBytesSync();
    expect(captured['git'], dirtyGit);
    expect(utf8.decode(dirtyBytes), isNot(contains(privateToolingContent)));
    final dirty = await cli(0, ['index', 'inspect', dirtyId]);
    expect(dirty['snapshot'], {
      'id': dirtyId,
      'schema_version': 2,
      'sha256': sha256.convert(dirtyBytes).toString(),
      'git': dirtyGit,
    });
    expect(
      dirty['paths'],
      contains(equals(fingerprinted(sourcePath, dirtySource))),
    );
    expect(await cli(0, ['index', 'inspect', cleanId]), clean);
    final compared = await cli(0, ['index', 'diff', cleanId]);
    expect(compared['snapshot'], cleanMetadata);
    expect(source.readAsBytesSync(), dirtySource);
    expect(cleanFile.readAsBytesSync(), cleanBytes);
    expect(index.readAsBytesSync(), indexBytes);
    expect(git(['rev-parse', 'HEAD']), head);
  }, skip: gitAvailable ? false : 'Git is unavailable.');

  test('retains source baselines when Git provenance is unavailable', () async {
    createIndexedProject();
    const id = 'ungit_source_baseline';
    final captured = await cli(0, ['index', '--snapshot', id, '--include-git']);
    expect(captured['git'], {'status': 'unavailable'});
    final file = File(absolute('$project/$indexRegistry/$id.json'));
    final bytes = file.readAsBytesSync();
    final inspected = await cli(0, ['index', 'inspect', id]);
    expect(inspected['snapshot'], {
      'id': id,
      'schema_version': 2,
      'sha256': sha256.convert(bytes).toString(),
      'git': {'status': 'unavailable'},
    });
    expect(inspected['paths'], isNotEmpty);
    final committed = await cli(4, ['index', 'diff', id, '--committed']);
    expect(committed['change_set'], {
      'source': 'git_commit_range',
      'status': 'unavailable',
      'path_count': 0,
      'reason': 'The source baseline needs clean Git provenance.',
    });
    expect(committed, isNot(contains('current_git')));
    expect(committed['changed'], isEmpty);
    expect(file.readAsBytesSync(), bytes);
  });

  test(
    'compares exact committed source candidates against a clean baseline',
    () async {
      createIndexedProject();
      File(
        absolute('.gitignore'),
      ).writeAsStringSync('$project/$indexRegistry/\n', mode: FileMode.append);
      const modified = 'lib/core/base.dart';
      const removed = 'lib/core/deleted.dart';
      const added = 'lib/core/extra.dart';
      const sibling = 'packages/other/lib/core/sibling.dart';
      write('$project/$removed', 'class Deleted {}\n');
      write(sibling, 'class Sibling {}\n');
      commitBaseline();
      final base = git(['rev-parse', 'HEAD']);
      final source = File(absolute('$project/$modified'));
      final originalBytes = source.readAsBytesSync();
      const id = 'committed_baseline';
      await cli(0, ['index', '--snapshot', id, '--include-git']);
      final snapshot = File(absolute('$project/$indexRegistry/$id.json'));
      final snapshotBytes = snapshot.readAsBytesSync();
      const command = ['index', 'diff', id, '--committed'];
      Map<String, Object?> range(
        String head,
        int paths, {
        bool dirty = false,
      }) => {
        'source': 'git_commit_range',
        'base': base,
        'head': head,
        'worktree_dirty': dirty,
        'status': 'available',
        'path_count': paths,
      };
      Map<String, String> fingerprintChange(List<int> after) => {
        'path': modified,
        'before_sha256': sha256.convert(originalBytes).toString(),
        'after_sha256': sha256.convert(after).toString(),
      };

      final equal = await cli(0, command);
      expect(equal['comparison_mode'], 'git_committed');
      expect(equal['snapshot'], {
        'id': id,
        'schema_version': 2,
        'sha256': sha256.convert(snapshotBytes).toString(),
        'git': {'status': 'clean', 'head': base},
      });
      expect(equal['change_set'], range(base, 0));
      expect(equal['current_git'], {'status': 'clean', 'head': base});
      expect(equal['coverage'], {
        'baseline_status': 'available',
        'current_status': 'clean',
        'scope_match': true,
        'membership': 'committed_candidates',
      });
      for (final field in [
        'added',
        'removed',
        'changed',
        'unchanged',
        'unresolved',
        'absent_from_both',
        'invalidation_inputs',
      ]) {
        expect(equal[field], isEmpty, reason: field);
      }

      final committedBytes = utf8.encode('class Base { final value = 1; }\r\n');
      source.writeAsBytesSync(committedBytes);
      final addedFile = write('$project/$added', 'class Added {}\n');
      File(absolute('$project/$removed')).deleteSync();
      File(
        absolute('$project/devkit.yaml'),
      ).writeAsStringSync('# $privateToolingContent\n', mode: FileMode.append);
      write(sibling, 'class SiblingUpdated {}\n');
      git(['add', '.']);
      git(['commit', '-qm', 'Change the scoped fixture']);
      final head = git(['rev-parse', 'HEAD']);
      final index = File(absolute('.git/index'));
      final indexBytes = index.readAsBytesSync();
      final committed = await cli(0, command);
      expect(committed['status'], 'available');
      expect(committed['comparison_mode'], 'git_committed');
      expect(committed['change_set'], range(head, 4));
      expect(committed['current_git'], {'status': 'clean', 'head': head});
      expect(committed['coverage'], {
        'baseline_status': 'available',
        'current_status': 'available',
        'scope_match': true,
        'membership': 'committed_candidates',
      });
      expect(committed['invalidation_inputs'], [
        invalidationInput('devkit.yaml', 'devkit_configuration'),
      ]);
      expect(committed['added'], [added]);
      expect(committed['removed'], [removed]);
      expect(committed['changed'], [fingerprintChange(committedBytes)]);
      expect(committed['unchanged'], isEmpty);
      expect(committed['unresolved'], isEmpty);

      final full = await cli(0, ['index', 'diff', id]);
      expect(full, isNot(contains('comparison_mode')));
      expect(full, isNot(contains('change_set')));
      expect(full['coverage'], containsPair('membership', 'complete'));
      expect(full['unchanged'], [
        'lib/core/direct.dart',
        'lib/core/screen.dart',
        'lib/core/working.dart',
      ]);
      expect(full['changed'], committed['changed']);

      final dirtyBytes = utf8.encode('class Base { final value = 2; }\n');
      source.writeAsBytesSync(dirtyBytes);
      write('$project/lib/core/dirty_only.dart', 'class WorkingTreeOnly {}\n');
      write('$project/pubspec.lock', 'packages: {}\n');
      final entries = projectEntries();
      final dirty = await cli(4, command);
      expect(dirty['status'], 'partial');
      expect(dirty['change_set'], range(head, 4, dirty: true));
      expect(dirty['current_git'], {'status': 'dirty', 'head': head});
      expect(dirty['coverage'], containsPair('membership', 'partial'));
      expect(dirty['invalidation_inputs'], committed['invalidation_inputs']);
      expect(dirty['added'], isEmpty);
      expect(dirty['removed'], isEmpty);
      expect(dirty['changed'], [fingerprintChange(dirtyBytes)]);
      expect(dirty['unchanged'], isEmpty);
      expect(dirty['unresolved'], [
        {
          'path': removed,
          'baseline_status': 'fingerprinted',
          'current_status': 'removed',
        },
        {
          'path': added,
          'baseline_status': 'not_observed',
          'current_status': 'fingerprinted',
        },
      ]);
      expect(projectEntries(), entries);
      expect(index.readAsBytesSync(), indexBytes);
      expect(git(['rev-parse', 'HEAD']), head);
      expect(snapshot.readAsBytesSync(), snapshotBytes);
      expect(source.readAsBytesSync(), dirtyBytes);
      expect(addedFile.readAsStringSync(), 'class Added {}\n');
    },
    skip: gitAvailable ? false : 'Git is unavailable.',
  );

  test(
    'needs clean captured Git provenance for committed source comparisons',
    () async {
      createIndexedProject();
      File(
        absolute('.gitignore'),
      ).writeAsStringSync('$project/$indexRegistry/\n', mode: FileMode.append);
      commitBaseline();
      const legacyId = 'legacy_committed_baseline';
      const dirtyId = 'dirty_committed_baseline';
      await cli(0, ['index', '--snapshot', legacyId]);
      write('$project/lib/core/base.dart', 'class Base { final value = 1; }\n');
      final captured = await cli(0, [
        'index',
        '--snapshot',
        dirtyId,
        '--include-git',
      ]);
      expect(captured['git'], containsPair('status', 'dirty'));
      git(['add', '.']);
      git(['commit', '-qm', 'Commit changes after the baselines']);

      for (final id in [legacyId, dirtyId]) {
        final report = await cli(4, ['index', 'diff', id, '--committed']);
        expect(report['status'], 'partial');
        expect(report['comparison_mode'], 'git_committed');
        expect(
          report['change_set'],
          allOf(
            containsPair('source', 'git_commit_range'),
            containsPair('status', 'unavailable'),
            containsPair('path_count', 0),
            containsPair('reason', contains('clean Git provenance')),
          ),
        );
        expect(report, isNot(contains('current_git')));
        expect(report['coverage'], containsPair('membership', 'partial'));
        for (final field in [
          'added',
          'removed',
          'changed',
          'unchanged',
          'unresolved',
          'absent_from_both',
          'invalidation_inputs',
        ]) {
          expect(report[field], isEmpty, reason: '$id $field');
        }
        final full = await cli(0, ['index', 'diff', id]);
        expect(full['coverage'], containsPair('membership', 'complete'));
      }
    },
    skip: gitAvailable ? false : 'Git is unavailable.',
  );

  test('previews and stores a source refresh with observed and carried fingerprints', () async {
    createIndexedProject();
    const ignored = 'lib/core/ignored.dart';
    const protectedId = 'protected_refresh';
    File(absolute('$project/devkit.yaml')).writeAsStringSync(
      'protected_paths: [$refreshRegistry/$protectedId.json]\n',
      mode: FileMode.append,
    );
    File(absolute('.gitignore')).writeAsStringSync(
      '$project/$indexRegistry/\n$project/$refreshRegistry/\n$project/$ignored\n',
      mode: FileMode.append,
    );
    const id = 'refresh_base';
    const modified = 'lib/core/base.dart';
    const removed = 'lib/core/deleted.dart';
    const added = 'lib/core/extra.dart';
    final deleted = write('$project/$removed', 'class Deleted {}\n');
    commitBaseline();
    final base = git(['rev-parse', 'HEAD']);
    await cli(0, ['index', '--snapshot', id, '--include-git']);
    final snapshot = File(absolute('$project/$indexRegistry/$id.json'));
    final snapshotBytes = snapshot.readAsBytesSync();
    const carried = [
      'lib/core/direct.dart',
      'lib/core/screen.dart',
      'lib/core/working.dart',
    ];
    final carriedBytes = {
      for (final path in carried)
        path: File(absolute('$project/$path')).readAsBytesSync(),
    };

    final modifiedBytes = utf8.encode('class Base { final value = 1; }\r\n');
    final newBytes = utf8.encode('class Added {}\r\n');
    final source = File(absolute('$project/$modified'))
      ..writeAsBytesSync(modifiedBytes);
    final addition = write('$project/$added', '')..writeAsBytesSync(newBytes);
    deleted.deleteSync();
    git(['add', '.']);
    git(['commit', '-qm', 'Change the source refresh candidates']);
    write('$project/$ignored', '').writeAsBytesSync(Uint8List(1024 * 1024 + 1));

    final entries = projectEntries();
    final index = File(absolute('.git/index'));
    final indexBytes = index.readAsBytesSync();
    final head = git(['rev-parse', 'HEAD']);
    final comparison = await cli(0, ['index', 'diff', id, '--committed']);
    const command = ['index', 'refresh', id];
    final preview = await cli(0, command);
    expect(preview['status'], 'available');
    expect(preview['comparison'], comparison);
    expect(preview['blocked_reasons'], isEmpty);
    expect(preview['limitations'], isNotEmpty);
    Map<String, Object?> proposed(
      String path,
      List<int> bytes,
      String evidence,
    ) => {
      'path': path,
      'sha256': sha256.convert(bytes).toString(),
      'bytes': bytes.length,
      'evidence': evidence,
    };
    expect(preview['proposed_paths'], [
      proposed(modified, modifiedBytes, 'observed'),
      proposed(carried[0], carriedBytes[carried[0]]!, 'carried'),
      proposed(added, newBytes, 'observed'),
      proposed(carried[1], carriedBytes[carried[1]]!, 'carried'),
      proposed(carried[2], carriedBytes[carried[2]]!, 'carried'),
    ]);
    expect(await cli(0, command), preview);
    expect(projectEntries(), entries);
    expect(snapshot.readAsBytesSync(), snapshotBytes);
    expect(index.readAsBytesSync(), indexBytes);
    expect(git(['rev-parse', 'HEAD']), head);
    expect(source.readAsBytesSync(), modifiedBytes);
    expect(addition.readAsBytesSync(), newBytes);
    expect(deleted.existsSync(), isFalse);

    const refreshId = 'saved_refresh';
    const relative = '$refreshRegistry/$refreshId.json';
    const save = [...command, '--snapshot', refreshId];
    final recordFile = File(absolute('$project/$relative'));
    await cli(2, [...command, '--snapshot', protectedId]);
    expect(projectEntries(), entries);

    final dryRun = await cli(0, [...save, '--dry-run']);
    expect(dryRun['refresh'], refreshId);
    expect(dryRun['dry_run'], isTrue);
    expect(dryRun['files'], [relative]);
    for (final entry in preview.entries) {
      expect(dryRun[entry.key], entry.value, reason: entry.key);
    }
    expect(recordFile.existsSync(), isFalse);
    expect(projectEntries(), entries);

    final saved = await cli(0, save);
    final recordBytes = recordFile.readAsBytesSync();
    final recordDigest = sha256.convert(recordBytes).toString();
    expect(saved['refresh'], refreshId);
    expect(saved['dry_run'], isFalse);
    expect(saved['files'], [relative]);
    expect(saved['sha256'], {relative: recordDigest});
    expect(saved['sha256'], dryRun['sha256']);
    for (final entry in preview.entries) {
      expect(saved[entry.key], entry.value, reason: entry.key);
    }
    expect(projectEntries(), {
      ...entries,
      absolute('$project/$refreshRegistry'),
      recordFile.path,
    });
    await cli(2, save);

    const inspect = ['index', 'inspect-refresh', refreshId];
    final stored = await cli(0, inspect);
    expect(stored['status'], 'available');
    expect(stored['refresh'], {
      'id': refreshId,
      'schema_version': 1,
      'sha256': recordDigest,
    });
    expect(stored['base_snapshot'], {
      'id': id,
      'sha256': sha256.convert(snapshotBytes).toString(),
      'head': base,
    });
    expect(stored['head'], head);
    expect(stored['roots'], ['lib/core']);
    expect(stored['paths'], preview['proposed_paths']);

    const malformed = 'profile: [broken\n';
    final config = write('$project/devkit.yaml', malformed);
    expect(await cli(0, inspect), stored);
    expect(config.readAsStringSync(), malformed);
    expect(recordFile.readAsBytesSync(), recordBytes);
    expect(snapshot.readAsBytesSync(), snapshotBytes);
    expect(index.readAsBytesSync(), indexBytes);
    expect(git(['rev-parse', 'HEAD']), head);
    expect(source.readAsBytesSync(), modifiedBytes);
    expect(addition.readAsBytesSync(), newBytes);
    expect(deleted.existsSync(), isFalse);

    final corrupt = jsonDecode(utf8.decode(recordBytes)) as Map;
    ((corrupt['paths'] as List).first as Map)['evidence'] =
        privateToolingContent;
    final invalid = write(
      '$project/$refreshRegistry/damaged.json',
      jsonEncode(corrupt),
    );
    await cli(2, ['index', 'inspect-refresh', 'damaged']);
    expect(invalid.readAsStringSync(), jsonEncode(corrupt));
  }, skip: gitAvailable ? false : 'Git is unavailable.');

  test(
    'blocks source refresh on dirty evidence and configuration invalidation',
    () async {
      createIndexedProject();
      File(
        absolute('.gitignore'),
      ).writeAsStringSync('$project/$indexRegistry/\n', mode: FileMode.append);
      commitBaseline();
      const id = 'blocked_refresh_base';
      await cli(0, ['index', '--snapshot', id, '--include-git']);
      final snapshot = File(absolute('$project/$indexRegistry/$id.json'));
      final snapshotBytes = snapshot.readAsBytesSync();
      const commitContents = 'class Base { final value = 1; }\n';
      final source = write('$project/lib/core/base.dart', commitContents);
      git(['add', '.']);
      git(['commit', '-qm', 'Change a tracked source']);

      const command = ['index', 'refresh', id];
      const compare = ['index', 'diff', id, '--committed'];
      const dirtyContents = 'class Base { final value = 2; }\n';
      source.writeAsStringSync(dirtyContents);
      final index = File(absolute('.git/index'));
      final dirtyIndex = index.readAsBytesSync();
      final dirtyEntries = projectEntries();
      final dirty = await cli(4, command);
      expect(dirty['status'], 'partial');
      expect(dirty['blocked_reasons'], ['incomplete_comparison']);
      expect(dirty['proposed_paths'], isEmpty);
      expect(dirty['comparison'], await cli(4, compare));
      final refusedDirty = await cli(4, [
        ...command,
        '--snapshot',
        'dirty_attempt',
      ]);
      expect(refusedDirty['blocked_reasons'], dirty['blocked_reasons']);
      expect(refusedDirty['proposed_paths'], isEmpty);
      expect(refusedDirty['comparison'], dirty['comparison']);
      expect(
        dirty['comparison'],
        containsPair('current_git', {
          'status': 'dirty',
          'head': git(['rev-parse', 'HEAD']),
        }),
      );
      expect(source.readAsStringSync(), dirtyContents);
      expect(projectEntries(), dirtyEntries);
      expect(index.readAsBytesSync(), dirtyIndex);

      source.writeAsStringSync(commitContents);
      final lock = write('$project/pubspec.lock', 'packages: {}\n');
      git(['add', '$project/pubspec.lock']);
      git(['commit', '-qm', 'Change dependency invalidation input']);
      final configIndex = index.readAsBytesSync();
      final configEntries = projectEntries();
      final invalidated = await cli(4, command);
      expect(invalidated['status'], 'partial');
      expect(invalidated['blocked_reasons'], ['invalidation_inputs_changed']);
      expect(invalidated['proposed_paths'], isEmpty);
      final refusedConfig = await cli(4, [
        ...command,
        '--snapshot',
        'invalidated_attempt',
      ]);
      expect(refusedConfig['blocked_reasons'], invalidated['blocked_reasons']);
      expect(refusedConfig['proposed_paths'], isEmpty);
      expect(refusedConfig['comparison'], invalidated['comparison']);
      final committed = await cli(0, compare);
      expect(invalidated['comparison'], committed);
      expect(committed['invalidation_inputs'], [
        invalidationInput('pubspec.lock', 'dependency_lock'),
      ]);
      expect(source.readAsStringSync(), commitContents);
      expect(lock.readAsStringSync(), 'packages: {}\n');
      expect(projectEntries(), configEntries);
      expect(index.readAsBytesSync(), configIndex);
      expect(snapshot.readAsBytesSync(), snapshotBytes);
    },
    skip: gitAvailable ? false : 'Git is unavailable.',
  );

  test(
    'blocks a source refresh proposal that exceeds the fingerprint budget',
    () async {
      createIndexedProject();
      write('$project/devkit.yaml', '''
schema_version: 1
profile: minimal
infrastructure_roots: [lib/limited]
''');
      File(
        absolute('.gitignore'),
      ).writeAsStringSync('$project/$indexRegistry/\n', mode: FileMode.append);
      const maxFiles = 128;
      for (var index = 0; index < maxFiles; index++) {
        write('$project/lib/limited/file_$index.dart', '// Before\n');
      }
      commitBaseline();
      const id = 'full_refresh_base';
      final saved = await cli(0, ['index', '--snapshot', id, '--include-git']);
      expect((saved['inventory'] as Map)['paths'], hasLength(maxFiles));
      const added = 'lib/limited/extra.dart';
      write('$project/$added', '// Added\n');
      git(['add', '$project/$added']);
      git(['commit', '-qm', 'Add one source beyond the baseline budget']);

      final overflow = await cli(4, ['index', 'refresh', id]);
      expect(overflow['status'], 'partial');
      expect(overflow['blocked_reasons'], ['fingerprint_budget_exceeded']);
      expect(overflow['proposed_paths'], isEmpty);
      final comparison = overflow['comparison'] as Map;
      expect(comparison['status'], 'available');
      expect(comparison['added'], [added]);
      expect(
        comparison['coverage'],
        containsPair('membership', 'committed_candidates'),
      );
    },
    skip: gitAvailable ? false : 'Git is unavailable.',
  );

  test(
    'compares only Git-visible source candidates against an explicit baseline',
    () async {
      createIndexedProject();
      const id = 'before_changes';
      const basePath = 'lib/core/base.dart';
      const stagedPath = 'lib/core/working.dart';
      const removedPath = 'lib/core/deleted.dart';
      const absentPath = 'lib/core/introduced_after_baseline.dart';
      const addedPath = 'lib/core/new.dart';
      const ignoredPath = 'lib/core/oversized_ignored.dart';
      const privateSource = 'unshared_changed_source';
      File(absolute('.gitignore')).writeAsStringSync(
        '$project/$indexRegistry/\n$project/$ignoredPath\n',
        mode: FileMode.append,
      );
      write('$project/$removedPath', 'class Deleted {}\n');
      commitBaseline();
      final baselineBase = File(absolute('$project/$basePath'));
      final originalBytes = baselineBase.readAsBytesSync();
      await cli(0, ['index', '--snapshot', id]);
      final snapshot = File(absolute('$project/$indexRegistry/$id.json'));
      final snapshotBytes = snapshot.readAsBytesSync();

      final absent = write('$project/$absentPath', 'class Temporary {}\n');
      git(['add', '$project/$absentPath']);
      git(['commit', '-qm', 'Add a source after the saved baseline']);
      absent.deleteSync();
      git(['rm', '$project/$removedPath']);

      final staged = File(absolute('$project/$stagedPath'));
      final stagedBaseline = staged.readAsBytesSync();
      staged.writeAsStringSync('class Staged {}\n');
      git(['add', '$project/$stagedPath']);
      staged.writeAsBytesSync(stagedBaseline);
      final changedBytes = utf8.encode(
        'class Base {}\r\n// café $privateSource\r\n',
      );
      baselineBase.writeAsBytesSync(changedBytes);
      const addedBytes = [0xff, 0x00, 0x0d, 0x0a];
      final added = write('$project/$addedPath', '')
        ..writeAsBytesSync(addedBytes);
      final ignored = write('$project/$ignoredPath', '')
        ..writeAsBytesSync(Uint8List(1024 * 1024 + 1));
      File(
        absolute('$project/devkit.yaml'),
      ).writeAsStringSync('# $privateToolingContent\n', mode: FileMode.append);
      write('$project/lib/core/notes.txt', 'Non-Dart candidate\n');
      write('$project/lib/adjacent/other.dart', 'class Adjacent {}\n');
      write('packages/other/lib/core/sibling.dart', 'class Sibling {}\n');

      final entries = projectEntries();
      final index = File(absolute('.git/index'));
      final indexBytes = index.readAsBytesSync();
      final head = git(['rev-parse', 'HEAD']);
      const command = ['index', 'diff', id, '--changed-only'];
      final report = await cli(0, command);
      expect(report['status'], 'available');
      expect(report['comparison_mode'], 'git_changed_only');
      expect(report['snapshot'], {
        'id': id,
        'schema_version': 1,
        'sha256': sha256.convert(snapshotBytes).toString(),
      });
      expect(report['coverage'], {
        'baseline_status': 'available',
        'current_status': 'available',
        'scope_match': true,
        'membership': 'changed_candidates',
      });
      expect(report['change_set'], {
        'source': 'git_worktree',
        'status': 'available',
        'path_count': 8,
      });
      expect(report['invalidation_inputs'], [
        invalidationInput('devkit.yaml', 'devkit_configuration'),
      ]);
      expect(report['added'], [addedPath]);
      expect(report['removed'], [removedPath]);
      expect(report['changed'], [
        {
          'path': basePath,
          'before_sha256': sha256.convert(originalBytes).toString(),
          'after_sha256': sha256.convert(changedBytes).toString(),
        },
      ]);
      expect(report['unchanged'], [stagedPath]);
      expect(report['absent_from_both'], [absentPath]);
      expect(report['unresolved'], isEmpty);
      expect(report.toString(), isNot(contains(privateSource)));
      expect(await cli(0, command), report);

      final full = await cli(4, ['index', 'diff', id]);
      expect(full, isNot(contains('comparison_mode')));
      expect(full, isNot(contains('absent_from_both')));
      expect(full['unchanged'], contains('lib/core/direct.dart'));
      expect(
        full['unresolved'],
        contains(
          equals({
            'path': ignoredPath,
            'baseline_status': 'not_observed',
            'current_status': 'oversized',
          }),
        ),
      );
      expect(projectEntries(), entries);
      expect(index.readAsBytesSync(), indexBytes);
      expect(git(['rev-parse', 'HEAD']), head);
      expect(snapshot.readAsBytesSync(), snapshotBytes);
      expect(baselineBase.readAsBytesSync(), changedBytes);
      expect(staged.readAsBytesSync(), stagedBaseline);
      expect(added.readAsBytesSync(), addedBytes);
      expect(ignored.lengthSync(), 1024 * 1024 + 1);
    },
    skip: gitAvailable ? false : 'Git is unavailable.',
  );

  test(
    'keeps observed fingerprints when Git candidate membership is partial',
    () async {
      createIndexedProject();
      const id = 'before_scope_change';
      const before = 'class Base {}\n';
      const after = 'class Changed {}\n';
      const removed = 'lib/core/removed.dart';
      const oversized = 'lib/core/oversized.dart';
      const newScope = 'lib/new_scope/added.dart';
      write('$project/$removed', 'class Removed {}\n');
      commitBaseline();
      await cli(0, ['index', '--snapshot', id]);
      write('$project/lib/core/base.dart', after);
      File(absolute('$project/$removed')).deleteSync();
      write(
        '$project/$oversized',
        '',
      ).writeAsBytesSync(Uint8List(1024 * 1024 + 1));
      write('$project/$newScope', 'class Added {}\n');
      write('$project/devkit.yaml', '''
schema_version: 1
profile: minimal
infrastructure_roots: [lib/core, lib/new_scope]
''');

      final report = await cli(4, ['index', 'diff', id, '--changed-only']);
      expect(report['status'], 'partial');
      expect(report['baseline_roots'], ['lib/core']);
      expect(report['current_roots'], ['lib/core', 'lib/new_scope']);
      expect(report['coverage'], {
        'baseline_status': 'available',
        'current_status': 'partial',
        'scope_match': false,
        'membership': 'partial',
      });
      expect(report['invalidation_inputs'], [
        invalidationInput('devkit.yaml', 'devkit_configuration'),
      ]);
      expect(report['added'], isEmpty);
      expect(report['removed'], isEmpty);
      expect(report['absent_from_both'], isEmpty);
      expect(report['changed'], [
        {
          'path': 'lib/core/base.dart',
          'before_sha256': sha256.convert(utf8.encode(before)).toString(),
          'after_sha256': sha256.convert(utf8.encode(after)).toString(),
        },
      ]);
      expect(report['unchanged'], isEmpty);
      expect(report['unresolved'], [
        {
          'path': oversized,
          'baseline_status': 'not_observed',
          'current_status': 'oversized',
        },
        {
          'path': removed,
          'baseline_status': 'fingerprinted',
          'current_status': 'removed',
        },
        {
          'path': newScope,
          'baseline_status': 'not_observed',
          'current_status': 'fingerprinted',
        },
      ]);

      File(absolute('$project/$oversized')).deleteSync();
      final mismatched = await cli(4, ['index', 'diff', id, '--changed-only']);
      expect(mismatched['coverage'], {
        'baseline_status': 'available',
        'current_status': 'available',
        'scope_match': false,
        'membership': 'partial',
      });
      expect(mismatched['added'], isEmpty);
      expect(mismatched['removed'], isEmpty);
      expect(mismatched['changed'], report['changed']);
      expect(mismatched['unresolved'], (report['unresolved'] as List).skip(1));
    },
    skip: gitAvailable ? false : 'Git is unavailable.',
  );

  test(
    'reports exact Git-visible invalidation inputs without changed sources',
    () async {
      createIndexedProject();
      write('$project/pubspec.lock', 'packages: {}\n');
      write('$project/analysis_options.yaml', 'analyzer: {}\n');
      commitBaseline();
      const packageConfig = '$project/.dart_tool/package_config.json';
      git(['add', '-f', packageConfig]);
      git(['commit', '-qm', 'Track fixture package configuration']);

      final config = File(absolute('$project/devkit.yaml'));
      config.writeAsStringSync(
        '# $privateToolingContent\n',
        mode: FileMode.append,
      );
      final packageConfigFile = File(absolute(packageConfig));
      packageConfigFile.writeAsStringSync('\n', mode: FileMode.append);
      const analysis = 'analyzer:\n  exclude: [generated/**]\n';
      final analysisFile = write('$project/analysis_options.yaml', analysis);
      final manifest = File(absolute('$project/pubspec.yaml'));
      manifest.writeAsStringSync(
        'description: Test project\n',
        mode: FileMode.append,
      );
      git(['add', '$project/pubspec.yaml']);
      git(['rm', '$project/pubspec.lock']);
      write('$project/lib/core/nested_tooling/pubspec.yaml', 'name: nested\n');
      write('packages/sibling_tooling/analysis_options.yaml', 'analyzer: {}\n');

      final entries = projectEntries();
      final index = File(absolute('.git/index'));
      final indexBytes = index.readAsBytesSync();
      final head = git(['rev-parse', 'HEAD']);
      final configBytes = config.readAsBytesSync();
      final packageConfigBytes = packageConfigFile.readAsBytesSync();
      final manifestBytes = manifest.readAsBytesSync();
      final report = await changedIndex(0);
      expect(report['status'], 'available');
      expect(report['source_scope'], 'available');
      expect(report['roots'], ['lib/core']);
      expect(report['paths'], isEmpty);
      expect(report['invalidation_inputs'], [
        invalidationInput(
          '.dart_tool/package_config.json',
          'package_configuration',
        ),
        invalidationInput('analysis_options.yaml', 'analysis_options'),
        invalidationInput('devkit.yaml', 'devkit_configuration'),
        invalidationInput('pubspec.lock', 'dependency_lock', status: 'removed'),
        invalidationInput('pubspec.yaml', 'package_manifest'),
      ]);
      expect(report.toString(), isNot(contains('nested_tooling')));
      expect(report.toString(), isNot(contains('sibling_tooling')));
      expect(projectEntries(), entries);
      expect(config.readAsBytesSync(), configBytes);
      expect(packageConfigFile.readAsBytesSync(), packageConfigBytes);
      expect(manifest.readAsBytesSync(), manifestBytes);
      expect(analysisFile.readAsStringSync(), analysis);
      expect(index.readAsBytesSync(), indexBytes);
      expect(git(['rev-parse', 'HEAD']), head);
    },
    skip: gitAvailable ? false : 'Git is unavailable.',
  );

  test(
    'preserves Git invalidation evidence when DevKit scope is unavailable',
    () async {
      createIndexedProject();
      commitBaseline();
      const lock = 'packages: {}\n';
      final lockFile = write('$project/pubspec.lock', lock);
      const source = 'class Base { final value = 1; }\n';
      final sourceFile = write('$project/lib/core/base.dart', source);
      const configPath = '$project/devkit.yaml';
      const malformed = 'profile: [$privateToolingContent\n';
      final configFile = write(configPath, malformed);
      final index = File(absolute('.git/index'));
      final indexBytes = index.readAsBytesSync();
      final head = git(['rev-parse', 'HEAD']);

      Future<void> expectUnavailable(String configStatus) async {
        final report = await changedIndex(4);
        expect(report['status'], 'partial');
        expect(report['source_scope'], 'unavailable');
        expect(report['roots'], isEmpty);
        expect(report['paths'], isEmpty);
        expect(report['change_set'], containsPair('status', 'available'));
        expect(report['invalidation_inputs'], [
          invalidationInput(
            'devkit.yaml',
            'devkit_configuration',
            status: configStatus,
          ),
          invalidationInput('pubspec.lock', 'dependency_lock'),
        ]);
      }

      await expectUnavailable('changed');
      expect(configFile.readAsStringSync(), malformed);
      configFile.deleteSync();
      await expectUnavailable('removed');
      expect(configFile.existsSync(), isFalse);

      write(configPath, '''
schema_version: 1
profile: minimal
infrastructure_roots: []
''');
      final unconfigured = await changedIndex(4);
      expect(unconfigured['status'], 'partial');
      expect(unconfigured['source_scope'], 'unconfigured');
      expect(unconfigured['roots'], isEmpty);
      expect(unconfigured['paths'], isEmpty);
      expect(unconfigured['invalidation_inputs'], [
        invalidationInput('devkit.yaml', 'devkit_configuration'),
        invalidationInput('pubspec.lock', 'dependency_lock'),
      ]);
      expect(lockFile.readAsStringSync(), lock);
      expect(sourceFile.readAsStringSync(), source);
      expect(index.readAsBytesSync(), indexBytes);
      expect(git(['rev-parse', 'HEAD']), head);
    },
    skip: gitAvailable ? false : 'Git is unavailable.',
  );

  test(
    'allows an exact 1 MiB source and reports an oversized neighbor',
    () async {
      createIndexedProject();
      commitBaseline();
      const limit = 1024 * 1024;
      final atLimit = Uint8List(limit)..last = 255;
      write('$project/lib/core/at_limit.dart', '').writeAsBytesSync(atLimit);
      write(
        '$project/lib/core/oversized.dart',
        '',
      ).writeAsBytesSync(Uint8List(limit + 1));

      final report = await changedIndex(4);
      expect(report['status'], 'partial');
      expect(report['paths'], [
        fingerprinted('lib/core/at_limit.dart', atLimit),
        {'path': 'lib/core/oversized.dart', 'status': 'oversized'},
      ]);
    },
    skip: gitAvailable ? false : 'Git is unavailable.',
  );

  test('limits current candidate reads in deterministic path order', () async {
    createIndexedProject();
    const removed = 'lib/core/a_removed.dart';
    write('$project/$removed', 'class Removed {}\n');
    commitBaseline();
    File(absolute('$project/$removed')).deleteSync();
    const contents = '// Indexed bytes\n';
    final bytes = utf8.encode(contents);
    String path(int row) =>
        'lib/core/file_${row.toString().padLeft(3, '0')}.dart';
    for (var row = 129; row >= 0; row--) {
      write('$project/${path(row)}', contents);
    }

    final report = await changedIndex(4);
    expect(report['status'], 'partial');
    expect(report['paths'], [
      {'path': removed, 'status': 'removed'},
      for (var row = 0; row < 128; row++) fingerprinted(path(row), bytes),
      for (var row = 128; row < 130; row++)
        {'path': path(row), 'status': 'budget_exceeded'},
    ]);
  }, skip: gitAvailable ? false : 'Git is unavailable.');

  test('reports a scoped Dart symlink without reading its target', () async {
    createIndexedProject();
    commitBaseline();
    final target = write('packages/other/target.dart', 'class Outside {}\n');
    const linkPath = 'lib/core/link.dart';
    final link = Link(absolute('$project/$linkPath'));
    try {
      link.createSync(target.path);
    } on FileSystemException {
      markTestSkipped('Creating symlinks is unavailable on this host.');
      return;
    }

    final report = await changedIndex(4);
    expect(report['status'], 'partial');
    expect(report['paths'], [
      {'path': linkPath, 'status': 'unsafe'},
    ]);
    expect(link.targetSync(), target.path);
    expect(target.readAsStringSync(), 'class Outside {}\n');
  }, skip: gitAvailable ? false : 'Git is unavailable.');

  test('reports indexed staged, unstaged and untracked library impact in a nested project', () async {
    createIndexedProject();
    write('packages/other/lib/core/base.dart', 'class Outside {}\n');
    commitBaseline();
    write('$project/lib/core/base.dart', 'class Base { final value = 1; }\n');
    git(['add', '$project/lib/core/base.dart']);
    write(
      '$project/lib/core/working.dart',
      "import 'base.dart';\nclass Working extends Base { final other = 2; }\n",
    );
    write(
      '$project/lib/core/new_file.dart',
      "import 'working.dart';\nclass NewFile extends Working {}\n",
    );
    write('packages/other/lib/core/base.dart', 'class OtherChange {}\n');

    final index = File(absolute('.git/index'));
    final indexBefore = index.readAsBytesSync();
    final report = await impact(0);
    expect(report['status'], 'resolved');
    expect(report['change_set'], {
      'source': 'git_worktree',
      'status': 'available',
      'path_count': 3,
    });
    expect(report['roots'], ['lib/core']);
    expect(report['test_evidence'], containsPair('status', 'not_indexed'));
    expect(report['changed_paths'], [
      indexed('base'),
      indexed('new_file'),
      indexed('working'),
    ]);
    expect(report['changed_libraries'], [
      node('base'),
      node('new_file'),
      node('working'),
    ]);
    expect(report['direct'], [node('direct')]);
    expect(report['transitive'], [node('screen')]);
    expect(
      report['outside_scope'],
      contains(equals({'from': library('direct'), 'to': 'dart:async'})),
    );
    expect(report['findings'], isEmpty);
    expect(report['limitations'], isNotEmpty);
    expect(index.readAsBytesSync(), indexBefore);
  }, skip: gitAvailable ? false : 'Git is unavailable.');

  test(
    'reports affected test candidates from a configured test root',
    () async {
      createIndexedProject(includeTests: true);
      write('$project/test/base_test.dart', """
import 'package:$packageName/core/base.dart';
Base createBase() => Base();
""");
      write('$project/test/screen_test.dart', """
import 'package:$packageName/core/screen.dart';
Object showScreen() => show();
""");
      write('$project/test/changed_test.dart', 'class ChangedTest {}\n');
      write('$project/test/helper.dart', """
import 'package:$packageName/core/base.dart';
Base createHelper() => Base();
""");
      commitBaseline();
      write('$project/lib/core/base.dart', 'class Base { final value = 1; }\n');
      write(
        '$project/test/changed_test.dart',
        'class ChangedTest { final value = 2; }\n',
      );

      final report = await impact(0);
      final evidence = report['test_evidence'] as Map;
      expect(evidence['status'], 'indexed_only');
      expect(evidence['configured_roots'], ['test']);
      expect(
        (evidence['candidates'] as List).map(
          (entry) => {
            'path': (entry as Map)['path'],
            'relationships': entry['relationships'],
          },
        ),
        [
          {
            'path': 'test/base_test.dart',
            'relationships': ['direct'],
          },
          {
            'path': 'test/changed_test.dart',
            'relationships': ['changed'],
          },
          {
            'path': 'test/screen_test.dart',
            'relationships': ['transitive'],
          },
        ],
      );
    },
    skip: gitAvailable ? false : 'Git is unavailable.',
  );

  test('maps a changed library without public declarations', () async {
    createIndexedProject();
    write('$project/lib/core/no_symbols.dart', '// Existing library.\n');
    write(
      '$project/lib/core/no_symbols_importer.dart',
      "import 'no_symbols.dart';\n",
    );
    commitBaseline();
    write('$project/lib/core/no_symbols.dart', '// Updated library.\n');

    final report = await impact(0);
    expect(report['status'], 'resolved');
    expect(report['changed_paths'], [indexed('no_symbols')]);
    expect(report['changed_libraries'], [node('no_symbols')]);
    expect(report['direct'], [node('no_symbols_importer')]);
  }, skip: gitAvailable ? false : 'Git is unavailable.');

  test('reports public declarations from exact changed sources', () async {
    createIndexedProject();
    write('$project/lib/core/owner.dart', '''
part 'changed_part.dart';
part 'stable_part.dart';
class OwnerOnly {}
''');
    write('$project/lib/core/changed_part.dart', "part of 'owner.dart';\n");
    write('$project/lib/core/stable_part.dart', '''
part of 'owner.dart';
class StableOnly {}
''');
    write('$project/lib/core/other.dart', 'class Shared {}\n');
    write('$project/lib/core/private_only.dart', 'class _Private {}\n');
    commitBaseline();
    write(
      '$project/lib/core/other.dart',
      'class Shared { final value = 1; }\n',
    );
    write('$project/lib/core/private_only.dart', 'class _PrivateChanged {}\n');
    write('$project/lib/core/changed_part.dart', '''
part of 'owner.dart';
int createValue() => 1;
class _Hidden {}
class Shared {}
''');

    final baseline = await impact(0);
    expect(baseline, isNot(contains('declaration_evidence')));
    final evidence = declarationEvidence(
      await impact(0, includeDeclarations: true),
      baseline,
    );
    expect(evidence['status'], 'indexed_only');
    expect(evidence['sources'], [
      {
        'path': 'lib/core/changed_part.dart',
        'status': 'indexed',
        'declarations': [
          declaration('owner', 'Shared', 4),
          declaration('owner', 'createValue', 2, kind: 'function'),
        ],
      },
      {
        'path': 'lib/core/other.dart',
        'status': 'indexed',
        'declarations': [declaration('other', 'Shared', 1)],
      },
      {
        'path': 'lib/core/private_only.dart',
        'status': 'indexed',
        'declarations': [],
      },
    ]);
    await cli(2, ['impact', 'Shared', '--include-declarations']);
  }, skip: gitAvailable ? false : 'Git is unavailable.');

  test('traces changes through a declaration-free re-export barrel', () async {
    createIndexedProject();
    write('$project/lib/core/reexported.dart', 'class Reexported {}\n');
    write('$project/lib/auxiliary/helper.dart', 'class Helper {}\n');
    write('$project/lib/core/barrel.dart', """
export 'reexported.dart';
export '../auxiliary/helper.dart';
""");
    write('$project/lib/core/barrel_consumer.dart', """
import 'barrel.dart';
Reexported createExported() => Reexported();
""");
    commitBaseline();
    write(
      '$project/lib/core/reexported.dart',
      'class Reexported { final value = 1; }\n',
    );

    final report = await impact(0);
    expect(report['changed_libraries'], [node('reexported')]);
    expect(report['direct'], [node('barrel')]);
    expect(report['transitive'], [node('barrel_consumer')]);
    expect(report['outside_scope_exports'], [
      {
        'from': library('barrel'),
        'to': 'package:$packageName/auxiliary/helper.dart',
      },
    ]);
  }, skip: gitAvailable ? false : 'Git is unavailable.');

  test('follows a changed project-local test support library', () async {
    createIndexedProject(includeTests: true);
    write('$project/test/support.dart', 'class TestSupport {}\n');
    write('$project/test/local_test.dart', """
import 'support.dart';
TestSupport createSupport() => TestSupport();
""");
    commitBaseline();
    write(
      '$project/test/support.dart',
      'class TestSupport { final value = 1; }\n',
    );

    final report = await impact(0);
    expect(report['changed_libraries'], [
      {
        'id': 'project:test/support.dart',
        'sources': ['test/support.dart'],
      },
    ]);
    expect(report['direct'], [
      {
        'id': 'project:test/local_test.dart',
        'sources': ['test/local_test.dart'],
      },
    ]);
    expect(
      report['test_evidence'],
      containsPair('candidates', [
        {
          'path': 'test/local_test.dart',
          'libraries': ['project:test/local_test.dart'],
          'relationships': ['direct'],
        },
      ]),
    );
  }, skip: gitAvailable ? false : 'Git is unavailable.');

  test('returns a clean result without a resolved package index', () async {
    write(
      '$project/devkit.yaml',
      'schema_version: 1\nprofile: minimal\ninfrastructure_roots: [lib/absent]\n',
    );
    commitBaseline();

    final report = await impact(0);
    expect(report['status'], 'clean');
    expect(report['test_evidence'], containsPair('status', 'not_evaluated'));
    expect(report['change_set'], {
      'source': 'git_worktree',
      'status': 'available',
      'path_count': 0,
    });
    for (final field in [
      'changed_paths',
      'changed_libraries',
      'direct',
      'transitive',
      'findings',
    ]) {
      expect(report[field], isEmpty, reason: field);
    }
    final evidence = declarationEvidence(
      await impact(0, includeDeclarations: true),
      report,
    );
    expect(evidence['status'], 'not_applicable');
    expect(evidence['sources'], isEmpty);
  }, skip: gitAvailable ? false : 'Git is unavailable.');

  test(
    'retains known impact alongside deleted, renamed and unindexed paths',
    () async {
      createIndexedProject();
      write(
        '.gitignore',
        '$project/.dart_tool/\n$project/.devkit/registry/core/\n',
      );
      write('$project/lib/core/old_name.dart', 'class Moved {}\n');
      write('$project/lib/core/removed.dart', 'class Removed {}\n');
      commitBaseline();
      final base = git(['rev-parse', 'HEAD']);
      const snapshot = 'base_graph';
      await cli(0, ['core', 'index', snapshot, '--include-graph']);
      git([
        'mv',
        '$project/lib/core/old_name.dart',
        '$project/lib/core/renamed.dart',
      ]);
      File(absolute('$project/lib/core/removed.dart')).deleteSync();
      write('$project/lib/core/base.dart', 'class Base { final value = 1; }\n');
      write('$project/lib/unindexed.dart', 'class OutsideConfiguredRoots {}\n');

      final report = await impact(4);
      expect(report['status'], 'partial');
      expect(report['change_set'], {
        'source': 'git_worktree',
        'status': 'available',
        'path_count': 5,
      });
      expect(report['changed_paths'], [
        indexed('base'),
        {
          'path': 'lib/core/old_name.dart',
          'status': 'removed',
          'libraries': [],
        },
        {'path': 'lib/core/removed.dart', 'status': 'removed', 'libraries': []},
        indexed('renamed'),
        {'path': 'lib/unindexed.dart', 'status': 'unindexed', 'libraries': []},
      ]);
      expect(report['changed_libraries'], [node('base'), node('renamed')]);
      expect(report['direct'], [node('working')]);
      expect(report['transitive'], [node('direct'), node('screen')]);

      final sources = [
        {
          'path': 'lib/core/base.dart',
          'status': 'indexed',
          'declarations': [declaration('base', 'Base', 1)],
        },
        {
          'path': 'lib/core/renamed.dart',
          'status': 'indexed',
          'declarations': [declaration('renamed', 'Moved', 1)],
        },
        {
          'path': 'lib/unindexed.dart',
          'status': 'unindexed',
          'declarations': [],
        },
      ];
      git(['add', '.']);
      git(['commit', '-qm', 'Move and remove fixture sources']);
      final committed = await impact(4, base: base, baseSnapshot: snapshot);
      expect(
        committed['historical_impact'],
        containsPair('status', 'resolved'),
      );
      final committedEvidence = declarationEvidence(
        await impact(
          4,
          base: base,
          baseSnapshot: snapshot,
          includeDeclarations: true,
        ),
        committed,
      );
      expect(committedEvidence['status'], 'partial');
      expect(committedEvidence['sources'], sources);
    },
    skip: gitAvailable ? false : 'Git is unavailable.',
    timeout: const Timeout(Duration(minutes: 1)),
  );

  test('reports unavailable Git evidence without inferring impact', () async {
    Directory(absolute(project)).createSync(recursive: true);

    final report = await impact(4);
    expect(report['status'], 'unavailable');
    expect(
      report['change_set'],
      allOf(
        containsPair('source', 'git_worktree'),
        containsPair('status', 'unavailable'),
      ),
    );
    for (final field in [
      'changed_paths',
      'changed_libraries',
      'direct',
      'transitive',
    ]) {
      expect(report[field], isEmpty, reason: field);
    }
    final evidence = declarationEvidence(
      await impact(4, includeDeclarations: true),
      report,
    );
    expect(evidence['status'], 'unavailable');
    expect(evidence['sources'], isEmpty);

    createIndexedProject();
    final index = await changedIndex(4);
    expect(index['status'], 'unavailable');
    expect(index['paths'], isEmpty);
  });
}

bool _gitAvailable() {
  try {
    return Process.runSync('git', ['--version']).exitCode == 0;
  } on ProcessException {
    return false;
  }
}
