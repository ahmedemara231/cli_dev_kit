import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;

  setUp(() => root = Directory.systemTemp.createTempSync('devkit-adr-cli-'));
  tearDown(() => root.deleteSync(recursive: true));

  Future<Map<String, dynamic>> run(List<String> args, int expected) async {
    final output = StringBuffer();
    final errors = StringBuffer();
    final code = await DevKitCli(
      stdout: output,
      stderr: errors,
    ).run(['--project', root.path, '--json', '--no-ai', '--offline', ...args]);
    final result = jsonDecode(output.toString()) as Map<String, dynamic>;
    expect(code, expected, reason: result.toString());
    expect(result['exit_code'], expected);
    expect(errors.toString(), isEmpty);
    return result['data'] as Map<String, dynamic>;
  }

  void writeManifest(
    String name,
    String id, {
    List<String> supersedes = const [],
  }) {
    File(p.join(root.path, name)).writeAsStringSync(
      jsonEncode({
        'schema_version': 1,
        'id': id,
        'title': 'Typed transport callbacks',
        'date': '2026-11-30',
        'status': 'accepted',
        'context': 'A generated list needs a data source.',
        'decision': 'Accept an application callback.',
        'rationale': 'The application already owns network access.',
        'alternatives': ['Add a network client to the generated UI.'],
        'supersedes': supersedes,
      }),
    );
  }

  test('previews, records, searches and supersedes decisions', () async {
    await run(['init'], 0);
    writeManifest('initial.json', 'ADR-001');
    final preview = await run([
      'decision',
      'add',
      'initial.json',
      '--dry-run',
    ], 0);
    expect(preview['files'], ['.devkit/decisions/ADR-001.yaml']);
    expect((await run(['decision', 'list'], 0))['decisions'], isEmpty);

    final applied = await run(['decision', 'add', 'initial.json'], 0);
    expect(applied['sha256'], preview['sha256']);
    final initial = File(
      p.join(root.path, '.devkit', 'decisions', 'ADR-001.yaml'),
    );
    final original = initial.readAsStringSync();
    await run(['decision', 'add', 'initial.json'], 2);
    writeManifest('revised.json', 'ADR-002', supersedes: ['ADR-001']);
    await run(['decision', 'add', 'revised.json'], 0);
    expect(initial.readAsStringSync(), original);

    final searched = await run(['decision', 'search', 'SUPERSEDED'], 0);
    final decisions = searched['decisions'] as List;
    expect(decisions.single['id'], 'ADR-001');
    final inspected = await run(['decision', 'inspect', 'ADR-001'], 0);
    final record = inspected['decision'] as Map;
    expect(record['status'], 'superseded');
    expect(record['superseded_by'], 'ADR-002');
    expect(record['rationale'], 'The application already owns network access.');
    await run(['decision', 'inspect', 'ADR-999'], 2);
  });

  test('preserves configured decision storage protections', () async {
    await run(['init', '--protect', '.devkit/decisions'], 0);
    writeManifest('initial.json', 'ADR-001');
    await run(['decision', 'add', 'initial.json'], 2);
    expect((await run(['decision', 'list'], 0))['decisions'], isEmpty);
  });
}
