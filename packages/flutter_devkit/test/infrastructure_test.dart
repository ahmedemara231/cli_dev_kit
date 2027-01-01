import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/infrastructure.dart';
import 'package:flutter_devkit/src/project.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory workspace;
  late Directory package;
  late Project project;

  void write(String relative, String contents) {
    final file = File(p.joinAll([package.path, ...relative.split('/')]));
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(contents);
  }

  Future<Map<String, Object?>> discover({
    List<String> roots = const ['lib/src'],
    Map<String, Object> roles = const {},
  }) {
    return InfrastructureService(project, {
      'infrastructure_roots': roots,
      'infrastructure_roles': roles,
    }).discover();
  }

  List<Map<String, Object?>> rows(
    Map<String, Object?> report,
    String section,
  ) => (report[section] as List).cast<Map<String, Object?>>();

  setUp(() {
    workspace = Directory.systemTemp.createTempSync('devkit_contracts_');
    package = Directory(p.join(workspace.path, 'shared project'))..createSync();
    project = Project.find(path: package.path);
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
  });

  tearDown(() => workspace.deleteSync(recursive: true));

  test(
    'resolves public method, field, constructor, and exported types',
    () async {
      write(
        'lib/types.dart',
        'typedef Request = ({String query, int? page});\n',
      );
      write('lib/src/registry.dart', '''
import '../types.dart';

/// Loads a request.
class Store<T extends Object> {
  const Store({required this.current, this.prefix = ''});
  final T current;
  final String prefix;

  Future<T?> load(Request options, {required bool refresh}) async => current;
  int get count => 1;
  void _private() {}
}

class _Private {}
class HiddenPublicDeclaration {}
''');
      write('lib/demo.dart', "export 'src/registry.dart' show Store;\n");
      final report = await discover(
        roles: {
          'storage': {
            'symbol': 'Store',
            'library_uri': 'package:demo/demo.dart',
          },
          'private_request': {'symbol': 'HiddenPublicDeclaration'},
        },
      );
      expect(rows(report, 'findings'), isEmpty);
      final symbols = rows(report, 'symbols');
      expect(symbols.map((symbol) => symbol['name']), [
        'HiddenPublicDeclaration',
        'Store',
      ]);
      final store = symbols.last;
      expect(store['id'], 'package:demo/src/registry.dart#Store');
      expect(store['package'], 'demo');
      expect(store['kind'], 'class');
      expect(store['source'], 'lib/src/registry.dart');
      expect(store['line'], 4);
      expect(store['import_uris'], ['package:demo/demo.dart']);
      expect(store['protected'], isTrue);
      expect(store['documented'], isTrue);
      expect(
        store['library_dependencies'],
        contains('package:demo/types.dart'),
      );
      expect(store['type_parameters'], [
        {'name': 'T', 'bound': 'Object'},
      ]);
      final constructor = rows(store, 'constructors').single;
      expect(rows(constructor, 'parameters'), [
        {
          'name': 'current',
          'type': 'T',
          'named': true,
          'required': true,
          'has_default': false,
        },
        {
          'name': 'prefix',
          'type': 'String',
          'named': true,
          'required': false,
          'has_default': true,
        },
      ]);
      expect(rows(store, 'fields').map((field) => field['name']), [
        'current',
        'prefix',
      ]);
      expect(rows(store, 'getters').single['name'], 'count');
      final load = rows(store, 'methods').single;
      expect(load['name'], 'load');
      expect(load['return_type'], 'Future<T?>');
      expect(
        rows(load, 'parameters').first['type'],
        '({int? page, String query})',
      );
      expect(rows(load, 'parameters').first['type_alias'], 'Request');
      expect(rows(load, 'parameters').last['required'], isTrue);
      final roles = rows(report, 'roles');
      expect(roles.map((role) => role['status']), [
        'not_importable',
        'resolved',
      ]);
      expect(roles.last['contract_id'], store['id']);
    },
  );

  test('reports missing and ambiguous roles independently', () async {
    write('lib/first/api.dart', 'class Client {}\n');
    write('lib/second/api.dart', 'class Client {}\n');
    final report = await discover(
      roots: ['lib/first', 'lib/second'],
      roles: {
        'choice': {'symbol': 'Client'},
        'first': {
          'symbol': 'Client',
          'library_uri': 'package:demo/first/api.dart',
        },
        'unknown': {'symbol': 'Missing'},
      },
    );
    final roles = rows(report, 'roles');
    expect(roles.map((role) => role['status']), [
      'ambiguous',
      'resolved',
      'missing',
    ]);
    expect(roles.first['candidates'], [
      'package:demo/first/api.dart#Client',
      'package:demo/second/api.dart#Client',
    ]);
    expect(roles[1]['contract_id'], 'package:demo/first/api.dart#Client');
  });

  test('requires declared static fields without inferring a role from matching types', () async {
    write('lib/src/a.dart', '''
class Parent { static const limit = 3; }
class Catalog extends Parent {
  static const entries = ['one'];
  static int get size => entries.length;
}
''');
    write('lib/src/b.dart', 'class Catalog {}');
    write('lib/demo.dart', "export 'src/a.dart';");
    write('lib/other.dart', "export 'src/b.dart';");
    const selector = {
      'symbol': 'Catalog',
      'required_static_fields': {'entries': 'List<String>'},
    };
    final report = await discover(
      roles: {
        'ambiguous': selector,
        'exact': {...selector, 'source': 'lib/src/a.dart'},
        'incompatible': {
          ...selector,
          'source': 'lib/src/a.dart',
          'required_static_fields': {'size': 'int', 'limit': 'int'},
        },
      },
    );
    final roles = rows(report, 'roles');
    expect(roles.first['status'], 'ambiguous');
    expect(roles.first, isNot(contains('missing_static_fields')));
    expect(roles[1]['status'], 'resolved');
    expect(roles.last['status'], 'incompatible');
    expect(roles.last['missing_static_fields'], ['limit', 'size']);
  });

  test('requires declared public instance methods', () async {
    write('lib/src/store.dart', '''
class Base {
  void reset() {}
}
class Store extends Base {
  void save() {}
  String load(int key) => 'value';
  static void open() {}
  bool get ready => true;
  final int count = 0;
}
enum Mode {
  local;
  void save() {}
}
extension Extra on String {
  void save() {}
}
''');
    write('lib/demo.dart', "export 'src/store.dart' show Store, Mode, Extra;");
    final report = await discover(
      roles: {
        'compatible': {
          'symbol': 'Store',
          'source': 'lib/src/store.dart',
          'library_uri': 'package:demo/demo.dart',
          'required_methods': ['save', 'load'],
        },
        'enum_role': {
          'symbol': 'Mode',
          'required_methods': ['save'],
        },
        'extension_role': {
          'symbol': 'Extra',
          'required_methods': ['save'],
        },
        'incompatible': {
          'symbol': 'Store',
          'required_methods': [
            'reset',
            'load',
            'ready',
            'open',
            'count',
            'drop',
          ],
        },
        'unconstrained': {'symbol': 'Store'},
      },
    );
    expect(rows(report, 'findings'), isEmpty);
    const store = 'package:demo/src/store.dart#Store';
    final roles = rows(report, 'roles');
    expect(roles.first['status'], 'resolved');
    expect(roles.first['required_methods'], ['load', 'save']);
    expect(roles.first['contract_id'], store);
    expect(roles[1]['status'], 'resolved');
    expect(roles[1]['contract_id'], 'package:demo/src/store.dart#Mode');
    expect(roles[2]['status'], 'incompatible');
    expect(roles[2]['missing_methods'], ['save']);
    expect(roles[2], isNot(contains('contract_id')));
    expect(roles[3], {
      'role': 'incompatible',
      'symbol': 'Store',
      'status': 'incompatible',
      'required_methods': ['count', 'drop', 'load', 'open', 'ready', 'reset'],
      'missing_methods': ['count', 'drop', 'open', 'ready', 'reset'],
      'candidates': [store],
    });
    expect(roles.last, {
      'role': 'unconstrained',
      'symbol': 'Store',
      'status': 'resolved',
      'candidates': [store],
      'contract_id': store,
    });
  });

  test('checks exact method signatures alongside name requirements', () async {
    write('lib/src/store.dart', '''
class Store {
  void clear() {}
  String? fetch(int key, String path, {bool refresh = false, required int limit}) => null;
  void reset<T>() {}
}
''');
    write('lib/demo.dart', "export 'src/store.dart';");
    const key = {'type': 'int', 'named': false, 'required': true};
    const path = {'type': 'String', 'named': false, 'required': true};
    const limit = {
      'name': 'limit',
      'type': 'int',
      'named': true,
      'required': true,
    };
    const refresh = {
      'name': 'refresh',
      'type': 'bool',
      'named': true,
      'required': false,
    };
    // Positional names are irrelevant and named arguments may be reordered.
    const fetch = {
      'name': 'fetch',
      'return_type': 'String?',
      'parameters': [key, path, limit, refresh],
    };
    Map<String, Object> withRefresh(Map<String, Object> parameter) => {
      ...fetch,
      'parameters': [key, path, limit, parameter],
    };
    final variants = {
      'compatible': fetch,
      'return_type': {...fetch, 'return_type': 'String'},
      'positional_order': {
        ...fetch,
        'parameters': [path, key, limit, refresh],
      },
      'missing_argument': {
        ...fetch,
        'parameters': [key, path, limit],
      },
      'named_type': withRefresh({...refresh, 'type': 'bool?'}),
      'named_required': withRefresh({...refresh, 'required': true}),
      'named_name': withRefresh({...refresh, 'name': 'force'}),
    };
    final report = await discover(
      roles: {
        for (final entry in variants.entries)
          entry.key: {
            'symbol': 'Store',
            'required_methods': ['clear', entry.value],
          },
        'multiple': {
          'symbol': 'Store',
          'required_methods': [
            {'name': 'reset', 'return_type': 'void', 'parameters': []},
            'delete',
            {...fetch, 'return_type': 'int'},
          ],
        },
      },
    );
    expect(rows(report, 'findings'), isEmpty);
    final roles = {for (final row in rows(report, 'roles')) row['role']: row};
    final compatible = roles['compatible']!;
    expect(compatible['status'], 'resolved');
    expect(compatible['contract_id'], 'package:demo/src/store.dart#Store');
    expect(compatible, isNot(contains('signature_mismatches')));
    for (final name in {...variants.keys, 'multiple'}..remove('compatible')) {
      final role = roles[name]!;
      expect(role['status'], 'incompatible', reason: name);
      expect(role, isNot(contains('contract_id')), reason: name);
      expect(
        role['signature_mismatches'],
        name == 'multiple' ? ['fetch', 'reset'] : ['fetch'],
        reason: name,
      );
      if (name == 'multiple') {
        expect(role['missing_methods'], ['delete']);
      } else {
        expect(role, isNot(contains('missing_methods')), reason: name);
      }
    }
  });

  test('checks methods only after resolving one importable symbol', () async {
    write('lib/src/first.dart', 'class Client { void send() {} }');
    write('lib/src/second.dart', 'class Client {} class Internal {}');
    write('lib/first.dart', "export 'src/first.dart';");
    write('lib/second.dart', "export 'src/second.dart' show Client;");
    final report = await discover(
      roles: {
        for (final symbol in ['Client', 'Internal', 'Unknown'])
          symbol.toLowerCase(): {
            'symbol': symbol,
            'required_methods': ['send'],
          },
      },
    );
    expect(rows(report, 'findings'), isEmpty);
    final roles = rows(report, 'roles');
    expect(roles.map((role) => role['status']), [
      'ambiguous',
      'not_importable',
      'missing',
    ]);
    expect(roles.first['candidates'], [
      'package:demo/src/first.dart#Client',
      'package:demo/src/second.dart#Client',
    ]);
    for (final role in roles) {
      expect(role, isNot(contains('contract_id')));
      expect(role, isNot(contains('missing_methods')));
    }
  });

  test('rejects malformed or contradictory signature declarations', () async {
    const method = {'name': 'send', 'return_type': 'void', 'parameters': []};
    const value = {'type': 'int', 'named': false, 'required': true};
    const named = {
      'type': 'int',
      'named': true,
      'required': true,
      'name': 'key',
    };
    for (final requirements in [
      [method, 'send'],
      [
        {...method, 'extra': true},
      ],
      [
        {...method, 'return_type': '  '},
      ],
      [
        {...method}..remove('parameters'),
      ],
      for (final params in [
        [named, named],
        [named, value],
        [
          {...value, 'required': false},
          value,
        ],
        [
          {...value, 'name': 'position'},
        ],
        [
          {...value, 'required': 'true'},
        ],
        [
          {...value, 'named': true},
        ],
        [
          {...value, 'type': 'bad\ninput'},
        ],
      ])
        [
          {...method, 'parameters': params},
        ],
    ]) {
      await expectLater(
        discover(
          roles: {
            'client': {'symbol': 'Client', 'required_methods': requirements},
          },
        ),
        throwsFormatException,
      );
    }
  });

  test('rejects malformed required method lists', () async {
    for (final methods in [
      null,
      'load',
      [],
      ['load', 1],
      ['load', 'load'],
      [''],
      ['_private'],
      ['1load'],
      [' load'],
      ['Store.load'],
      ['load()'],
    ]) {
      await expectLater(
        discover(
          roles: {
            'lookup': {'symbol': 'Store', 'required_methods': methods},
          },
        ),
        throwsFormatException,
        reason: 'required_methods = $methods',
      );
    }
  });

  test(
    'preserves declaring part provenance across overlapping roots',
    () async {
      write('lib/src/whole.dart', '''
part 'parts/fragment.dart';
typedef Serializer<T> = String Function(T);

const defaultPort = 8000;
''');
      write('lib/src/parts/fragment.dart', '''
part of '../whole.dart';
enum Mode { live, simulated }
''');
      write('lib/demo.dart', "export 'src/whole.dart';\n");
      final report = await discover(
        roots: ['lib/src', 'lib/src/parts'],
        roles: {
          'declared': {
            'symbol': 'Mode',
            'source': 'lib/src/parts/fragment.dart',
            'library_uri': 'package:demo/demo.dart',
          },
          'owner': {'symbol': 'Mode', 'source': 'lib/src/whole.dart'},
          'wrong_case': {
            'symbol': 'Mode',
            'source': 'lib/src/parts/Fragment.dart',
          },
          'wrong_library': {
            'symbol': 'Mode',
            'source': 'lib/src/parts/fragment.dart',
            'library_uri': 'package:demo/other.dart',
          },
        },
      );
      final roles = rows(report, 'roles');
      expect(roles.first['contract_id'], 'package:demo/src/whole.dart#Mode');
      expect(
        roles.skip(1).map((row) => row['status']),
        everyElement('missing'),
      );
      expect(
        roles.skip(1).map((row) => row['candidates']),
        everyElement(isEmpty),
      );
      expect(rows(report, 'findings'), isEmpty);
      final symbols = rows(report, 'symbols');
      expect(symbols.map((symbol) => symbol['name']), [
        'Mode',
        'Serializer',
        'defaultPort',
      ]);
      expect(symbols.first['source'], 'lib/src/parts/fragment.dart');
      expect(symbols.first['id'], 'package:demo/src/whole.dart#Mode');
      expect(symbols.first['import_uris'], ['package:demo/demo.dart']);
      expect(symbols.last['import_uris'], ['package:demo/demo.dart']);
      expect(symbols.last['type'], 'int');
    },
  );

  test('ignores symlinks and withholds out-of-scope file directives', () async {
    final external = File(p.join(workspace.path, 'external.dart'))
      ..writeAsStringSync('class OutOfScope {}\n');
    write('lib/src/safe.dart', 'class Safe {}\n');
    write('lib/src/unsafe.dart', "export '../../..//external.dart';\n");
    final symlink = Link(p.join(package.path, 'lib', 'src', 'external.dart'));
    if (!Platform.isWindows) symlink.createSync(external.path);
    final report = await discover();
    expect(rows(report, 'symbols').map((symbol) => symbol['name']), ['Safe']);
    expect(rows(report, 'findings'), [
      {'source': 'lib/src/unsafe.dart', 'status': 'out_of_scope_directive'},
    ]);
  });

  test(
    'reports unresolved source and missing roots with actionable metadata',
    () async {
      write(
        'lib/src/incomplete.dart',
        "import 'package:unavailable/api.dart';\nclass NotResolved implements External {}\n",
      );
      final report = await discover(roots: ['lib/src', 'lib/missing']);
      expect(rows(report, 'symbols'), isEmpty);
      final findings = rows(report, 'findings');
      expect(findings.map((finding) => finding['status']), [
        'missing_root',
        'analysis_errors',
      ]);
      expect(findings.last['codes'], contains('uri_does_not_exist'));
    },
  );

  test('failed library units withhold only affected public imports', () async {
    // A broken owner with a healthy declaration in its part.
    write('lib/src/owner.dart', "part 'entry.dart'; void bad() => absent();");
    write('lib/src/entry.dart', "part of 'owner.dart'; class Entry {}");
    write('lib/entry.dart', "export 'src/owner.dart';");
    // A clean owner with a broken sibling of its declaration.
    write('lib/src/client.dart', "part 'client_part.dart'; class Client {}");
    write(
      'lib/src/client_part.dart',
      "part of 'client.dart'; void bad() => absent();",
    );
    write('lib/clients.dart', "export 'src/client.dart';");
    // A clean declaration exposed by a barrel whose own part fails.
    write('lib/src/events.dart', 'class Event {}');
    write(
      'lib/events.dart',
      "export 'src/events.dart'; part 'src/invalid.dart';",
    );
    write(
      'lib/src/invalid.dart',
      "part of '../events.dart'; void bad() => absent();",
    );
    write('lib/src/valid.dart', 'class Valid {}');
    write('lib/valid.dart', "export 'src/valid.dart';");

    final report = await discover(
      roles: {
        for (final name in ['Client', 'Entry', 'Event', 'Valid'])
          name.toLowerCase(): {'symbol': name},
      },
    );
    expect(
      rows(report, 'findings').map((r) => r['source']),
      unorderedEquals([
        'lib/src/owner.dart',
        'lib/src/client_part.dart',
        'lib/src/invalid.dart',
      ]),
    );
    expect(
      rows(report, 'symbols').map((r) => r['name']),
      unorderedEquals(['Client', 'Entry', 'Event', 'Valid']),
    );
    expect(
      {for (final row in rows(report, 'roles')) row['role']: row['status']},
      {
        'client': 'not_importable',
        'entry': 'not_importable',
        'event': 'not_importable',
        'valid': 'resolved',
      },
    );
  });

  test('rejects unsafe declaration selectors without echoing paths', () async {
    for (final source in [
      null,
      42,
      '',
      '/private.dart',
      '../private.dart',
      'lib/.git/private.dart',
      'package:demo/private.dart',
      'lib/source.txt',
    ]) {
      await expectLater(
        discover(
          roles: {
            'lookup': {'symbol': 'Store', 'source': source},
          },
        ),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            allOf(contains('Role source'), isNot(contains('private.dart'))),
          ),
        ),
      );
    }
  });

  test('rejects invalid role selectors before walking roots', () async {
    await expectLater(
      discover(
        roots: ['lib/missing'],
        roles: {
          'lookup': {'class': 'Store'},
        },
      ),
      throwsFormatException,
    );
  });
}
