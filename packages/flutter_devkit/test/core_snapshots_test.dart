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

  File save(
    String id,
    Map<String, Object?> data, {
    bool includeGraph = false,
    Map<String, Object?>? git,
  }) {
    final entry = snapshots
        .create(id, data, includeGraph: includeGraph, git: git)
        .entries
        .single;
    return write(entry.key, entry.value);
  }

  Map<String, Object?> unit(
    String library,
    String source, {
    List<String> imports = const [],
    List<String> exports = const [],
  }) => {
    'library_uri': library,
    'source': source,
    'library_dependencies': imports,
    'library_exports': exports,
  };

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
    'persists deterministic graph evidence without changing contract diffs',
    () {
      const store = 'package:demo/src/store.dart';
      const reader = 'package:demo/src/reader.dart';
      const external = 'package:external/contract.dart';
      final contracts = report(
        symbols: [symbol(storeId)],
        roles: [role('store', storeId)],
      );
      final graphUnits = [
        unit(
          reader,
          'lib/src/reader.dart',
          imports: ['dart:core', store],
          exports: [store, external],
        ),
        unit(store, 'lib/src/store.dart', imports: ['dart:core']),
        unit(store, 'lib/src/store_part.dart'),
      ];
      final graphReport = {...contracts, 'library_units': graphUnits};
      final legacy = save('legacy', contracts);
      final current = save('current', graphReport, includeGraph: true);
      final currentText = current.readAsStringSync();
      final document = jsonDecode(currentText) as Map;
      expect(document['schema_version'], 2);
      expect(document['report'], contracts);
      expect(document['graph'], {'library_units': graphUnits});

      final reordered = {
        ...contracts,
        'library_units': [
          graphUnits[2],
          graphUnits[1],
          unit(
            reader,
            'lib/src/reader.dart',
            imports: [store, 'dart:core'],
            exports: [external, store],
          ),
        ],
      };
      expect(
        snapshots
            .create('reordered', reordered, includeGraph: true)
            .values
            .single,
        currentText,
      );

      final legacyGraph = snapshots.graph('legacy');
      expect(legacyGraph['status'], 'unavailable');
      expect(legacyGraph['snapshot'], {
        'id': 'legacy',
        'sha256': sha256.convert(legacy.readAsBytesSync()).toString(),
        'schema_version': 1,
      });
      final graph = snapshots.graph('current');
      expect(graph['status'], 'available');
      expect(graph['snapshot'], {
        'id': 'current',
        'sha256': sha256.convert(current.readAsBytesSync()).toString(),
        'schema_version': 2,
      });
      expect(graph['roots'], ['lib/src']);
      expect(graph['nodes'], [
        {
          'id': reader,
          'sources': ['lib/src/reader.dart'],
        },
        {
          'id': store,
          'sources': ['lib/src/store.dart', 'lib/src/store_part.dart'],
        },
      ]);
      expect(graph['edges'], [
        {'from': reader, 'to': store},
      ]);
      expect(graph['export_edges'], [
        {'from': reader, 'to': store},
      ]);
      expect(graph['outside_scope_exports'], [
        {'from': reader, 'to': external},
      ]);
      expect(graph['findings'], isEmpty);

      final diff = snapshots.diff('legacy', 'current');
      expect(diff['symbols'], {'added': [], 'removed': [], 'changed': []});
      expect(diff['roles'], {'added': [], 'removed': [], 'changed': []});
      expect(diff['roots_changed'], isFalse);
    },
  );

  test('reports partial evidence when the captured graph has findings', () {
    const findings = [
      {'source': 'lib/src/unresolved.dart', 'status': 'analysis_errors'},
    ];
    save('partial', {
      ...report(findings: findings),
      'library_units': [
        unit('package:demo/src/store.dart', 'lib/src/store.dart'),
      ],
    }, includeGraph: true);

    final result = snapshots.graph('partial');
    expect(result['status'], 'partial');
    expect(result['findings'], findings);
    expect(result['nodes'], hasLength(1));
  });

  test('round-trips exact Git provenance within a graph snapshot', () {
    final head40 = 'a' * 40;
    final head64 = 'b' * 64;
    final contracts = report(
      symbols: [symbol(storeId)],
      roles: [role('store', storeId)],
    );
    final graphReport = {
      ...contracts,
      'library_units': [
        unit('package:demo/src/store.dart', 'lib/src/store.dart'),
      ],
    };
    save('legacy', contracts);
    final provenance = <Map<String, Object?>>[
      {'status': 'clean', 'head': head40},
      {'status': 'dirty', 'head': head64},
      {'status': 'changed', 'head': head40},
      {'status': 'changed'},
      {'status': 'unavailable', 'head': head64},
      {'status': 'unavailable'},
    ];
    for (final (index, git) in provenance.indexed) {
      final id = 'git_$index';
      final stored = save(id, graphReport, includeGraph: true, git: git);
      final document = jsonDecode(stored.readAsStringSync()) as Map;
      expect(document['report'], contracts);
      expect(document['graph'], containsPair('git', git));
      final digest = sha256.convert(stored.readAsBytesSync()).toString();
      final graph = snapshots.graph(id);
      expect(graph['status'], 'available');
      expect(graph['snapshot'], {
        'id': id,
        'sha256': digest,
        'schema_version': 2,
        'git': git,
      });
      final diff = snapshots.diff('legacy', id);
      expect(diff['after'], {'id': id, 'sha256': digest});
      expect(diff['symbols'], {'added': [], 'removed': [], 'changed': []});
      expect(diff['roles'], {'added': [], 'removed': [], 'changed': []});
    }
  });

  test('keeps unstable and unavailable Git observations separate', () {
    final head = 'a' * 40;
    final captured = save(
      'graph',
      {
        ...report(),
        'library_units': [
          unit('package:demo/src/store.dart', 'lib/src/store.dart'),
        ],
      },
      includeGraph: true,
      git: {'status': 'clean', 'head': head},
    );
    final original = captured.readAsBytesSync();
    final baseline = snapshots.graph('graph');
    for (final (current, expected) in [
      ((status: 'clean', head: head), 'same_revision_clean'),
      ((status: 'dirty', head: head), 'worktree_dirty'),
      ((status: 'changed', head: null), 'current_changed'),
      ((status: 'unavailable', head: head), 'current_unavailable'),
      ((status: 'clean', head: 'b' * 40), 'head_changed'),
    ]) {
      final result = snapshots.graph('graph', currentGit: current);
      final comparison = result.remove('git_comparison') as Map;
      expect(result, baseline);
      expect(comparison['status'], expected);
      expect(comparison['current'], {
        'status': current.status,
        if (current.head != null) 'head': current.head,
      });
      expect(comparison['limitations'], isNotEmpty);
    }
    expect(captured.readAsBytesSync(), original);
  });

  test('rejects malformed Git provenance without exposing revision input', () {
    const marker = 'unshared_revision_marker';
    final validHead = 'a' * 40;
    final graphReport = {...report(), 'library_units': []};
    final invalid = <Map<String, Object?>>[
      {'status': 'clean'},
      {'status': 'dirty'},
      {'status': 'clean', 'head': marker},
      {'status': 'dirty', 'head': 'A' * 40},
      {'status': 'clean', 'head': '${'a' * 64}\n'},
      {'status': 'unavailable', 'head': 123},
      {'status': marker, 'head': validHead},
      {'status': 'clean', 'head': validHead, marker: true},
    ];
    final redacted = throwsA(
      isA<FormatException>().having(
        (error) => error.message,
        'message',
        isNot(contains(marker)),
      ),
    );
    for (final git in invalid) {
      expect(
        () => snapshots.create(
          'invalid_create',
          graphReport,
          includeGraph: true,
          git: git,
        ),
        redacted,
      );
    }
    for (final git in <Object>[...invalid, marker]) {
      write(
        '.devkit/registry/core/invalid_git.json',
        jsonEncode({
          'schema_version': 2,
          'report': report(),
          'graph': {'library_units': [], 'git': git},
        }),
      );
      expect(() => snapshots.graph('invalid_git'), redacted);
    }
    expect(snapshots.list(), ['invalid_git']);
  });

  test('rejects malformed v2 graph evidence without echoing unsafe paths', () {
    final invalidGraphs = [
      {'library_units': 'invalid'},
      {
        'library_units': [
          unit('package:demo/store.dart', '../private_graph_marker.dart'),
        ],
      },
      {
        'library_units': [
          unit(
            'package:demo/store.dart',
            'lib/store.dart',
            exports: ['file:///private_graph_marker.dart'],
          ),
        ],
      },
    ];
    final redacted = throwsA(
      isA<FormatException>().having(
        (error) => error.message,
        'message',
        isNot(contains('private_graph_marker')),
      ),
    );
    for (final invalid in invalidGraphs) {
      expect(
        () => snapshots.create('invalid_create', {
          ...report(),
          ...invalid,
        }, includeGraph: true),
        redacted,
      );
      write(
        '.devkit/registry/core/invalid.json',
        jsonEncode({'schema_version': 2, 'report': report(), 'graph': invalid}),
      );
      expect(() => snapshots.graph('invalid'), redacted);
    }
    expect(snapshots.list(), ['invalid']);
  });

  test('enforces the snapshot byte limit on reads and creates', () {
    const maxBytes = 16 * 1024 * 1024;
    final sizeError = throwsA(
      isA<FormatException>().having(
        (error) => error.message,
        'message',
        matches(RegExp('size|limit|MiB', caseSensitive: false)),
      ),
    );
    final stored = save('oversized', report());
    final handle = stored.openSync(mode: FileMode.append);
    try {
      handle.truncateSync(maxBytes + 1);
    } finally {
      handle.closeSync();
    }
    expect(() => snapshots.graph('oversized'), sizeError);
    expect(() => snapshots.diff('oversized', 'oversized'), sizeError);
    expect(
      () => snapshots.create('oversized_graph', {
        ...report(),
        'limitations': ['é' * (maxBytes ~/ 2)],
        'library_units': [],
      }, includeGraph: true),
      sizeError,
    );
    expect(snapshots.list(), ['oversized']);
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
        jsonEncode({'schema_version': 3, 'report': report()}),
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
