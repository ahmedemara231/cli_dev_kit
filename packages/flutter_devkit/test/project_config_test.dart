import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_devkit/src/project.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

void main() {
  late Directory root;
  late Project project;

  setUp(() {
    root = Directory.systemTemp.createTempSync('devkit config ');
    project = Project.find(path: root.path);
  });
  tearDown(() => root.deleteSync(recursive: true));

  File write(String relative, String contents) =>
      File(project.resolve(relative))
        ..createSync(recursive: true)
        ..writeAsStringSync(contents);

  Matcher diagnostic(String message) => isA<FormatException>().having(
    (error) => error.message,
    'message',
    message,
  );

  const invalidPath =
      'Expected a readable, regular project-relative configuration candidate file.';

  test(
    'reads a candidate independently and preserves extension fields and files',
    () {
      const candidate = 'drafts/configuration review.yaml';
      const activeContents = 'invalid active configuration: [';
      const draftContents = '''
schema_version: 1
profile: minimal
infrastructure_roots: [lib/core]
protected_paths: [lib/shared]
extension_settings:
  enabled: true
  items: [1, null, example]
''';
      final draft = write(candidate, draftContents);
      final expected = {
        'schema_version': 1,
        'profile': 'minimal',
        'infrastructure_roots': ['lib/core'],
        'protected_paths': ['lib/shared'],
        'extension_settings': {
          'enabled': true,
          'items': [1, null, 'example'],
        },
      };

      expect(project.configCandidate(candidate), expected);
      expect(project.initialized, isFalse);
      final active = write(configurationFile, activeContents);
      expect(project.configCandidate(candidate), expected);
      expect(active.readAsStringSync(), activeContents);
      expect(draft.readAsStringSync(), draftContents);

      active.writeAsStringSync(draftContents);
      expect(project.configCandidate(configurationFile), project.config());
    },
  );

  test('validates captured bytes after the source file changes', () {
    const source =
        '\uFEFFschema_version: 1\r\nprofile: minimal\r\nextension: value\r\n';
    const replacement = 'other document: [';
    final draft = write('draft.yaml', source);
    final captured = draft.readAsBytesSync();
    final original = List<int>.of(captured);
    draft.writeAsStringSync(replacement);

    expect(project.configCandidateBytes(captured), {
      'schema_version': 1,
      'profile': 'minimal',
      'extension': 'value',
    });
    expect(captured, original);
    expect(draft.readAsStringSync(), replacement);
    expect(project.initialized, isFalse);
  });

  test('shares schema checks and redacts candidate diagnostics', () {
    const path = 'hidden-candidate.yaml';
    final file = write(
      path,
      'schema_version: invalid_value\nprofile: minimal\n',
    );
    void expectRejected(Matcher error) {
      final bytes = file.readAsBytesSync();
      expect(() => project.configCandidate(path), throwsA(error));
      expect(() => project.configCandidateBytes(bytes), throwsA(error));
    }

    expectRejected(
      diagnostic('Unsupported devkit.yaml schema_version. Expected 1.'),
    );

    file.writeAsStringSync('schema_version: 1\nprofile: ../private-value\n');
    expectRejected(
      diagnostic('devkit.yaml profile must be a profile identifier.'),
    );

    for (final field in ['infrastructure_roots', 'protected_paths']) {
      file.writeAsStringSync('''
schema_version: 1
profile: minimal
$field: [../private-value]
''');
      expectRejected(
        diagnostic('$field contains an unsafe project-relative path.'),
      );
    }

    file.writeAsStringSync('schema_version: [private-parser-excerpt');
    expectRejected(
      isA<YamlException>().having(
        (error) => error.toString(),
        'safe diagnostic',
        'Invalid YAML syntax.',
      ),
    );
  });

  test('requires an existing regular candidate within the project', () {
    Directory(project.resolve('private-directory')).createSync();
    for (final path in [
      '../private-file.yaml',
      p.join(root.path, 'private-file.yaml'),
      'private-file.yaml',
      'private-directory',
      'CON.yaml',
    ]) {
      expect(
        () => project.configCandidate(path),
        throwsA(diagnostic(invalidPath)),
      );
    }
  });

  test('blocks linked candidate files and linked parent directories', () {
    final target = write(
      'real/candidate.yaml',
      'schema_version: 1\nprofile: minimal\n',
    );
    Link(project.resolve('link.yaml')).createSync(target.path);
    Link(project.resolve('linked-directory')).createSync(target.parent.path);
    for (final path in ['link.yaml', 'linked-directory/candidate.yaml']) {
      expect(
        () => project.configCandidate(path),
        throwsA(diagnostic(invalidPath)),
      );
    }
  }, skip: Platform.isWindows);

  test('bounds raw candidate documents and alias-expanded text', () {
    const path = 'private-candidate.yaml';
    final file = write(path, 'schema_version: 1\nprofile: minimal\n');
    final input = file.openSync(mode: FileMode.append);
    try {
      input.truncateSync(maxProjectDocumentBytes + 1);
    } finally {
      input.closeSync();
    }
    final unavailable = throwsA(
      diagnostic(
        'Configuration candidate must contain a bounded YAML mapping.',
      ),
    );
    expect(() => project.configCandidate(path), unavailable);
    expect(
      () =>
          project.configCandidateBytes(Uint8List(maxProjectDocumentBytes + 1)),
      unavailable,
    );
    expect(() => project.configCandidateBytes([0xff]), unavailable);

    final content = 'x' * (1024 * 1024);
    file.writeAsStringSync('''
schema_version: 1
profile: minimal
content: &text $content
extra: [${List.filled(16, '*text').join(', ')}]
''');
    expect(file.lengthSync(), lessThan(maxProjectDocumentBytes));
    expect(() => project.configCandidate(path), unavailable);
    final bytes = file.readAsBytesSync();
    expect(() => project.configCandidateBytes(bytes), unavailable);
  });
}
