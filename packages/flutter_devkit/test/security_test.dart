import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/project.dart';
import 'package:flutter_devkit/src/security.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory directory;
  late ProjectChecks checks;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('devkit-checks-');
    checks = ProjectChecks(Project.find(path: directory.path));
  });
  tearDown(() => directory.deleteSync(recursive: true));

  File write(String relative, String content) {
    final file = File(p.joinAll([directory.path, ...relative.split('/')]));
    file.parent.createSync(recursive: true);
    return file..writeAsStringSync(content);
  }

  test(
    'reports redacted rule locations and skips out-of-scope build output',
    () {
      final mock = 'ghp_${'x' * 40}';
      write('lib/fixture.yaml', 'header\ntoken: $mock\n');
      write('lib/build/ignored.yaml', 'token: $mock');
      final result = checks.secrets();
      final findings = result['findings'] as List;
      expect(findings.single, {
        'id': 'github_token_shape',
        'path': 'lib/fixture.yaml',
        'line': 2,
      });
      expect(jsonEncode(result), isNot(contains(mock)));
    },
  );

  test('bounds file reads and reports incomplete coverage', () {
    write('lib/large.dart', 'x' * (1024 * 1024 + 1));
    final result = checks.secrets();
    expect(result['files_checked'], 0);
    expect((result['skipped'] as List).single, {
      'path': 'lib/large.dart',
      'reason': 'size_limit',
    });
  });

  test(
    'Dart syntax checks report parser findings without executing source',
    () {
      write('lib/invalid.dart', 'void main( {\n');
      write('lib/valid.dart', 'void main() { throw StateError("never run"); }');
      final result = checks.dartSyntax();
      expect(result['files_checked'], 2);
      final findings = (result['findings'] as List).cast<Map>();
      expect(findings, isNotEmpty);
      expect(
        findings.every((finding) => finding['path'] == 'lib/invalid.dart'),
        isTrue,
      );
    },
  );

  test(
    'a symlink descendant is reported and never read',
    () {
      final outside = Directory.systemTemp.createTempSync(
        'devkit-checks-outside-',
      );
      addTearDown(() => outside.deleteSync(recursive: true));
      File(p.join(outside.path, 'private.yaml'))
          .writeAsStringSync('key: ${'ghp_'}${'x' * 40}');
      final lib = Directory(p.join(directory.path, 'lib'))..createSync();
      Link(p.join(lib.path, 'outside')).createSync(outside.path);
      final result = checks.secrets();
      expect(result['findings'], isEmpty);
      expect((result['skipped'] as List).single, {
        'path': 'lib/outside',
        'reason': 'symlink',
      });
    },
    skip: Platform.isWindows
        ? 'Windows symlink creation may require elevation.'
        : false,
  );
}
