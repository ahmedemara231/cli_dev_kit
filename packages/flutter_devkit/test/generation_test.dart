import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/changes.dart';
import 'package:flutter_devkit/src/generation.dart';
import 'package:flutter_devkit/src/project.dart' show readYamlObject;
import 'package:path/path.dart' as path;
import 'package:test/test.dart';

void main() {
  late Directory root;

  File writeFixture(String relativePath, String contents) {
    final file = File(path.joinAll([root.path, ...relativePath.split('/')]));
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(contents);
    return file;
  }

  setUp(() {
    root = Directory.systemTemp.createTempSync('devkit generator fixture ');
  });

  tearDown(() => root.deleteSync(recursive: true));

  test(
    'runtime requirements gate custom types, links and rendering together',
    () {
      final generator = GenerationService(root, {
        'generators': {
          'model': {
            'content': 'class {{class_name}}Custom {}',
            'naming': '{{name}}.dart',
            'output': 'lib',
            'required_dependencies': ['zone_state', 'flutter'],
          },
        },
      });
      void unavailable() {
        expect(generator.types, isNot(contains('model')));
        expect(
          generator.logicalTemplateReferenceEvidence('model')['status'],
          'unavailable',
        );
        expect(() => generator.render('model', 'zone'), throwsFormatException);
      }

      unavailable();
      writeFixture('pubspec.yaml', '''
dependencies:
  flutter: {sdk: flutter}
dev_dependencies:
  zone_state: any
dependency_overrides:
  zone_state: any
''');
      unavailable();
      for (final declaration in [
        '{flutter: any, zone_state: any}',
        '{flutter: {sdk: flutter}, zone_state: false}',
      ]) {
        writeFixture('pubspec.yaml', 'dependencies: $declaration');
        unavailable();
      }
      writeFixture('pubspec.yaml', '''
dependencies:
  flutter: {sdk: flutter}
  zone_state: {path: ../state}
''');
      expect(generator.types, contains('model'));
      expect(
        generator.logicalTemplateReferenceEvidence('model')['status'],
        'resolved',
      );
      expect(generator.render('model', 'zone'), {
        'lib/zone.dart': 'class ZoneCustom {}',
      });
      writeFixture('pubspec.yaml', 'dependencies: []');
      expect(() => generator.types, throwsFormatException);
      expect(
        generator.logicalTemplateReferenceEvidence('model')['status'],
        'unavailable',
      );
      expect(() => generator.render('model', 'zone'), throwsFormatException);
    },
  );

  test('pre-checks require unique rule IDs and never run commands', () {
    GenerationService withChecks(Object? checks) => GenerationService(root, {
      'generators': {
        'model': {
          'content': 'class {{class_name}}Model {}',
          'naming': '{{name}}.dart',
          'output': 'lib',
          'pre_checks': checks,
        },
      },
    });
    for (final invalid in [
      null,
      [],
      'rule',
      ['rule', 'rule'],
      [true],
      ['echo hello'],
      ['tool/check.sh'],
      ['ghp_${'a' * 36}'],
      ['file\n'],
    ]) {
      expect(() => withChecks(invalid), throwsFormatException);
    }
    final generator = withChecks(['unknown']);
    expect(generator.types, isNot(contains('model')));
    expect(
      generator.logicalTemplateReferenceEvidence('model')['status'],
      'unavailable',
    );
    expect(() => generator.render('model', 'test'), throwsFormatException);
    expect(root.listSync(), isEmpty);
  });

  test('portable creation orders pre-check IDs without evaluating them', () {
    writeFixture('templates/tile', 'class {{class_name}}Tile {}');
    final service = GenerationService(root, {});
    Map<String, String> portable(List<String> checks) =>
        service.createGenerator(
          'tile',
          'draft.json',
          template: 'templates/tile',
          output: 'lib',
          naming: '{{name}}.dart',
          inputs: const [],
          dependencies: const [],
          preChecks: checks,
        );
    final draft = portable(['TILE-2', 'TILE-1']);
    expect(draft, portable(['TILE-1', 'TILE-2']));
    expect(
      jsonDecode(draft.values.single)['generators']['tile']['pre_checks'],
      ['TILE-1', 'TILE-2'],
    );
    expect(() => portable(['TILE-2', 'TILE-2']), throwsFormatException);
  });

  test('post-checks see only formatted staged Dart and leave no files on rejection', () async {
    late Directory captured;
    await expectLater(
      formatDartFiles(
        {'lib/card.dart': 'class Card{ }'},
        validateStage: (stage) {
          captured = stage;
          final file = File(path.join(stage.path, 'lib', 'card.dart'));
          expect(file.readAsStringSync().trim(), 'class Card {}');
          throw const FormatException('rejected');
        },
      ),
      throwsFormatException,
    );
    expect(captured.existsSync(), isFalse);
    for (final invalid in <Map<String, String>>[
      {},
      {'lib/card.dart': 'class Card {}', 'unscanned.txt': 'mixed'},
    ]) {
      await expectLater(
        formatDartFiles(invalid, validateStage: (_) => fail('invalid scope')),
        throwsFormatException,
      );
    }
  });

  group('generator compatibility', () {
    GenerationService generator(Map<String, Object?> fields) =>
        GenerationService(root, {
          'generators': {
            'model': {
              'content': 'class {{class_name}}Custom {}',
              'output': 'lib',
              'naming': '{{name}}.dart',
              ...fields,
            },
          },
        });

    test('rejects invalid constraints without interpreting them as paths', () {
      for (final key in ['compatible_profiles', 'required_platforms']) {
        for (final invalid in [
          null,
          [],
          'web',
          [true],
          ['web', 'web'],
          ['Web'],
          ['web\n'],
          ['../web'],
          if (key == 'required_platforms') ['unspecified'],
          if (key == 'compatible_profiles')
            List.generate(129, (i) => 'profile_$i'),
        ]) {
          expect(() => generator({key: invalid}), throwsFormatException);
        }
      }
    });

    test('rechecks directories for listing, planning and generation', () {
      final service = generator({
        'required_platforms': ['linux', 'web'],
      });
      void unavailable() {
        expect(service.types, isNot(contains('model')));
        expect(
          service.logicalTemplateReferenceEvidence('model')['status'],
          'unavailable',
        );
        expect(() => service.render('model', 'user'), throwsFormatException);
      }

      Directory(path.join(root.path, 'linux')).createSync();
      unavailable();
      final web = Directory(path.join(root.path, 'web'))..createSync();
      expect(service.types, contains('model'));
      expect(
        service.logicalTemplateReferenceEvidence('model')['status'],
        'resolved',
      );
      service.checkRequirements('model');
      expect(
        service.render('model', 'user').values.single,
        contains('UserCustom'),
      );
      web.renameSync(path.join(root.path, 'other'));
      unavailable();
      writeFixture('web', 'not a directory');
      unavailable();
      final incompatible = generator({
        'compatible_profiles': ['other'],
      });
      expect(
        incompatible.logicalTemplateReferenceEvidence('model')['status'],
        'unavailable',
      );
    });

    test(
      'a linked project directory does not satisfy a platform constraint',
      () {
        final dir = Directory(path.join(root.path, 'platform'))..createSync();
        Link(path.join(root.path, 'web')).createSync(dir.path);
        final service = generator({
          'required_platforms': ['web'],
        });
        expect(service.types, isNot(contains('model')));
        expect(() => service.render('model', 'user'), throwsFormatException);
      },
      skip: Platform.isWindows
          ? 'Creating links may require privileges.'
          : false,
    );
  });

  group('template pins', () {
    const reference = 'templates/message.txt';
    GenerationService service(Map<String, Object?> fields) =>
        GenerationService(root, {
          'generators': {
            'message': {
              'output': 'lib',
              'naming': '{{name}}.dart',
              'template': reference,
              ...fields,
            },
          },
        });

    test('requires one exact version and a full lowercase digest together', () {
      final digest = 'a' * 64;
      for (final pin in [
        {'template_version': '1.2.3'},
        {'template_sha256': digest},
        for (final version in [
          null,
          1,
          '^1.0.0',
          '1.0',
          '01.0.0',
          '1.0.0-01',
          '1.0.0\n',
          '1.0.0+${'x' * 256}',
        ])
          {'template_version': version, 'template_sha256': digest},
        for (final invalid in [
          null,
          12,
          'g' * 64,
          'a' * 63,
          digest.toUpperCase(),
          '$digest\n',
        ])
          {'template_version': '1.2.3', 'template_sha256': invalid},
      ]) {
        expect(() => service(pin), throwsFormatException);
      }
    });

    test('binds raw file bytes including BOM and rechecks every render', () {
      const text = 'class {{class_name}}Message {}\r\n';
      final bytes = [0xef, 0xbb, 0xbf, ...utf8.encode(text)];
      final template = writeFixture(reference, '')..writeAsBytesSync(bytes);
      final generator = service({
        'template_version': '1.3.0',
        'template_sha256': sha256.convert(bytes).toString(),
      });
      expect(
        generator.render('message', 'send').values.single,
        'class SendMessage {}\r\n',
      );
      template.writeAsStringSync(text);
      expect(() => generator.render('message', 'send'), throwsFormatException);
      template.writeAsBytesSync(bytes);
      expect(generator.render('message', 'send').keys, ['lib/send.dart']);
    });
  });

  test('render bounds unpinned inline templates by UTF-8 byte length', () {
    const limit = 16 * 1024 * 1024;
    final boundary = 'é' * (limit ~/ 2);
    GenerationService generator(String source) => GenerationService(root, {
      'generators': {
        'label': {'content': source, 'output': 'lib'},
      },
    });
    expect(
      generator(boundary).render('label', 'item').values.single.length,
      boundary.length,
    );
    expect(
      () => generator('${boundary}x').render('label', 'item'),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'reason',
          contains('source_too_large'),
        ),
      ),
    );
  });

  group('conditional generator inputs', () {
    const detailed = {'input': 'mode', 'equals': 'detailed'};
    Map<String, dynamic> definition(Object? rules) => {
      'output': 'lib/{{folder}}',
      'naming': '{{name}}.dart',
      'content': 'const label = "{{label}}";',
      'variables': {
        'folder': 'plain',
        'label': '',
        'mode': 'detailed',
        'other': null,
      },
      'required_when': rules,
    };

    GenerationService generator(Object? rules) => GenerationService(root, {
      'generators': {'card': definition(rules)},
    });

    test('uses resolved selectors regardless of declaration order', () {
      final service = generator({'folder': detailed, 'label': detailed});
      Map<String, String> render(Map<String, String> values) => service.render(
        'card',
        'item',
        variables: {'other': 'value', ...values},
      );
      expect(() => render({}), throwsFormatException);
      expect(() => render({'folder': 'full'}), throwsFormatException);
      expect(render({'folder': 'full', 'label': 'Title'}), {
        'lib/full/item.dart': 'const label = "Title";',
      });
      expect(render({'mode': 'Detailed'}), {
        'lib/plain/item.dart': 'const label = "";',
      });
      expect(
        () => render({'mode': 'plain', 'folder': 'elsewhere'}),
        throwsFormatException,
      );
      expect(
        () => render({'folder': '../escape', 'label': 'Title'}),
        throwsFormatException,
      );
    });

    test('rejects malformed, chained, cyclic and undeclared conditions', () {
      for (final rules in <Object?>[
        null,
        {},
        [detailed],
        {'missing': detailed},
        {'other': detailed},
        {'mode': detailed},
        {
          'folder': detailed,
          'label': {'input': 'folder', 'equals': 'plain'},
        },
        {
          'folder': {'input': 'label', 'equals': 'x'},
          'label': {'input': 'folder', 'equals': 'y'},
        },
        for (final invalid in [
          null,
          'detailed',
          {},
          {'input': 'mode'},
          {...detailed, 'extra': true},
          {...detailed, 'input': 'missing'},
          {...detailed, 'input': 'name'},
          {...detailed, 'equals': true},
          {...detailed, 'equals': '  '},
        ])
          {'label': invalid},
      ]) {
        expect(
          () => generator(rules),
          throwsFormatException,
          reason: rules.toString(),
        );
      }
    });

    test(
      'supports mandatory selectors and checks portable comparison values',
      () {
        final service = generator({
          'label': {'input': 'other', 'equals': 'caption'},
        });
        expect(() => service.render('card', 'item'), throwsFormatException);
        expect(
          () => service.render('card', 'item', variables: {'other': 'caption'}),
          throwsFormatException,
        );
        expect(
          service
              .render('card', 'item', variables: {'other': 'none'})
              .values
              .single,
          'const label = "";',
        );
        final secret = 'ghp_${'a' * 36}';
        expect(
          () => GenerationService.validatePortableGenerator({
            'schema_version': 1,
            'generators': {
              'card': definition({
                'label': {...detailed, 'equals': secret},
              }),
            },
          }),
          throwsA(
            isA<FormatException>().having(
              (e) => e.message,
              'message',
              'Generator may contain credentials.',
            ),
          ),
        );
      },
    );
  });

  test('rejects malformed runtime requirements before using a profile', () {
    for (final invalid in <Object?>[
      null,
      [],
      'a',
      [''],
      [42],
      ['a', 'a'],
      ['../lib'],
      ['two words'],
      ['a' * 256],
      List.generate(129, (i) => 'p$i'),
    ]) {
      expect(
        () => GenerationService(root, {
          'generators': {
            'panel': {
              'content': 'class Panel {}',
              'naming': 'panel.dart',
              'output': 'lib',
              'required_dependencies': invalid,
            },
          },
        }),
        throwsFormatException,
      );
    }
  });

  test('renders and runs a model outside the repository', () async {
    final generator = GenerationService(root, {});
    final plan = generator.render('model', 'user_account');

    expect(plan.keys, ['lib/model/user_account_model.dart']);
    expect(root.listSync(), isEmpty);
    writeFixture(plan.keys.single, plan.values.single);
    final verification = writeFixture('verify.dart', '''
import 'lib/model/user_account_model.dart';

void main() {
  final account = UserAccountModel.fromJson({'id': 'example'});
  if (account.toJson()['id'] != 'example') {
    throw StateError('JSON round trip failed.');
  }
  try {
    UserAccountModel.fromJson({'id': 1});
  } on FormatException {
    return;
  }
  throw StateError('Invalid JSON field was accepted.');
}
''');

    final result = await Process.run(Platform.resolvedExecutable, [
      verification.path,
    ], workingDirectory: root.path);
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
  });

  test('offers Flutter generators only for a real Flutter SDK dependency', () {
    final generator = GenerationService(root, {});

    expect(generator.types, contains('model'));
    expect(generator.types, isNot(contains('screen')));
    expect(
      () => generator.render('screen', 'account'),
      throwsA(isA<FormatException>()),
    );

    writeFixture('pubspec.yaml', '''
name: fixture
dependencies:
  flutter:
    sdk: flutter
dev_dependencies:
  flutter_test:
    sdk: flutter
''');

    expect(generator.types, containsAll(['screen', 'form', 'feature', 'test']));
    final screen = generator.render('feature', 'user_account');
    expect(screen.keys, ['lib/features/user_account/user_account_screen.dart']);
    expect(screen.values.single, contains('class UserAccountScreen'));
    expect(
      screen.values.single,
      contains("import 'package:flutter/material.dart';"),
    );
    final test = generator.render('test', 'user_account').values.single;
    expect(test, contains("import 'package:flutter_test/flutter_test.dart';"));
    expect(test, contains('skip: '));
  });

  test(
    'resolves exact logical generator identities without reading templates',
    () {
      const location = 'templates/receipt.dart.tmpl';
      final file = writeFixture(location, '')..writeAsBytesSync([0xff]);
      final generator = GenerationService(root, {
        'generators': {
          'model': {
            'content': '{{missing}}',
            'output': 'lib',
            'naming': '{{name}}.dart',
          },
          'receipt': {
            'template': location,
            'output': 'lib',
            'naming': '{{name}}.dart',
          },
        },
      });
      expect(
        GenerationService.logicalTemplateId('generator:receipt'),
        'receipt',
      );
      expect(GenerationService.logicalTemplateId(location), isNull);
      for (final reference in [
        'generator:',
        'generator:Receipt',
        'generator:list',
        'generator:../receipt',
        'generator:receipt\n',
      ]) {
        expect(
          () => GenerationService.logicalTemplateId(reference),
          throwsFormatException,
        );
      }
      expect(generator.logicalTemplateReferenceEvidence('model'), {
        'source': 'effective_generator_catalog',
        'generator': 'model',
        'template_source': 'inline',
        'status': 'resolved',
      });
      expect(generator.logicalTemplateReferenceEvidence('receipt'), {
        'source': 'effective_generator_catalog',
        'generator': 'receipt',
        'template_source': 'file',
        'status': 'resolved',
        'path': location,
      });
      expect(
        generator.templateReferenceStatuses(['generator:receipt', location]),
        {'generator:receipt': 'invalid_scope', location: 'resolved'},
      );
      expect(file.readAsBytesSync(), [0xff]);
      file.deleteSync();
      expect(
        generator.logicalTemplateReferenceEvidence('receipt')['status'],
        'missing',
      );
      expect(
        generator.logicalTemplateReferenceEvidence('receipts')['status'],
        'unregistered',
      );
    },
  );

  test('reports only compatible built-in generator identities as resolved', () {
    final generator = GenerationService(root, {});
    expect(generator.logicalTemplateReferenceEvidence('model'), {
      'source': 'effective_generator_catalog',
      'generator': 'model',
      'template_source': 'built-in',
      'status': 'resolved',
    });
    expect(
      generator.logicalTemplateReferenceEvidence('screen')['status'],
      'unavailable',
    );
    final pubspec = writeFixture('pubspec.yaml', '''
name: fixture
dependencies:
  flutter:
    sdk: flutter
''');
    expect(
      generator.logicalTemplateReferenceEvidence('screen')['status'],
      'resolved',
    );
    final custom = GenerationService(root, {'profile': 'custom'});
    expect(
      custom.logicalTemplateReferenceEvidence('screen')['status'],
      'unavailable',
    );
    pubspec.writeAsStringSync('name: [invalid');
    expect(
      generator.logicalTemplateReferenceEvidence('screen')['status'],
      'unavailable',
    );
  });

  test('requires explicit enum business values and validates identifiers', () {
    final generator = GenerationService(root, {});

    expect(
      () => generator.render('enum', 'property_status'),
      throwsA(isA<FormatException>()),
    );
    for (final values in ['open, open', 'closed, default', 'new-status', '']) {
      expect(
        () => generator.render(
          'enum',
          'property_status',
          variables: {'values': values},
        ),
        throwsA(isA<FormatException>()),
      );
    }

    final enumPlan = generator.render(
      'enum',
      'property_status',
      variables: {'values': 'forSale, sold'},
    );
    expect(enumPlan.values.single, contains('{ forSale, sold }'));
  });

  test(
    'selects state generators by profile even when both packages are declared',
    () {
      writeFixture('pubspec.yaml', 'dependencies: {bloc: any, riverpod: any}');
      for (final (fixture, types) in [
        ('reading_room', {'cubit', 'bloc'}),
        ('greenhouse', {'provider', 'notifier'}),
      ]) {
        final manifest = readYamlObject(
          File(
            path.join('integration_test', 'fixtures', fixture, 'profile.yaml'),
          ),
        );
        final service = GenerationService(root, {
          'profile': manifest['id'],
          'generators': manifest['generators'],
        });
        for (final (type, name, folder) in [
          ('cubit', 'login', 'controllers'),
          ('bloc', 'authentication', 'controllers'),
          ('provider', 'settings', 'state'),
          ('notifier', 'dashboard', 'state'),
        ]) {
          if (!types.contains(type)) {
            expect(service.types, isNot(contains(type)));
            expect(() => service.render(type, name), throwsFormatException);
            continue;
          }
          expect(service.types, contains(type));
          final code = service.render(
            type,
            name,
            variables: {
              if (fixture == 'greenhouse') ...{
                'garden_import': 'package:greenhouse/garden.dart',
                'controller_type': 'Irrigation',
                if (type == 'provider') 'queue_symbol': 'irrigationProvider',
              },
            },
          );
          expect(code.keys.single, 'lib/$folder/${name}_$type.dart');
          expect(code.values.single, isNot(contains('{{')));
        }
      }
    },
  );

  test('requires explicit architecture-specific definitions', () {
    final generator = GenerationService(root, {});
    for (final type in [
      'cubit',
      'bloc',
      'provider',
      'notifier',
      'interceptor',
    ]) {
      expect(generator.types, isNot(contains(type)));
      expect(
        () => generator.render(type, 'account'),
        throwsA(isA<FormatException>()),
      );
    }
  });

  test(
    'loads a local template and resolves declared variables and defaults',
    () {
      writeFixture('templates/receipt.dart.tmpl', '''
final class {{ class_name }}Receipt {
  const {{ class_name }}Receipt();

  static const event = '{{event}}';
}
''');
      final generator = GenerationService(root, {
        'profile': 'custom',
        'generators': {
          'command_receipt': {
            'template': 'templates/receipt.dart.tmpl',
            'output': '{{feature_path}}/{{directory}}',
            'naming': '{{name}}_receipt.dart',
            'variables': {'directory': 'data/models', 'event': null},
          },
        },
      });

      expect(generator.types, ['command_receipt']);
      final plan = generator.render(
        'command_receipt',
        'log_out',
        variables: {'event': 'logout'},
      );
      expect(plan.keys, [
        'lib/features/log_out/data/models/log_out_receipt.dart',
      ]);
      expect(plan.values.single, contains('class LogOutReceipt'));
      expect(plan.values.single, contains("event = 'logout'"));
      expect(
        () => generator.render('command_receipt', 'log_out'),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => generator.render(
          'command_receipt',
          'log_out',
          variables: {'event': 'logout', 'unknown': 'value'},
        ),
        throwsA(isA<FormatException>()),
      );
    },
  );

  test('blocks traversal and invalid file names in each plan component', () {
    final generator = GenerationService(root, {
      'generators': {
        'custom': {
          'content': 'class {{class_name}} {}',
          'output': '{{directory}}',
          'naming': '{{filename}}',
          'variables': {'directory': 'lib', 'filename': 'custom.dart'},
        },
      },
    });

    for (final directory in [
      '../outside',
      '/tmp',
      'C:/Temp',
      r'lib\nested',
      'lib/CON',
    ]) {
      expect(
        () => generator.render(
          'custom',
          'safe',
          variables: {'directory': directory},
        ),
        throwsA(isA<FormatException>()),
      );
    }
    for (final filename in [
      '../outside.dart',
      'a/b.dart',
      'example.yaml',
      'nul.dart',
    ]) {
      expect(
        () => generator.render(
          'custom',
          'safe',
          variables: {'filename': filename},
        ),
        throwsA(isA<FormatException>()),
      );
    }
    expect(
      () => generator.render('custom', 'bad-name'),
      throwsA(isA<FormatException>()),
    );
    expect(root.listSync(), isEmpty);
  });

  test('rejects executable directives, malformed placeholders and missing templates', () {
    GenerationService create(Map<String, Object> source) {
      return GenerationService(root, {
        'generators': {
          'custom': {'output': 'lib', 'naming': 'custom.dart', ...source},
        },
      });
    }

    expect(
      () => create({
        'content': 'class Safe {}',
        'hooks': ['dart some_script.dart'],
      }),
      throwsA(isA<FormatException>()),
    );
    for (final source in [
      {'content': 'class {{missing}} {}'},
      {'content': 'class {{!invalid}} {}'},
      {'template': 'missing.dart'},
      {'template': '../outside.dart'},
    ]) {
      expect(
        () => create(source).render('custom', 'safe'),
        throwsA(isA<FormatException>()),
      );
    }
  });

  test(
    'does not traverse symlinked template directories',
    () {
      final realFile = writeFixture('real/template.dart', 'class Safe {}');
      Link(path.join(root.path, 'linked')).createSync(realFile.parent.path);
      final generator = GenerationService(root, {
        'generators': {
          'custom': {
            'output': 'lib',
            'naming': 'custom.dart',
            'template': 'linked/template.dart',
          },
        },
      });

      expect(
        () => generator.render('custom', 'safe'),
        throwsA(isA<FormatException>()),
      );
      final evidence = generator.logicalTemplateReferenceEvidence('custom');
      expect(evidence['status'], 'invalid_record');
      expect(evidence, isNot(contains('path')));
    },
    skip: Platform.isWindows
        ? 'Windows link creation needs a developer-mode or privileged runner.'
        : false,
  );
}
