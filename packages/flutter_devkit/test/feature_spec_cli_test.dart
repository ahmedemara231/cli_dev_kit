import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;

  setUp(
    () => root = Directory.systemTemp.createTempSync('devkit feature spec '),
  );
  tearDown(() => root.deleteSync(recursive: true));

  File write(String relative, String content) {
    final file = File(p.joinAll([root.path, ...relative.split('/')]));
    file.parent.createSync(recursive: true);
    return file..writeAsStringSync(content);
  }

  Map<String, String> snapshot() => {
    for (final entry in root.listSync(recursive: true, followLinks: false))
      p.relative(entry.path, from: root.path): switch (entry) {
        File() => base64Encode(entry.readAsBytesSync()),
        Directory() => 'directory',
        Link() => entry.targetSync(),
        _ => throw StateError('Unexpected fixture entry type.'),
      },
  };

  Future<Map<String, dynamic>> run(List<String> args, int expected) async {
    final output = StringBuffer();
    final errors = StringBuffer();
    final code = await DevKitCli(stdout: output, stderr: errors).run([
      '--project',
      root.path,
      '--json',
      '--offline',
      '--no-ai',
      'feature',
      'spec',
      'validate',
      ...args,
    ]);
    final result = jsonDecode(output.toString()) as Map<String, dynamic>;
    expect(errors.toString(), isEmpty);
    expect(code, expected, reason: result.toString());
    expect(result['exit_code'], expected);
    return result;
  }

  test(
    'validates an explicit draft without initializing or importing it',
    () async {
      write('draft space/inventory.yaml', _spec);
      final before = snapshot();

      final result = await run(['draft space/inventory.yaml'], 0);
      expect(result['data'], {..._summary, 'source': 'draft'});
      expect(jsonEncode(result), isNot(contains('_marker')));
      expect(jsonEncode(result), isNot(contains('figma.com')));
      expect(snapshot(), before);
    },
  );

  test(
    'validates a recorded feature only at its matching scope and name',
    () async {
      write('.devkit/features/catalog/inventory.yaml', _spec);
      write('.devkit/features/other/inventory.yaml', _spec);
      write('.devkit/features/catalog/archived.yaml', _spec);
      final aliased = write(
        '.devkit/features/catalog/alias.yaml',
        _spec.replaceFirst('name: inventory', 'name: alias'),
      );
      aliased
          .renameSync(p.join(aliased.parent.path, 'alias.tmp'))
          .renameSync(p.join(aliased.parent.path, 'Alias.yaml'));
      final before = snapshot();

      final result = await run(['catalog', 'inventory'], 0);
      expect(result['data'], {..._summary, 'source': 'stored'});
      expect(jsonEncode(result), isNot(contains('_marker')));
      await run(['other', 'inventory'], 2);
      await run(['catalog', 'archived'], 2);
      await run(['catalog', 'alias'], 2);
      await run(['catalog', 'missing'], 2);
      expect(snapshot(), before);
    },
  );

  test('rejects malformed, unsupported, and out-of-scope input', () async {
    write('malformed.yaml', 'requirements: [unclosed_content_marker\n');
    write(
      'unsupported.yaml',
      _spec.replaceFirst('schema_version: 1', 'schema_version: 2'),
    );
    write(
      'empty_acceptance.yaml',
      _spec.replaceFirst('[Acceptance_marker.]', '[]'),
    );
    final before = snapshot();

    final malformed = await run(['malformed.yaml'], 2);
    expect(jsonEncode(malformed), isNot(contains('unclosed_content_marker')));
    await run(['unsupported.yaml'], 2);
    await run(['empty_acceptance.yaml'], 2);
    await run(['../outside.yaml'], 2);
    await run(['../catalog', 'inventory'], 2);
    await run([], 2);
    await run(['catalog', 'inventory', 'extra'], 2);
    expect(snapshot(), before);
  });

  test('rejects a spec document larger than the shared read limit', () async {
    final source = write('oversized.yaml', _spec);
    final handle = source.openSync(mode: FileMode.append);
    try {
      handle.truncateSync(16 * 1024 * 1024 + 1);
    } finally {
      handle.closeSync();
    }
    final before = source.statSync();

    final result = await run(['oversized.yaml'], 2);
    expect(result['message'], contains('document size limit'));
    expect(source.lengthSync(), before.size);
    expect(source.lastModifiedSync(), before.modified);
    expect(root.listSync(), hasLength(1));
  });

  test(
    'rejects linked drafts and linked stored records',
    () async {
      final target = write('real.yaml', _spec);
      Link(p.join(root.path, 'draft.yaml')).createSync(target.path);
      final catalog = Directory(
        p.join(root.path, '.devkit', 'features', 'catalog'),
      )..createSync(recursive: true);
      Link(p.join(catalog.path, 'inventory.yaml')).createSync(target.path);
      final before = snapshot();

      final draft = await run(['draft.yaml'], 2);
      final stored = await run(['catalog', 'inventory'], 2);
      expect(jsonEncode(draft), isNot(contains('_marker')));
      expect(jsonEncode(stored), isNot(contains('_marker')));
      expect(snapshot(), before);
    },
    skip: Platform.isWindows
        ? 'Creating symbolic links may require privileges.'
        : false,
  );
}

const _summary = {
  'valid': true,
  'validation_scope': 'schema',
  'schema_version': 1,
  'scope': 'catalog',
  'name': 'inventory',
  'type': 'read',
  'requirements': 2,
  'acceptance': 1,
  'unknowns': 1,
  'pending_enhancements': 1,
};

const _spec = '''
schema_version: 1
scope: catalog
name: inventory
type: read
requirements: [First_requirement_marker., Second_requirement_marker.]
acceptance: [Acceptance_marker.]
unknowns: [Unknown_marker.]
pending_enhancements:
  - id: check_layout
    area: ui
    reason: Enhancement_marker.
design_refs:
  - url: https://www.figma.com/design/a1b2c3/Fixture?node-id=1-2
    role: empty_state
''';
