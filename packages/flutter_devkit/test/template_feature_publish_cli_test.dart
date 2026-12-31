import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;
  const config = 'schema_version: 1\nprofile: minimal\n';
  const feature = 'lib/features/login';
  const output = 'templates/kit';
  const excluded = 'data/local.dart';
  const item = '$output/data/item.dart.tmpl';
  const route = '$output/route.dart.tmpl';
  const sources = {
    'route.dart': "const route = '/login';\n",
    'data/item.dart': 'class LoginItem {}\n',
    excluded: 'class PrivateMarker {}\n',
  };
  const templates = {
    item: 'class {{class_name}}Item {}\n',
    route: "const route = '/{{name}}';\n",
  };
  const review = ['template', 'extract', 'login'];
  const extract = [
    ...review,
    '--output',
    output,
    '--replace',
    'class_name=Login',
    '--replace',
    'name=login',
  ];
  const selected = [...extract, '--exclude', excluded];

  File file(String path) => File(p.joinAll([root.path, ...path.split('/')]));
  void write(String path, String content) {
    final target = file(path);
    target.parent.createSync(recursive: true);
    target.writeAsStringSync(content);
  }

  setUp(() {
    root = Directory.systemTemp.createTempSync('devkit-template-publish-');
    write('devkit.yaml', config);
    sources.forEach((path, content) => write('$feature/$path', content));
  });
  tearDown(() => root.deleteSync(recursive: true));

  String digest(List<int> bytes) => sha256.convert(bytes).toString();
  Map<String, String?> snapshot() => {
    for (final entry in root.listSync(recursive: true, followLinks: false))
      entry.path: entry is File ? digest(entry.readAsBytesSync()) : null,
  };

  Future<Map<String, dynamic>> run(
    List<String> args, {
    int expected = 0,
    bool writes = false,
  }) async {
    final before = writes ? null : snapshot();
    final output = StringBuffer();
    final errors = StringBuffer();
    final code = await DevKitCli(
      stdout: output,
      stderr: errors,
    ).run(['--project', root.path, '--json', '--offline', '--no-ai', ...args]);
    if (before != null) expect(snapshot(), before, reason: args.toString());
    expect(errors.toString(), isEmpty);
    for (final marker in ['PrivateMarker', 'LoginItem', 'const route']) {
      expect(output.toString(), isNot(contains(marker)));
    }
    expect(code, expected, reason: '$args\n$output');
    final envelope = jsonDecode(output.toString()) as Map<String, dynamic>;
    expect(envelope['exit_code'], expected);
    return envelope['data'] as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> preview() => run([...selected, '--dry-run']);

  List<String> apply(Map<String, dynamic> plan) => [
    ...selected,
    '--expect-plan',
    plan['plan_sha256'] as String,
  ];

  test(
    'previews selected templates and journals both reviewed creates',
    () async {
      final reviewed = await run(review);
      final plan = await preview();
      expect(await preview(), plan);
      expect(plan['dry_run'], isTrue);
      expect(plan['transaction_id'], isNull);
      expect(plan['source_sha256'], reviewed['source_sha256']);
      expect(plan['excluded'], [excluded]);
      expect(plan['variables'], ['class_name', 'name']);
      expect(plan['plan_sha256'], matches(RegExp(r'^[0-9a-f]{64}$')));
      expect(plan['files'], [item, route]);
      final hashes = templates.map(
        (path, value) => MapEntry(path, digest(utf8.encode(value))),
      );
      expect(plan['sha256'], hashes);
      expect((await run(['transaction', 'list']))['transactions'], isEmpty);

      final receipt = await run(apply(plan), writes: true);
      expect(receipt['dry_run'], isFalse);
      for (final key in ['files', 'sha256', 'source_sha256', 'plan_sha256']) {
        expect(receipt[key], plan[key], reason: key);
      }
      templates.forEach((path, content) {
        expect(file(path).readAsStringSync(), content);
      });
      expect(file('$output/$excluded.tmpl').existsSync(), isFalse);
      sources.forEach((path, content) {
        expect(file('$feature/$path').readAsStringSync(), content);
      });

      final id = receipt['transaction_id'] as String;
      final journal = await run(['transaction', 'inspect', id]);
      expect(journal['status'], 'complete');
      final paths = (journal['paths'] as List).cast<Map>();
      expect(paths.map((row) => row['path']), unorderedEquals(hashes.keys));
      for (final row in paths) {
        expect(row['recorded_created'], isTrue);
        expect(row['expected_sha256'], hashes[row['path']]);
        expect(row['actual_sha256'], hashes[row['path']]);
        expect(row['status'], 'matches');
      }
      final recovery = await run(['transaction', 'plan-recovery', id]);
      expect(recovery['review_candidates'], 0);
      expect(recovery['paths'], hasLength(2));
      for (final row in recovery['paths'] as List) {
        expect(row['disposition'], 'preserve_completed');
      }
    },
  );

  test(
    'reports partial publication and preserves competing files and edits',
    () async {
      final plan = await preview();
      final first = file(item);
      final second = file(route);
      const competing = 'another writer';
      const edited = 'developer edit';
      final outer = Zone.current;
      var injected = false;
      // Use real files and exclusive creation. Interpose only to publish a
      // competing file after preflight, just before the second reservation.
      final error = await IOOverrides.runZoned(
        () => run(apply(plan), expected: 4, writes: true),
        createFile: (path) => outer.run(() {
          final target = File(path);
          if (!injected &&
              p.basename(path) == p.basename(route) &&
              first.existsSync()) {
            expect(first.readAsStringSync(), templates[item]);
            target.createSync(exclusive: true);
            target.writeAsStringSync(competing);
            injected = true;
          }
          return target;
        }),
      );
      expect(injected, isTrue);
      expect(error['created'], [item]);
      expect(error['path'], route);
      final id = error['transaction_id'] as String;
      final details = await run(['transaction', 'inspect', id]);
      expect(details['status'], 'incomplete');
      final rows = (details['paths'] as List).cast<Map>();
      expect(rows.map((row) => row['path']), [item, route]);
      expect(rows.map((row) => row['recorded_created']), [true, false]);
      expect(rows.map((row) => row['status']), ['matches', 'changed']);
      Future<void> checkRecovery(int candidates, String disposition) async {
        final recovery = await run(['transaction', 'plan-recovery', id]);
        expect(recovery['review_candidates'], candidates);
        final paths = (recovery['paths'] as List).cast<Map>();
        expect(paths.map((row) => row['disposition']), [
          disposition,
          'preserve_changed',
        ]);
        expect(second.readAsStringSync(), competing);
      }

      await checkRecovery(1, 'review_candidate');
      first.writeAsStringSync(edited);
      await checkRecovery(0, 'preserve_changed');
      await run(apply(plan), expected: 2);
      expect(first.readAsStringSync(), edited);
      expect(second.readAsStringSync(), competing);
      for (final entry in sources.entries) {
        expect(file('$feature/${entry.key}').readAsStringSync(), entry.value);
      }
    },
  );

  test('does not publish a credential-shaped replacement name', () async {
    final token = 'ghp_${'a' * 36}';
    final args = [...selected];
    args[args.indexOf('name=login')] = '$token=login';
    final result = await run([...args, '--dry-run'], expected: 2);
    expect(jsonEncode(result), isNot(contains(token)));
  });

  test('regenerates both templates with a different feature name', () async {
    await run(apply(await preview()), writes: true);
    write('devkit.yaml', '''
${config}generators:
  kit_item: {template: $item, output: lib/generated/data, naming: '{{name}}.dart'}
  kit_route: {template: $route, output: lib/generated, naming: '{{name}}.dart'}
''');
    for (final type in ['kit_item', 'kit_route']) {
      await run(['template', 'validate', type]);
      await run(['make', type, 'order_history'], writes: true);
    }
    expect(
      file('lib/generated/data/order_history.dart').readAsStringSync(),
      'class OrderHistoryItem {}\n',
    );
    expect(
      file('lib/generated/order_history.dart').readAsStringSync(),
      "const route = '/order_history';\n",
    );
  });

  test('requires approval for the exact selection of output files', () async {
    await run(selected, expected: 7);
    final plan = await preview();
    const all = [...extract, '--replace', 'local=PrivateMarker'];
    final full = await run([...all, '--dry-run']);
    expect(full['source_sha256'], plan['source_sha256']);
    expect(full['files'], [item, '$output/$excluded.tmpl', route]);
    expect(full['plan_sha256'], isNot(plan['plan_sha256']));
    await run([
      ...all,
      '--expect-plan',
      plan['plan_sha256'] as String,
    ], expected: 2);
  });

  test(
    'requires a match in every selected file and for each literal',
    () async {
      await run([...extract, '--dry-run'], expected: 2);
      // A literal that only appears in an excluded file cannot count.
      await run([
        ...selected,
        '--replace',
        'value=PrivateMarker',
        '--dry-run',
      ], expected: 2);
    },
  );

  test(
    'invalidates approval for selected and excluded source changes',
    () async {
      final plan = await preview();
      write('$feature/$excluded', 'class PrivateMarkerEdited {}\n');
      final excludedEdit = await preview();
      expect(excludedEdit['sha256'], plan['sha256']);
      expect(excludedEdit['source_sha256'], isNot(plan['source_sha256']));
      expect(excludedEdit['plan_sha256'], isNot(plan['plan_sha256']));
      await run(apply(plan), expected: 2);

      write('$feature/data/item.dart', 'class LoginView {}\n');
      final selectedEdit = await preview();
      expect(selectedEdit['sha256'], isNot(excludedEdit['sha256']));
      await run(apply(excludedEdit), expected: 2);
    },
  );

  test(
    'refuses a protected or occupied later target before any write',
    () async {
      final approval = apply(await preview());
      write('devkit.yaml', '${config}protected_paths: [$route]\n');
      await run([...selected, '--dry-run'], expected: 2);
      await run(approval, expected: 2);
      write('devkit.yaml', config);
      write(route, 'Developer-owned file\n');
      await run([...selected, '--dry-run'], expected: 2);
      await run(approval, expected: 2);
    },
  );

  test(
    'an identical output cannot substitute another source on approval',
    () async {
      write('$feature/item.dart', sources['data/item.dart']!);
      const common = [
        ...review,
        '--output',
        output,
        '--replace',
        'class_name=Login',
        '--exclude',
        excluded,
      ];
      const nested = [
        ...common,
        '--exclude',
        'item.dart',
        '--exclude',
        'route.dart',
      ];
      final flat = [
        for (final part in common) part == output ? '$output/data' : part,
        '--exclude',
        'data/item.dart',
        '--exclude',
        'route.dart',
      ];
      final plan = await run([...nested, '--dry-run']);
      final alternative = await run([...flat, '--dry-run']);
      expect(alternative['source_sha256'], plan['source_sha256']);
      expect(alternative['sha256'], plan['sha256']);
      expect(alternative['plan_sha256'], isNot(plan['plan_sha256']));
      await run([
        ...flat,
        '--expect-plan',
        plan['plan_sha256'] as String,
      ], expected: 2);
    },
  );
}
