import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  const make = ['make', 'badge', 'book'];
  const journaled = [...make, '--journal'];
  const destination = 'lib/item.dart';
  const stale = 'no longer matches the reviewed make plan';
  late Directory root;

  File file(String path) => File(p.joinAll([root.path, ...path.split('/')]));
  String digest(File file) => sha256.convert(file.readAsBytesSync()).toString();
  Map<String, String?> snapshot() => {
    for (final entry in root.listSync(recursive: true, followLinks: false))
      entry.path: entry is File ? digest(entry) : null,
  };

  // Neither the type nor the name affects this generator's output.
  void configure({
    String profile = 'minimal',
    String? version,
    String output = 'lib',
    String? protect,
  }) {
    file('devkit.yaml').writeAsStringSync('''
schema_version: 1
profile: $profile
${version == null ? '' : 'profile_version: $version'}
${protect == null ? '' : 'protected_paths: [$protect]'}
generators:
  badge:
    output: $output
    naming: item.dart
    template: item.txt
  label:
    output: $output
    naming: item.dart
    template: item.txt
''');
  }

  void createProject() {
    final directory = Directory.systemTemp.createTempSync('devkit-make-plan-');
    addTearDown(() => directory.deleteSync(recursive: true));
    root = directory;
    configure();
    file('item.txt').writeAsStringSync('class PrivateBadge{}');
  }

  setUp(createProject);

  Future<Map<String, dynamic>> run(List<String> args, {String? refusal}) async {
    final before = refusal != null || args.contains('--dry-run')
        ? snapshot()
        : null;
    final output = StringBuffer();
    final errors = StringBuffer();
    final code = await DevKitCli(
      stdout: output,
      stderr: errors,
    ).run(['--project', root.path, '--json', '--offline', '--no-ai', ...args]);
    if (before != null) expect(snapshot(), before, reason: args.toString());
    expect(errors.toString(), isEmpty);
    expect(output.toString(), isNot(contains('Private')));
    expect(code, refusal == null ? 0 : 2, reason: '$args\n$output');
    final report = jsonDecode(output.toString()) as Map<String, dynamic>;
    expect(report['exit_code'], code);
    if (refusal != null) {
      expect(report['message'], contains(refusal));
      expect(report['data'], isEmpty);
    }
    return report['data'] as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> preview([List<String> args = journaled]) async {
    final data = await run([...args, '--dry-run']);
    expect(data['dry_run'], isTrue);
    expect(data['transaction_id'], isNull);
    expect(data['plan_sha256'], matches(RegExp(r'^[0-9a-f]{64}$')));
    return data;
  }

  test('reviews formatted bytes and journals the matching create', () async {
    final plan = await preview();
    final approval = plan['plan_sha256'] as String;
    expect(plan['files'], [destination]);
    file('item.txt').writeAsStringSync('class PrivateBadge {}\n');
    expect(await preview(), plan);

    final written = await run([...journaled, '--expect-plan', approval]);
    final generated = file(destination);
    expect(generated.readAsStringSync().trim(), 'class PrivateBadge {}');
    final hash = digest(generated);
    expect(plan['sha256'], {destination: hash});
    expect(written['plan_sha256'], approval);
    expect(written['sha256'], plan['sha256']);
    expect(written['dry_run'], isFalse);
    final id = written['transaction_id'] as String;
    final journal = await run(['transaction', 'inspect', id]);
    expect(journal['status'], 'complete');
    final record = (journal['paths'] as List).single as Map;
    expect(record['path'], destination);
    expect(record['expected_sha256'], hash);
    expect(record['actual_sha256'], hash);
    expect(record['recorded_created'], isTrue);
    expect(record['status'], 'matches');
    final recovery = await run(['transaction', 'plan-recovery', id]);
    expect(recovery['review_candidates'], 0);
    expect(
      (recovery['paths'] as List).single['disposition'],
      'preserve_completed',
    );
  });

  test('unreviewed make still returns the plan without a journal', () async {
    final plan = await preview(make);
    final written = await run(make);
    expect(written['plan_sha256'], plan['plan_sha256']);
    expect(written['sha256'], {destination: digest(file(destination))});
    expect(written['transaction_id'], isNull);
    expect((await run(['transaction', 'list']))['transactions'], isEmpty);
  });

  test('rejects changed paths and changed bytes independently', () async {
    final plan = await preview();
    final approval = plan['plan_sha256'] as String;
    final apply = [...journaled, '--expect-plan', approval];
    configure(output: 'lib/other');
    final moved = await preview();
    expect(moved['sha256'], {
      'lib/other/item.dart': plan['sha256'][destination],
    });
    expect(moved['plan_sha256'], isNot(approval));
    await run(apply, refusal: stale);

    configure();
    file('item.txt').writeAsStringSync('class PrivateLabel{}');
    final edited = await preview();
    expect(edited['files'], plan['files']);
    expect(edited['sha256'], isNot(plan['sha256']));
    expect(edited['plan_sha256'], isNot(approval));
    await run(apply, refusal: stale);
    expect((await run(['transaction', 'list']))['transactions'], isEmpty);
  });

  test('identical output cannot transfer approval across scopes', () async {
    final plan = await preview();
    final approval = plan['plan_sha256'] as String;
    Future<void> check(List<String> command) async {
      final current = await preview(command);
      expect(current['sha256'], plan['sha256']);
      expect(current['plan_sha256'], isNot(approval));
      await run([...command, '--expect-plan', approval], refusal: stale);
    }

    await check(make);
    await check(['make', 'label', 'book', '--journal']);
    await check(['make', 'badge', 'page', '--journal']);
    configure(profile: 'team');
    await check(journaled);
    createProject();
    await check(journaled);
  });

  test('changing the pinned profile version invalidates approval', () async {
    for (final version in ['1.0.0', '1.1.0']) {
      file(
        'team.yaml',
      ).writeAsStringSync('schema_version: 1\nid: team\nversion: $version\n');
      await run(['profile', 'import', 'team.yaml']);
    }
    configure(profile: 'team', version: '1.0.0');
    final first = await preview();
    configure(profile: 'team', version: '1.1.0');
    final second = await preview();
    expect(second['sha256'], first['sha256']);
    expect(second['plan_sha256'], isNot(first['plan_sha256']));
    await run([
      ...journaled,
      '--expect-plan',
      first['plan_sha256'] as String,
    ], refusal: stale);
  });

  test('requires one lowercase digest on apply only', () async {
    final approval = (await preview())['plan_sha256'] as String;
    for (final values in [
      [''],
      ['a' * 63],
      ['G' * 64],
      ['A' * 64],
      ['$approval\n'],
      [approval, '--expect-plan', approval],
      [approval, '--dry-run'],
    ]) {
      await run([
        ...journaled,
        '--expect-plan',
        ...values,
      ], refusal: '--expect-plan');
    }
  });

  test(
    'approval cannot bypass current protections or existing files',
    () async {
      final approval = (await preview())['plan_sha256'] as String;
      final apply = [...journaled, '--expect-plan', approval];
      for (final path in ['lib', '.devkit/transactions']) {
        configure(protect: path);
        await run(apply, refusal: 'protected path');
      }
      configure();
      file(destination)
        ..createSync(recursive: true)
        ..writeAsStringSync('Private developer edit');
      await run(apply, refusal: 'already exists');
      expect((await run(['transaction', 'list']))['transactions'], isEmpty);
    },
  );
}
