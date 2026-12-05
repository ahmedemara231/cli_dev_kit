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

  test('redacts nested literal credential fields and retains references', () {
    final configuration = <String, dynamic>{
      'schema_version': 1,
      'profile': 'minimal',
      'provider': {
        'apiKey': 'synthetic literal key',
        'CLIENT_SECRET': 'synthetic literal secret',
        'api_key_env': 'EXAMPLE_API_KEY',
        'refreshTokenEnv': 'EXAMPLE_REFRESH_TOKEN',
        'authorization': {'literal': 'synthetic header'},
        'values': [
          {'refresh-token': 'synthetic literal token', 'timeout_ms': 10},
          null,
          true,
        ],
        'token_budget': 100,
      },
    };
    final before = jsonEncode(configuration);

    expect(redactConfigurationForDisplay(configuration), {
      'schema_version': 1,
      'profile': 'minimal',
      'provider': {
        'apiKey': '<redacted>',
        'CLIENT_SECRET': '<redacted>',
        'api_key_env': 'EXAMPLE_API_KEY',
        'refreshTokenEnv': 'EXAMPLE_REFRESH_TOKEN',
        'authorization': '<redacted>',
        'values': [
          {'refresh-token': '<redacted>', 'timeout_ms': 10},
          null,
          true,
        ],
        'token_budget': 100,
      },
    });
    expect(jsonEncode(configuration), before);
  });

  test('redacts known credential shapes and omits sensitive mapping keys', () {
    final github = 'ghp_${'x' * 40}';
    final accessKeyId = 'AKIA${'X' * 16}';
    const privateKey = '-----BEGIN PRIVATE KEY-----\nsynthetic key body';
    const linked = '//fixture:private@example.invalid/repository';
    final config = <String, dynamic>{
      'values': [
        github,
        {'raw': accessKeyId},
        privateKey,
      ],
      'mapping': {
        github: 'synthetic value for omitted key',
        linked: 'synthetic value for omitted URI',
        '<redacted>': 'existing independent key',
      },
    };

    expect(redactConfigurationForDisplay(config), {
      'values': [
        '<redacted>',
        {'raw': '<redacted>'},
        '<redacted>',
      ],
      'mapping': {'<redacted>': 'existing independent key'},
    });
    expect(
      secretFindings(github, 'fixture').single['id'],
      'github_token_shape',
    );
  });

  test(
    'recognizes URI userinfo and credential queries without masking safe links',
    () {
      final config = <String, dynamic>{
        'urls': [
          'clone ssh://fixture:private@example.invalid/repository',
          '//fixture@example.invalid/repository',
          'https://fixture:private@[2001:db8::1]/path',
          'https://example.invalid/path?public=1&%61pi-key=opaque',
          'https://example.invalid/path?password=%FF',
          'https://example.invalid/public?access_token_env=EXAMPLE_TOKEN',
          'https://example.invalid/public?token=',
          'https://example.invalid/public#fragment?token=example',
          'mailto:person@example.invalid',
        ],
      };
      final links = config['urls'] as List<String>;

      expect(redactConfigurationForDisplay(config), {
        'urls': [
          '<redacted>',
          '<redacted>',
          '<redacted>',
          '<redacted>',
          '<redacted>',
          ...links.skip(5),
        ],
      });
    },
  );

  test('rejects over-budget configuration structures with bounded errors', () {
    const diagnostic = 'Expanded document structure exceeds its limit.';
    final nested = <String, dynamic>{'api_key': 'synthetic hidden value'};
    var parent = nested;
    for (var depth = 0; depth < 100; depth++) {
      final child = <String, dynamic>{};
      parent['nested'] = child;
      parent = child;
    }
    expect(
      () => redactConfigurationForDisplay(nested),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          diagnostic,
        ),
      ),
    );

    final text = 'x' * (maxProjectDocumentBytes ~/ 2 + 1);
    expect(
      () => redactConfigurationForDisplay({
        'data': [text, text],
      }),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          'Expanded document text exceeds its limit.',
        ),
      ),
    );
  });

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
