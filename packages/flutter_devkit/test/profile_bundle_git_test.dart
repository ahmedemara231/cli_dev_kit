import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:flutter_devkit/src/project.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  const project = 'workspace/client app';
  const descriptor = 'incoming/bundle [shared].json';
  const profile = 'incoming/profile.yaml';
  const resource = 'assets/sample.bin';
  const id = 'team-app';
  const version = '1.2.3-rc.1+build.4';
  const catalog = '.devkit/profiles/$id/$version.json';
  const privateDescription = 'Historical profile fixture description';
  const originalResource = [0, 0x0d, 0x0a, 0xff, 0x80];
  final gitAvailable = _gitAvailable();
  late Directory root;
  late Map<String, String> gitEnvironment;

  String absolute(String path) => p.joinAll([root.path, ...path.split('/')]);

  File write(String path, List<int> bytes) => File(absolute(path))
    ..createSync(recursive: true)
    ..writeAsBytesSync(bytes);

  String digest(List<int> bytes) => sha256.convert(bytes).toString();

  Map<String, String> member(String path, List<int> bytes) => {
    'path': path,
    'sha256': digest(bytes),
  };

  List<int> bundleBytes(List<int> file, List<Map<String, String>> resources) =>
      utf8.encode(
        jsonEncode({
          'schema_version': 1,
          'profile': member('profile.yaml', file),
          'resources': resources,
          'license': 'MIT',
        }),
      );

  ({List<int> profileBytes, List<int> descriptorBytes}) writeBundle({
    String directory = project,
    String description = privateDescription,
    List<int> resourceBytes = originalResource,
  }) {
    final profileBytes = utf8.encode(
      'schema_version: 1\r\nid: $id\r\nversion: $version\r\n'
      'description: $description\r\n',
    );
    final descriptorBytes = bundleBytes(profileBytes, [
      member(resource, resourceBytes),
    ]);
    write('$directory/$profile', profileBytes);
    write('$directory/incoming/$resource', resourceBytes);
    write('$directory/$descriptor', descriptorBytes);
    return (profileBytes: profileBytes, descriptorBytes: descriptorBytes);
  }

  String git(List<String> arguments) {
    final result = Process.runSync(
      'git',
      ['--no-optional-locks', ...arguments],
      workingDirectory: root.path,
      environment: gitEnvironment,
      includeParentEnvironment: false,
    );
    expect(result.exitCode, 0, reason: '$arguments\n${result.stderr}');
    return (result.stdout as String).trimRight();
  }

  String commit({bool stage = true}) {
    if (stage) git(['add', '--all']);
    git(['commit', '-qm', 'Fixture revision']);
    return git(['rev-parse', 'HEAD']);
  }

  // The index, refs, and worktree are included. Reading Git objects may not
  // rewrite a staged file, refresh the real index, or leave checkout metadata.
  Map<String, Object?> snapshot() => {
    for (final entry in root.listSync(recursive: true, followLinks: false))
      p.relative(entry.path, from: root.path): entry is File
          ? (digest(entry.readAsBytesSync()), entry.lastModifiedSync())
          : entry.runtimeType.toString(),
  };

  Future<Map<String, Object?>> run(List<String> arguments, int expected) async {
    final output = StringBuffer();
    final errors = StringBuffer();
    final code = await DevKitCli(
      stdout: output,
      stderr: errors,
    ).run(['--project', absolute(project), '--json', 'profile', ...arguments]);
    expect(code, expected, reason: '$output\n$errors');
    final report = (jsonDecode(output.toString()) as Map)
        .cast<String, Object?>();
    expect(report['exit_code'], expected);
    return report;
  }

  Future<Map<String, Object?>> inspect(
    String commit,
    int expected, {
    String path = descriptor,
  }) => run(['inspect-bundle', path, '--from-commit', commit], expected);

  Future<void> reject(String commit, {String path = descriptor}) async {
    final before = snapshot();
    final report = await inspect(commit, 2, path: path);
    expect(report['status'], 'invalid_input');
    expect(jsonEncode(report), isNot(contains(root.path)));
    expect(snapshot(), before);
  }

  group('pinned local Git bundle inspection', () {
    setUp(() {
      root = Directory.systemTemp.createTempSync('devkit Git bundle fixture ');
      Directory(absolute(project)).createSync(recursive: true);
      gitEnvironment = {
        for (final entry in Platform.environment.entries)
          if (!entry.key.toUpperCase().startsWith('GIT_'))
            entry.key: entry.value,
        'GIT_CONFIG_NOSYSTEM': '1',
        'GIT_CONFIG_GLOBAL': Platform.isWindows ? 'NUL' : '/dev/null',
        'GIT_CEILING_DIRECTORIES': root.parent.resolveSymbolicLinksSync(),
      };
      git(['init', '-q']);
      git(['config', 'user.email', 'fixture@example.invalid']);
      git(['config', 'user.name', 'Fixture']);
      git(['config', 'commit.gpgsign', 'false']);
      git(['config', 'core.autocrlf', 'false']);
    });

    tearDown(() => root.deleteSync(recursive: true));

    test(
      'uses historical tree blobs independently of HEAD, stage and worktree',
      () async {
        final original = writeBundle();
        git(['add', '--all']);
        git([
          'update-index',
          '--chmod=+x',
          '--',
          '$project/incoming/$resource',
        ]);
        final approved = commit(stage: false);
        writeBundle(description: 'New HEAD profile', resourceBytes: [6]);
        final head = commit();

        write('$project/$descriptor', utf8.encode('invalid staged descriptor'));
        git(['add', '--', '$project/$descriptor']);
        File(absolute('$project/$descriptor')).deleteSync();
        File(absolute('$project/$profile')).deleteSync();
        write('$project/incoming/$resource', [7, 8, 9]);

        final status = git(['status', '--porcelain']);
        expect(status, contains('MD '));
        expect(status, contains(' D '));
        expect(status, contains(' M '));
        final before = snapshot();

        final report = await inspect(approved.toUpperCase(), 0);

        expect(report['status'], 'ok');
        final data = report['data'] as Map;
        expect(data['status'], 'available');
        expect(data['source'], 'git_commit');
        expect(data['git_commit'], approved);
        expect(data['descriptor_sha256'], digest(original.descriptorBytes));
        expect(
          data['git_descriptor_blob'],
          git(['rev-parse', '$approved:$project/$descriptor']),
        );
        expect(data['license'], 'MIT');
        final matchedProfile = data['profile'] as Map;
        expect(matchedProfile['destination'], catalog);
        expect(matchedProfile['destination_status'], 'available');
        expect(matchedProfile['path'], 'profile.yaml');
        expect(matchedProfile['sha256'], digest(original.profileBytes));
        expect(matchedProfile['bytes'], original.profileBytes.length);
        expect(
          matchedProfile['git_blob'],
          git(['rev-parse', '$approved:$project/$profile']),
        );
        final matchedResource = (data['resources'] as List).single as Map;
        expect(matchedResource['path'], resource);
        expect(matchedResource['sha256'], digest(originalResource));
        expect(matchedResource['bytes'], originalResource.length);
        expect(
          matchedResource['git_blob'],
          git(['rev-parse', '$approved:$project/incoming/$resource']),
        );
        expect(jsonEncode(report), isNot(contains(privateDescription)));
        expect(jsonEncode(report), isNot(contains(root.path)));
        expect(snapshot(), before);
        expect(git(['rev-parse', 'HEAD']), head);
        expect(git(['status', '--porcelain']), status);
      },
    );

    test('inspects exact objects in a SHA-256 Git repository', () async {
      final initialization = Process.runSync(
        'git',
        ['init', '-q', '--object-format=sha256', absolute(project)],
        workingDirectory: root.path,
        environment: gitEnvironment,
        includeParentEnvironment: false,
      );
      final error = initialization.stderr as String;
      if (initialization.exitCode != 0 &&
          RegExp(
            r'unknown (option|switch|hash algorithm)|unsupported (hash|object format)',
          ).hasMatch(error.toLowerCase())) {
        markTestSkipped('Git does not support SHA-256 repositories.');
        return;
      }
      expect(initialization.exitCode, 0, reason: error);

      final fixture = writeBundle();
      String projectGit(List<String> args) => git(['-C', project, ...args]);
      projectGit(['config', 'user.email', 'fixture@example.invalid']);
      projectGit(['config', 'user.name', 'Fixture']);
      projectGit(['config', 'core.autocrlf', 'false']);
      projectGit(['add', '--all']);
      projectGit(['commit', '-qm', 'SHA-256 fixture']);
      expect(projectGit(['rev-parse', '--show-object-format']), 'sha256');
      final approved = projectGit(['rev-parse', 'HEAD']);
      final descriptorBlob = projectGit(['rev-parse', '$approved:$descriptor']);
      final profileBlob = projectGit(['rev-parse', '$approved:$profile']);
      final resourceBlob = projectGit([
        'rev-parse',
        '$approved:incoming/$resource',
      ]);
      final before = snapshot();

      final data = (await inspect(approved.toUpperCase(), 0))['data'] as Map;

      expect([
        approved,
        descriptorBlob,
        profileBlob,
        resourceBlob,
      ], everyElement(matches(r'^[0-9a-f]{64}$')));
      expect(data['git_commit'], approved);
      expect(data['git_descriptor_blob'], descriptorBlob);
      expect(data['descriptor_sha256'], digest(fixture.descriptorBytes));
      expect(data['profile'], containsPair('git_blob', profileBlob));
      expect(
        (data['resources'] as List).single,
        containsPair('git_blob', resourceBlob),
      );
      expect(snapshot(), before);
    });

    test(
      'ignores replacement refs for the selected commit and description blobs',
      () async {
        final original = writeBundle();
        final approved = commit();
        final originalBlob = git([
          'rev-parse',
          '$approved:$project/$descriptor',
        ]);
        final originalProfileBlob = git([
          'rev-parse',
          '$approved:$project/$profile',
        ]);
        final newBundle = writeBundle(
          description: 'Replacement profile',
          resourceBytes: [6],
        );
        final replacement = commit();
        final replacedBlob = git([
          'rev-parse',
          '$replacement:$project/$descriptor',
        ]);
        final replacedProfileBlob = git([
          'rev-parse',
          '$replacement:$project/$profile',
        ]);
        expect(
          digest(original.descriptorBytes),
          isNot(digest(newBundle.descriptorBytes)),
        );
        git(['replace', approved, replacement]);
        git(['replace', originalProfileBlob, replacedProfileBlob]);
        expect(
          git(['rev-parse', '$approved:$project/$descriptor']),
          replacedBlob,
        );
        final before = snapshot();

        final data = (await inspect(approved, 0))['data'] as Map;

        expect(data['git_commit'], approved);
        expect(data['git_descriptor_blob'], originalBlob);
        expect(data['descriptor_sha256'], digest(original.descriptorBytes));
        expect(data['profile'], containsPair('git_blob', originalProfileBlob));
        expect(
          data['profile'],
          containsPair('sha256', digest(original.profileBytes)),
        );
        expect(snapshot(), before);
      },
    );

    test(
      'reports existing exact catalog collisions using committed bytes',
      () async {
        writeBundle();
        final approved = commit();
        await run(['import', profile], 0);
        final before = snapshot();

        final report = await inspect(approved, 4);

        expect(report['status'], 'partial');
        final data = report['data'] as Map;
        expect(data['status'], 'collision');
        expect(data['git_commit'], approved);
        expect(data['source'], 'git_commit');
        expect(data['profile'], containsPair('destination', catalog));
        expect(data['profile'], containsPair('destination_status', 'occupied'));
        expect(snapshot(), before);
      },
    );

    test(
      'rejects references and full object IDs that are not commits',
      () async {
        writeBundle();
        final approved = commit();
        git(['tag', '-a', 'fixture', '-m', 'Fixture tag']);
        for (final invalid in [
          'HEAD',
          'fixture',
          '$approved^{commit}',
          approved.substring(0, 12),
          '0' * approved.length,
          git(['rev-parse', 'fixture']),
          git(['rev-parse', 'HEAD^{tree}']),
          git(['rev-parse', 'HEAD:$project/$profile']),
        ]) {
          await reject(invalid);
        }
      },
    );

    test(
      'rejects missing, mismatched and out-of-scope committed inputs',
      () async {
        final original = writeBundle();
        writeBundle(directory: 'workspace/sibling');
        write('$project/escape.bin', [10]);
        write(
          '$project/incoming/bad-digest.json',
          bundleBytes(original.profileBytes, [
            member(resource, [11]),
          ]),
        );
        write(
          '$project/incoming/missing-member.json',
          bundleBytes(original.profileBytes, [
            member('missing.bin', [12]),
          ]),
        );
        write(
          '$project/incoming/escaping-member.json',
          bundleBytes(original.profileBytes, [
            member('../escape.bin', [10]),
          ]),
        );
        final approved = commit();

        for (final invalid in [
          'incoming/bad-digest.json',
          'incoming/missing-member.json',
          'incoming/escaping-member.json',
          'incoming/missing-descriptor.json',
          '../sibling/$descriptor',
          absolute('workspace/sibling/$descriptor'),
        ]) {
          await reject(approved, path: invalid);
        }
      },
    );

    test('rejects committed symlink and gitlink modes without reading working copies', () async {
      final original = writeBundle();
      final first = commit();
      const linkTarget = 'assets/sample.bin';
      final linkBytes = utf8.encode(linkTarget);
      write('$project/incoming/link-target.bin', linkBytes);
      write(
        '$project/incoming/linked-descriptor.json',
        original.descriptorBytes,
      );
      write('$project/incoming/member-link.bin', linkBytes);
      write(
        '$project/incoming/symlink.json',
        bundleBytes(original.profileBytes, [
          member('member-link.bin', linkBytes),
        ]),
      );
      write(
        '$project/incoming/gitlink.json',
        bundleBytes(original.profileBytes, [
          member('gitlink', [1]),
        ]),
      );
      write(
        '$project/incoming/linked-parent.json',
        bundleBytes(original.profileBytes, [
          member('linked-parent/sample.bin', originalResource),
        ]),
      );
      write('$project/incoming/linked-parent/sample.bin', originalResource);
      git(['add', '--all']);
      final blob = git([
        'hash-object',
        '-w',
        '--',
        '$project/incoming/link-target.bin',
      ]);
      git([
        'update-index',
        '--force-remove',
        '--',
        '$project/incoming/linked-parent/sample.bin',
      ]);
      for (final path in [
        'member-link.bin',
        'linked-descriptor.json',
        'linked-parent',
      ]) {
        git([
          'update-index',
          '--add',
          '--cacheinfo',
          '120000,$blob,$project/incoming/$path',
        ]);
      }
      git([
        'update-index',
        '--add',
        '--cacheinfo',
        '160000,$first,$project/incoming/gitlink',
      ]);
      final approved = commit(stage: false);

      for (final invalid in [
        'linked-descriptor.json',
        'symlink.json',
        'gitlink.json',
        'linked-parent.json',
      ]) {
        await reject(approved, path: 'incoming/$invalid');
      }
    });

    test(
      'rejects oversized descriptors, blobs and cumulative member bytes',
      () async {
        final original = writeBundle();
        final huge = Uint8List(maxProjectDocumentBytes + 1);
        final half = Uint8List(maxProjectDocumentBytes ~/ 2);
        write('$project/incoming/oversized-descriptor.json', huge);
        write('$project/incoming/oversized-member.bin', huge);
        write(
          '$project/incoming/oversized-member.json',
          bundleBytes(original.profileBytes, [
            member('oversized-member.bin', huge),
          ]),
        );
        write('$project/incoming/first.bin', half);
        write('$project/incoming/second.bin', half);
        write(
          '$project/incoming/cumulative.json',
          bundleBytes(original.profileBytes, [
            member('first.bin', half),
            member('second.bin', half),
          ]),
        );
        final approved = commit();

        for (final invalid in [
          'oversized-descriptor.json',
          'oversized-member.json',
          'cumulative.json',
        ]) {
          await reject(approved, path: 'incoming/$invalid');
        }
      },
    );
  }, skip: !gitAvailable ? 'Git executable unavailable.' : false);
}

bool _gitAvailable() {
  try {
    return Process.runSync('git', ['--version']).exitCode == 0;
  } on ProcessException {
    return false;
  }
}
