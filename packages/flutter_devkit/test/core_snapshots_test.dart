import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/core_snapshots.dart';
import 'package:flutter_devkit/src/project.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  const storeId = 'package:demo/src/store.dart#Store';
  const obsoleteId = 'package:demo/src/store.dart#Obsolete';
  const addedId = 'package:demo/src/store.dart#Added';

  late Directory directory;
  late Project project;
  late CoreSnapshots snapshots;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('devkit snapshots ');
    project = Project.find(path: directory.path);
    snapshots = CoreSnapshots(project);
  });

  tearDown(() => directory.deleteSync(recursive: true));

  Map<String, Object?> symbol(
    String id, {
    List<String> imports = const ['package:demo/demo.dart'],
    List<Object?> methods = const [],
    List<Object?> fields = const [],
    int line = 4,
  }) => {
    'id': id,
    'name': id.split('#').last,
    'kind': 'class',
    'library_uri': 'package:demo/src/store.dart',
    'import_uris': imports,
    'source': 'lib/src/store.dart',
    'line': line,
    'methods': methods,
    'fields': fields,
  };

  Map<String, Object?> method(
    String name, {
    String result = 'void',
    List<Object?> parameters = const [],
  }) => {
    'name': name,
    'kind': 'method',
    'return_type': result,
    'parameters': parameters,
  };

  Map<String, Object?> report({
    List<Object?> symbols = const [],
    List<Object?> roles = const [],
    List<String> roots = const ['lib/src'],
    List<Object?> findings = const [],
  }) => {
    'symbols': symbols,
    'roles': roles,
    'roots': roots,
    'findings': findings,
    'limitations': ['Inventory covers declared members.'],
  };

  Map<String, Object?> role(String name, String target) => {
    'role': name,
    'symbol': target.split('#').last,
    'status': 'resolved',
    'candidates': [target],
    'contract_id': target,
  };

  File write(String relative, String contents) {
    final file = File(project.resolve(relative));
    file.parent.createSync(recursive: true);
    return file..writeAsStringSync(contents);
  }

  File save(String id, Map<String, Object?> data) {
    final entry = snapshots.create(id, data).entries.single;
    return write(entry.key, entry.value);
  }

  test('prepares an unwritten v1 document and lists stored IDs', () {
    final snapshot = snapshots.create('before', report());
    expect(snapshot.keys.single, '.devkit/registry/core/before.json');
    final document = jsonDecode(snapshot.values.single) as Map;
    expect(document['schema_version'], 1);
    expect(document['report'], report());
    expect(directory.listSync(), isEmpty);
    expect(snapshots.list(), isEmpty);

    save('before', report());
    save('after', report());
    write('.devkit/registry/core/README.txt', 'Local notes');
    expect(snapshots.list(), ['after', 'before']);
  });

  test('reports contract and role deltas with exact byte digests', () {
    final before = save(
      'before',
      report(
        symbols: [
          symbol(storeId, methods: [method('load', result: 'String')]),
          symbol(obsoleteId),
        ],
        roles: [role('model', storeId), role('old', obsoleteId)],
      ),
    );
    final after = save(
      'after',
      report(
        roots: ['lib/src/current'],
        findings: [
          {'source': 'lib/src/stale.dart', 'status': 'analysis_errors'},
        ],
        symbols: [
          symbol(addedId),
          symbol(
            storeId,
            imports: ['package:demo/public.dart'],
            methods: [method('load', result: 'String?')],
            fields: [
              {'name': 'enabled', 'kind': 'field', 'type': 'bool'},
            ],
          ),
        ],
        roles: [role('model', storeId), role('new', addedId)],
      ),
    );

    final diff = snapshots.diff('before', 'after');
    expect(diff['before'], {
      'id': 'before',
      'sha256': sha256.convert(before.readAsBytesSync()).toString(),
    });
    expect(diff['after'], {
      'id': 'after',
      'sha256': sha256.convert(after.readAsBytesSync()).toString(),
    });
    expect(diff['symbols'], {
      'added': [addedId],
      'removed': [obsoleteId],
      'changed': [
        {
          'id': storeId,
          'fields': ['fields', 'import_uris', 'methods'],
        },
      ],
    });
    expect(diff['roles'], {
      'added': ['new'],
      'removed': ['old'],
      'changed': [],
    });
    expect(diff['affected_roles'], ['model', 'new', 'old']);
    expect(diff['roots_changed'], isTrue);
    expect(diff['finding_counts'], {'before': 0, 'after': 1});
  });

  test('ignores declaration order, root order, map order, and line moves', () {
    final early = symbol(
      storeId,
      imports: ['package:demo/a.dart', 'package:demo/b.dart'],
      methods: [method('refresh'), method('submit')],
    );
    final late = symbol(
      storeId,
      imports: ['package:demo/b.dart', 'package:demo/a.dart'],
      methods: [method('submit'), method('refresh')],
      line: 200,
    );
    save('before', report(symbols: [early], roots: ['lib/api', 'lib/src']));
    save(
      'after',
      report(
        symbols: [Map.fromEntries(late.entries.toList().reversed)],
        roots: ['lib/src', 'lib/api'],
      ),
    );
    final diff = snapshots.diff('before', 'after');
    expect(diff['symbols'], {'added': [], 'removed': [], 'changed': []});
    expect(diff['roots_changed'], isFalse);
  });

  test('preserves formal parameter order and detects changed role status', () {
    final parameters = [
      {'name': 'first', 'type': 'int'},
      {'name': 'second', 'type': 'int'},
    ];
    save(
      'before',
      report(
        symbols: [
          symbol(storeId, methods: [method('load', parameters: parameters)]),
        ],
        roles: [role('store', storeId)],
      ),
    );
    save(
      'after',
      report(
        symbols: [
          symbol(
            storeId,
            methods: [method('load', parameters: parameters.reversed.toList())],
          ),
        ],
        roles: [
          {
            'role': 'store',
            'symbol': 'Other',
            'status': 'missing',
            'candidates': [],
          },
        ],
      ),
    );
    final diff = snapshots.diff('before', 'after');
    expect((diff['symbols'] as Map)['changed'], [
      {
        'id': storeId,
        'fields': ['methods'],
      },
    ]);
    expect((diff['roles'] as Map)['changed'], [
      {
        'id': 'store',
        'fields': ['candidates', 'contract_id', 'status', 'symbol'],
      },
    ]);
  });

  test(
    'rejects corrupt JSON without echoing content, versions, and shapes',
    () {
      save('before', report());
      write('.devkit/registry/core/garbled.json', 'secret-value');
      expect(
        () => snapshots.diff('before', 'garbled'),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            isNot(contains('secret-value')),
          ),
        ),
      );

      write(
        '.devkit/registry/core/future.json',
        jsonEncode({'schema_version': 2, 'report': report()}),
      );
      expect(() => snapshots.diff('before', 'future'), throwsFormatException);
      expect(
        () => snapshots.create(
          'duplicate',
          report(symbols: [symbol(storeId), symbol(storeId)]),
        ),
        throwsFormatException,
      );
      expect(
        () => snapshots.create(
          'unresolved',
          report(roles: [role('missing', storeId)]),
        ),
        throwsFormatException,
      );
      expect(
        () => snapshots.create(
          'malformed',
          report(
            symbols: [
              {...symbol(storeId), 'methods': 'not a list'},
            ],
          ),
        ),
        throwsFormatException,
      );
    },
  );

  test('rejects escaping IDs and refuses to open a link', () {
    expect(
      () => snapshots.create('../escape', report()),
      throwsFormatException,
    );
    expect(() => snapshots.diff('absent', 'absent'), throwsFormatException);
    final valid = save('inside', report());
    if (!Platform.isWindows) {
      final linkPath = p.join(valid.parent.path, 'link.json');
      Link(linkPath).createSync(valid.path);
      expect(snapshots.list(), ['inside']);
      expect(() => snapshots.diff('inside', 'link'), throwsFormatException);
    }
  });
}
