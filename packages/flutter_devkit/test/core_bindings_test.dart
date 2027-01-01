import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/flutter_devkit.dart'
    show CoreBindings, InfrastructureService;
import 'package:flutter_devkit/src/generation.dart';
import 'package:flutter_devkit/src/project.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;
  late Project project;

  File write(String relative, String contents) {
    final file = File(p.joinAll([root.path, ...relative.split('/')]));
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(contents);
    return file;
  }

  Map<String, dynamic> config(Map<String, Object?>? selector) => {
    'profile': 'custom',
    'infrastructure_roots': ['lib/src'],
    'infrastructure_roles': {if (selector != null) 'request_client': selector},
    'generators': {
      'request_adapter': {
        'output': 'lib/generated',
        'naming': '{{name}}.dart',
        'content': '''
import '{{request_import}}';

final class {{class_name}} {
  const {{class_name}}(this.client);
  final {{request_type}} client;
  static const label = '{{label}}';
}
''',
        'variables': {
          'request_import': null,
          'request_type': null,
          'label': null,
        },
      },
    },
    'generator_role_bindings': {
      'request_adapter': {
        'request_type': {'role': 'request_client', 'select': 'symbol'},
        'request_import': {'role': 'request_client', 'select': 'import_uri'},
      },
    },
  };

  Matcher error(String message) => isA<FormatException>().having(
    (error) => error.message,
    'message',
    contains(message),
  );

  setUp(() {
    root = Directory.systemTemp.createTempSync('devkit core binding fixture ');
    project = Project.find(path: root.path);
    write('pubspec.yaml', '''
name: demo
environment:
  sdk: '>=3.13.0 <4.0.0'
''');
    write(
      '.dart_tool/package_config.json',
      jsonEncode({
        'configVersion': 2,
        'packages': [
          {
            'name': 'demo',
            'rootUri': '../',
            'packageUri': 'lib/',
            'languageVersion': '3.13',
          },
        ],
      }),
    );
    write(
      'lib/src/client.dart',
      'class RequestClient {}\nclass HiddenClient {}\n',
    );
    write('lib/demo.dart', "export 'src/client.dart' show RequestClient;\n");
  });

  tearDown(() => root.deleteSync(recursive: true));

  test('single-role discovery only checks the selected class', () async {
    final configured = config({'symbol': 'RequestClient'});
    const role = 'request_client';
    final report = await InfrastructureService(
      project,
      configured,
    ).discoverForClass(role, (element) async => false);
    final symbols = (report['symbols'] as List).cast<Map>();
    expect(
      symbols.singleWhere(
        (s) => s['name'] == 'RequestClient',
      )['class_compatible'],
      isFalse,
    );
    expect(
      symbols.singleWhere((s) => s['name'] == 'HiddenClient'),
      isNot(contains('class_compatible')),
    );
  });

  test('single-role binding honors the consumer constraint', () async {
    const role = 'request_client';
    final bindings = CoreBindings(project, config({'symbol': 'RequestClient'}));
    await expectLater(
      bindings.resolveClass(role, (_) async => false),
      throwsFormatException,
    );
    expect(
      await bindings.resolveClass(
        role,
        (element) async => element.name == 'RequestClient',
      ),
      (name: 'RequestClient', importUri: 'package:demo/demo.dart'),
    );
  });

  test(
    'uses real discovered symbols and public imports to render a generator',
    () async {
      final configured = config({
        'symbol': 'RequestClient',
        'library_uri': 'package:demo/src/client.dart',
      });
      final input = {'label': 'Read catalog'};
      final variables = await CoreBindings(
        project,
        configured,
      ).resolve('request_adapter', input);

      expect(input, {'label': 'Read catalog'});
      expect(variables, {
        'label': 'Read catalog',
        'request_type': 'RequestClient',
        'request_import': 'package:demo/demo.dart',
      });
      final plan = GenerationService(
        root,
        configured,
      ).render('request_adapter', 'catalog_adapter', variables: variables);
      expect(plan.keys, ['lib/generated/catalog_adapter.dart']);
      expect(plan.values.single, contains("import 'package:demo/demo.dart';"));
      expect(plan.values.single, contains('final RequestClient client;'));
      expect(plan.values.single, contains("label = 'Read catalog'"));
      expect(
        File(p.join(root.path, 'lib', 'generated', 'catalog_adapter.dart'))
            .existsSync(),
        isFalse,
      );
    },
  );

  test(
    'uses the requested public export when several imports are verified',
    () async {
      write('lib/other.dart', "export 'src/client.dart' show RequestClient;\n");
      final configured = config({
        'symbol': 'RequestClient',
        'library_uri': 'package:demo/other.dart',
      });
      final result = await CoreBindings(
        project,
        configured,
      ).resolve('request_adapter', {});
      expect(result['request_import'], 'package:demo/other.dart');
    },
  );

  test(
    'rejects ambiguous public imports when selector only names the declaration',
    () async {
      write('lib/other.dart', "export 'src/client.dart' show RequestClient;\n");
      final configured = config({
        'symbol': 'RequestClient',
        'library_uri': 'package:demo/src/client.dart',
      });

      await expectLater(
        CoreBindings(project, configured).resolve('request_adapter', {}),
        throwsA(error('ambiguous public imports')),
      );
    },
  );

  test(
    'source selects a declaration without bypassing verified exports',
    () async {
      write('lib/src/alternate.dart', 'class RequestClient {}\n');
      write('lib/alternate.dart', "export 'src/alternate.dart';\n");
      Future<Map<String, String>> resolve(String symbol, String source) =>
          CoreBindings(
            project,
            config({'symbol': symbol, 'source': source}),
          ).resolve('request_adapter', {});
      expect(await resolve('RequestClient', 'lib/src/alternate.dart'), {
        'request_import': 'package:demo/alternate.dart',
        'request_type': 'RequestClient',
      });
      await expectLater(
        resolve('HiddenClient', 'lib/src/client.dart'),
        throwsA(error('is not_importable')),
      );
      await expectLater(
        resolve('RequestClient', 'lib/alternate.dart'),
        throwsA(error('is missing')),
      );
    },
  );

  test('fails each unresolved role state explicitly', () async {
    await expectLater(
      CoreBindings(project, config(null)).resolve('request_adapter', {}),
      throwsA(error('not configured in infrastructure_roles')),
    );
    await expectLater(
      CoreBindings(
        project,
        config({'symbol': 'Missing'}),
      ).resolve('request_adapter', {}),
      throwsA(error('is missing')),
    );
    await expectLater(
      CoreBindings(
        project,
        config({'symbol': 'HiddenClient'}),
      ).resolve('request_adapter', {}),
      throwsA(error('is not_importable')),
    );

    write('lib/src/alternate.dart', 'class RequestClient {}\n');
    write('lib/alternate.dart', "export 'src/alternate.dart';\n");
    await expectLater(
      CoreBindings(
        project,
        config({'symbol': 'RequestClient'}),
      ).resolve('request_adapter', {}),
      throwsA(error('is ambiguous')),
    );
  });

  test(
    'unbound generators and empty maps keep ordinary variables untouched',
    () async {
      final input = {'request_type': 'SuppliedClient'};
      final bindings = CoreBindings(project, {
        ...config({'symbol': 'RequestClient'}),
        'infrastructure_roots': 'invalid if discovery is attempted',
      });
      expect(await bindings.resolve('model', input), same(input));
      final emptyBindings = CoreBindings(project, {
        'generator_role_bindings': {'request_adapter': {}},
        'infrastructure_roots': 'invalid if discovery is attempted',
      });
      expect(
        await emptyBindings.resolve('request_adapter', input),
        same(input),
      );
    },
  );

  test('rejects an attempted override before performing discovery', () async {
    final bindings = CoreBindings(project, {
      ...config({'symbol': 'RequestClient'}),
      'infrastructure_roots': 'invalid if discovery is attempted',
    });
    await expectLater(
      bindings.resolve('request_adapter', {'request_type': 'RequestClient'}),
      throwsA(error('Remove the --var override')),
    );
  });

  test('rejects malformed generator binding definitions', () {
    for (final invalid in [
      null,
      [],
      {'list': {}},
      {'not_a_path/': {}},
      {'model': null},
      {
        'model': {'bad variable': {}},
      },
      {
        'model': {
          'type': {'role': 'request_client'},
        },
      },
      {
        'model': {
          'type': {'role': 'request_client', 'select': 'resource'},
        },
      },
      {
        'model': {
          'type': {'role': ' ', 'select': 'symbol'},
        },
      },
      {
        'model': {
          'type': {
            'role': 'request_client',
            'select': 'symbol',
            'extra': 'value',
          },
        },
      },
    ]) {
      expect(
        () => CoreBindings(project, {'generator_role_bindings': invalid}),
        throwsA(isA<FormatException>()),
        reason: invalid.toString(),
      );
    }
  });
}
