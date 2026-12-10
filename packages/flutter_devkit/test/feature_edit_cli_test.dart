import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const _scope = 'catalog';
const _name = 'inventory';
const _active = '.devkit/features/$_scope/$_name.yaml';
const _candidate = 'draft space/private_candidate_marker.yaml';
const _v2 =
    '''
schema_version: 2
scope: $_scope
name: $_name
type: read
profile: null
profile_version: null
requirements: [Requirement_marker.]
acceptance: [Acceptance_old_marker.]
unknowns: [Unknown_marker.]
''';

String _v3({String sections = 'navigation: null\npermissions: null\n'}) =>
    '${_v2.replaceFirst('schema_version: 2', 'schema_version: 3')}$sections';

void main() {
  late Directory root;

  setUp(
    () => root = Directory.systemTemp.createTempSync('devkit feature edit '),
  );
  tearDown(() => root.deleteSync(recursive: true));

  String absolute(String path) => p.joinAll([root.path, ...path.split('/')]);

  File write(String path, String content) => File(absolute(path))
    ..createSync(recursive: true)
    ..writeAsStringSync(content);

  String digest(File file) => sha256.convert(file.readAsBytesSync()).toString();

  Map<String, Object?> snapshot() => {
    for (final entry in root.listSync(recursive: true, followLinks: false))
      p.relative(entry.path, from: root.path): switch (entry) {
        File() => (digest(entry), entry.lastModifiedSync()),
        Link() => entry.targetSync(),
        _ => null,
      },
  };

  Future<Map<String, dynamic>> run(List<String> args, int expected) async {
    final output = StringBuffer();
    final errors = StringBuffer();
    final exit = await DevKitCli(
      stdout: output,
      stderr: errors,
    ).run(['--project', root.path, '--json', '--offline', '--no-ai', ...args]);
    expect(exit, expected, reason: '$output\n$errors');
    expect(errors.toString(), isEmpty);
    final report = jsonDecode(output.toString()) as Map<String, dynamic>;
    expect(report['exit_code'], expected);
    if (expected == 2) expect(report['status'], 'invalid_input');
    return report;
  }

  Future<Map<String, dynamic>> edit({
    String path = _candidate,
    String scope = _scope,
    String name = _name,
    int expected = 0,
    bool dryRun = true,
  }) async {
    final before = snapshot();
    final report = await run([
      'feature',
      'edit',
      scope,
      name,
      path,
      if (dryRun) '--dry-run',
    ], expected);
    expect(snapshot(), before);
    return report;
  }

  Map<String, Object?> evidence(
    File baseline,
    File candidate, {
    String status = 'proposed',
    int baselineSchema = 3,
    int candidateSchema = 3,
    List<String> changed = const [],
  }) => {
    'dry_run': true,
    'status': status,
    'scope': _scope,
    'name': _name,
    'path': _active,
    'baseline_sha256': digest(baseline),
    'candidate_sha256': digest(candidate),
    'baseline_schema_version': baselineSchema,
    'candidate_schema_version': candidateSchema,
    'changed_fields': changed,
  };

  List<String> approval(Map preview) => [
    '--expect-baseline',
    preview['baseline_sha256'] as String,
    '--expect-candidate',
    preview['candidate_sha256'] as String,
  ];

  Future<Map<String, dynamic>> apply(
    List<String> flags, {
    String path = _candidate,
    int expected = 0,
  }) => run(['feature', 'edit', _scope, _name, path, ...flags], expected);

  test(
    'reports sorted changed field names and exact raw hashes only',
    () async {
      await run(['init'], 0);
      const sections = '''
navigation:
  - id: show_inventory
    kind: entry
    destination: Navigation_old_marker.
permissions:
  - id: read_inventory
    requirement: Permission_old_marker.
''';
      final original = _v3(sections: sections);
      final baseline = write(_active, original.replaceAll('\n', '\r\n'));
      final candidate = write(
        _candidate,
        original
            .replaceFirst('Navigation_old_marker', 'Navigation_new_marker')
            .replaceFirst('Permission_old_marker', 'Permission_new_marker')
            .replaceFirst('Acceptance_old_marker', 'Acceptance_new_marker'),
      );

      final report = await edit();

      expect(
        report['data'],
        evidence(
          baseline,
          candidate,
          changed: ['acceptance', 'navigation', 'permissions'],
        ),
      );
      expect(jsonEncode(report), isNot(contains('_marker')));
      expect(jsonEncode(report), isNot(contains(_candidate)));
      expect(jsonEncode(report), isNot(contains(root.path)));
      final refused = await edit(expected: 7, dryRun: false);
      expect(refused['status'], 'approval_required');
      expect(refused['message'], contains('--dry-run'));
      expect(jsonEncode(refused), isNot(contains('_marker')));
    },
  );

  test('distinguishes absent typed sections from explicit unknowns across versions', () async {
    await run(['init'], 0);
    final baseline = write(_active, _v2);
    final candidate = write(_candidate, _v3());

    expect(
      (await edit())['data'],
      evidence(
        baseline,
        candidate,
        baselineSchema: 2,
        changed: ['navigation', 'permissions', 'schema_version'],
      ),
    );
  });

  test('rebinds each raw digest on same-size formatting drift and recognizes identical bytes', () async {
    await run(['init'], 0);
    final source = _v3();
    final baseline = write(_active, '$source# Baseline comment A\n');
    final candidate = write(_candidate, '# Candidate comment A\n$source');
    final baselineSize = baseline.lengthSync();
    final candidateSize = candidate.lengthSync();
    final baselineTime = baseline.lastModifiedSync();
    final candidateTime = candidate.lastModifiedSync();
    final first = (await edit())['data'] as Map;
    expect(first, evidence(baseline, candidate));

    candidate.writeAsStringSync('# Candidate comment B\n$source');
    candidate.setLastModifiedSync(candidateTime);
    expect(candidate.lengthSync(), candidateSize);
    final second = (await edit())['data'] as Map;
    expect(second, evidence(baseline, candidate));
    expect(second['baseline_sha256'], first['baseline_sha256']);
    expect(second['candidate_sha256'], isNot(first['candidate_sha256']));

    baseline.writeAsStringSync('$source# Baseline comment B\n');
    baseline.setLastModifiedSync(baselineTime);
    expect(baseline.lengthSync(), baselineSize);
    final third = (await edit())['data'] as Map;
    expect(third, evidence(baseline, candidate));
    expect(third['baseline_sha256'], isNot(second['baseline_sha256']));
    expect(third['candidate_sha256'], second['candidate_sha256']);

    candidate.writeAsBytesSync(baseline.readAsBytesSync());
    expect(
      (await edit())['data'],
      evidence(baseline, candidate, status: 'unchanged'),
    );
  });

  test('checks path and ancestor protections through project and active profile settings', () async {
    final source = _v3();
    final baseline = write(_active, source);
    final candidate = write(_candidate, '$source# Formatting change.\n');
    await run(['init', '--protect', '.DevKit/Features/Catalog'], 0);

    Future<void> verifyProtection() async {
      candidate.writeAsStringSync('$source# Formatting change.\n');
      expect((await edit(expected: 2))['message'], contains('protected'));
      candidate.writeAsBytesSync(baseline.readAsBytesSync());
      expect(
        (await edit())['data'],
        evidence(baseline, candidate, status: 'unchanged'),
      );
    }

    await verifyProtection();
    write('profile.yaml', '''
schema_version: 1
id: feature_review
version: 1.0.0
protected_paths: [.DEVKIT/FEATURES/CATALOG/INVENTORY.YAML]
''');
    await run(['profile', 'import', 'profile.yaml'], 0);
    write(
      'devkit.yaml',
      'schema_version: 1\nprofile: feature_review\nprofile_version: 1.0.0\n',
    );
    await verifyProtection();
  });

  test(
    'requires initialization and refuses unsafe or mismatched records',
    () async {
      final source = _v3();
      final active = write(_active, source);
      write(_candidate, source);
      await edit(expected: 2);
      await run(['init'], 0);
      write('malformed.yaml', 'acceptance: [unclosed_payload_marker\n');
      write(
        'other_name.yaml',
        source.replaceFirst('name: $_name', 'name: extra'),
      );
      write(
        'other_scope.yaml',
        source.replaceFirst('scope: $_scope', 'scope: extra'),
      );
      Directory(absolute('directory.yaml')).createSync();

      for (final path in [
        'malformed.yaml',
        'other_name.yaml',
        'other_scope.yaml',
        'missing.yaml',
        'directory.yaml',
        '../outside.yaml',
        absolute(_candidate),
      ]) {
        final rejected = await edit(path: path, expected: 2);
        expect(jsonEncode(rejected), isNot(contains('_marker')));
      }
      await edit(scope: 'Catalog', expected: 2);
      await edit(name: 'Inventory', expected: 2);
      active.writeAsStringSync(
        source.replaceFirst('name: $_name', 'name: extra'),
      );
      await edit(expected: 2);
      active.writeAsStringSync(source);
      active
          .renameSync(absolute('.devkit/features/catalog/swap.yaml'))
          .renameSync(absolute('.devkit/features/catalog/Inventory.yaml'));
      await edit(expected: 2);
    },
  );

  test(
    'refuses linked candidates and linked active records',
    () async {
      await run(['init'], 0);
      final source = _v3();
      final active = write(_active, source);
      final candidate = write(_candidate, source);
      const individualLink = 'candidate_link.yaml';
      Link(absolute(individualLink)).createSync(candidate.path);
      await edit(path: individualLink, expected: 2);

      active.deleteSync();
      Link(absolute(_active)).createSync(candidate.path);
      await edit(expected: 2);
    },
    skip: Platform.isWindows
        ? 'Creating symlinks may require elevation.'
        : false,
  );

  test('applies exact reviewed bytes and can restore the retained original', () async {
    await run(['init'], 0);
    final active = write(_active, '# Preserve the original comment.\r\n$_v2');
    final next = write(
      _candidate,
      '# Reviewed candidate.\n${_v3(sections: "navigation: []\npermissions: null\n")}',
    );
    final savedOriginal = active.readAsBytesSync();
    final candidateBytes = next.readAsBytesSync();
    final preview = (await edit())['data'] as Map;
    final applied = (await apply(approval(preview)))['data'] as Map;
    final relativeBackup = applied['backup'] as String;
    expect(relativeBackup, startsWith('.devkit/feature-edits/edit-'));
    expect(applied, {
      ...preview,
      'dry_run': false,
      'status': 'applied',
      'backup': relativeBackup,
    });
    final backup = File(absolute(relativeBackup));
    expect(backup.readAsBytesSync(), savedOriginal);
    expect(active.readAsBytesSync(), candidateBytes);
    expect(next.readAsBytesSync(), candidateBytes);
    final plan = await run(['feature', 'plan', _scope, _name], 0);
    expect(plan['data']['feature'], containsPair('navigation', isEmpty));

    final restoring = (await edit(path: relativeBackup))['data'] as Map;
    final restored = await apply(approval(restoring), path: relativeBackup);
    expect(restored['data']['status'], 'applied');
    expect(active.readAsBytesSync(), savedOriginal);
    expect(backup.readAsBytesSync(), savedOriginal);
    expect(next.readAsBytesSync(), candidateBytes);
  }, skip: !(Platform.isLinux || Platform.isMacOS || Platform.isWindows));

  test(
    'rejects incomplete, swapped and independently stale review digests',
    () async {
      await run(['init'], 0);
      final active = write(_active, _v2);
      final next = write(_candidate, _v3());
      final preview = (await edit())['data'] as Map;
      final flags = approval(preview);
      Future<void> reject(List<String> options) async {
        final before = snapshot();
        final result = await apply(options, expected: 2);
        expect(result['message'], contains('reviewed'));
        expect(snapshot(), before);
      }

      await reject(flags.take(2).toList());
      await reject([flags[0], 'untrusted_marker', ...flags.skip(2)]);
      await reject([flags[0], flags[3], flags[2], flags[1]]);
      next.writeAsStringSync('${_v3()}# Candidate drift.\n');
      await reject(flags);
      next.writeAsStringSync(_v3());
      active.writeAsStringSync('$_v2# Active drift.\n');
      await reject(flags);
    },
  );

  test('rechecks recovery protection and skips storage for a no-op', () async {
    await run(['init'], 0);
    final active = write(_active, _v2);
    final next = write(_candidate, _v3());
    final preview = (await edit())['data'] as Map;
    write('devkit.yaml', '''
schema_version: 1
profile: minimal
protected_paths: [.DevKit/Feature-Edits]
''');
    final protected = snapshot();
    final refused = await apply(approval(preview), expected: 2);
    expect(refused['message'], contains('protected'));
    expect(snapshot(), protected);
    next.writeAsBytesSync(active.readAsBytesSync());
    final unchanged = (await edit())['data'] as Map;
    final before = snapshot();
    final result = await apply(approval(unchanged));
    expect(result['data'], {...unchanged, 'dry_run': false});
    expect(snapshot(), before);
  });
}
