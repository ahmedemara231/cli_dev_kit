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

  Map<String, Object?> declaration(
    int line, {
    String source = 'lib/src/store.dart',
    String kind = 'import',
    String defaultTarget = 'dart:async',
    List<Map<String, Object?>> alternatives = const [
      {
        'condition': 'dart.library.io',
        'target': 'dart:collection',
        'has_comparison': false,
      },
    ],
  }) => {
    'source': source,
    'line': line,
    'kind': kind,
    'default_target': defaultTarget,
    'alternatives': alternatives,
    'evidence': 'declared',
  };

  void expectDeclarations(Map graph, Map<String, Object?> expected) {
    final fields = {...graph['conditional_directives'] as Map};
    expect(fields.remove('limitations'), isNotEmpty);
    expect(fields, expected);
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

  test(
    'checks recorded method requirements against the captured signature',
    () {
      final baseline = {
        ...role('store', storeId),
        'required_methods': ['load', 'save'],
      };
      final incompatible = {
        ...baseline,
        'status': 'incompatible',
        'missing_methods': ['save'],
      }..remove('contract_id');
      final load = {...method('load'), 'static': false};
      final instance = {...method('save'), 'static': false};
      Map<String, Object?> capture(
        Map<String, Object?> binding, {
        bool isStatic = true,
      }) => report(
        symbols: [
          symbol(
            storeId,
            methods: [
              load,
              {...instance, 'static': isStatic},
            ],
          ),
        ],
        roles: [binding],
      );
      save('healthy', capture(baseline, isStatic: false));
      save('changed', capture(incompatible));
      expect(snapshots.diff('healthy', 'changed')['affected_roles'], ['store']);
      final reordered = {
        ...baseline,
        'required_methods': ['save', 'load'],
      };
      save('reordered', capture(reordered, isStatic: false));
      expect(
        (snapshots.diff('healthy', 'reordered')['roles'] as Map)['changed'],
        isEmpty,
      );

      for (final forged in [
        baseline,
        {...incompatible, 'symbol': 'Another'},
        {...incompatible, 'contract_id': storeId},
        {
          ...incompatible,
          'missing_methods': [42],
        },
        {
          ...incompatible,
          'missing_methods': ['load'],
        },
        {
          ...incompatible,
          'required_methods': ['load', 'load'],
        },
        {...incompatible}..remove('required_methods'),
        {...incompatible}..remove('missing_methods'),
      ]) {
        expect(
          () => snapshots.create('invalid', capture(forged)),
          throwsFormatException,
        );
      }
    },
  );

  test(
    'replays return and argument requirements against snapshot evidence',
    () {
      const argument = {'type': 'String', 'named': false, 'required': true};
      const requirement = {
        'name': 'load',
        'return_type': 'int',
        'parameters': [argument],
      };
      final expected = {
        ...role('store', storeId),
        'required_methods': [requirement],
      };
      final drifted = {
        ...expected,
        'status': 'incompatible',
        'signature_mismatches': ['load'],
      }..remove('contract_id');
      Map<String, Object?> capture(Map<String, Object?> row, String type) =>
          report(
            symbols: [
              symbol(
                storeId,
                methods: [
                  {
                    ...method(
                      'load',
                      result: 'int',
                      parameters: [
                        {...argument, 'name': 'input', 'type': type},
                      ],
                    ),
                    'static': false,
                  },
                ],
              ),
            ],
            roles: [row],
          );
      save('exact', capture(expected, 'String'));
      save('drift', capture(drifted, 'String?'));
      expect(snapshots.diff('exact', 'drift')['affected_roles'], ['store']);
      for (final invalid in [
        capture(expected, 'String?'),
        capture(drifted, 'String'),
        capture({
          ...drifted,
          'signature_mismatches': ['other'],
        }, 'String?'),
        capture({...drifted}..remove('signature_mismatches'), 'String?'),
      ]) {
        expect(
          () => snapshots.create('forged', invalid),
          throwsFormatException,
        );
      }
    },
  );

  test('tracks captured binding edits and distinguishes unknown history from empty maps', () {
    Map<String, Object?> capture(Map bindings, {bool partial = false}) => {
      ...report(
        findings: [
          if (partial) {'source': 'lib/missing', 'status': 'missing_root'},
        ],
      ),
      'generator_role_bindings': bindings,
    };
    const original = {
      'model': {'role': 'store', 'select': 'symbol'},
    };
    const changed = {
      'model': {'role': 'store', 'select': 'import_uri'},
    };
    const same = {
      'client': {'role': 'service', 'select': 'symbol'},
    };
    final first = capture({
      'zeta': original,
      'unchanged': same,
      'card': original,
    });
    final last = capture({
      'card': changed,
      'alpha': original,
      'unchanged': same,
    });
    save('first', first);
    save('last', last);
    save('empty', capture({}));
    save('legacy', report());
    save('partial', capture({}, partial: true));
    Map impact(String a, String b) =>
        snapshots.diff(a, b)['generator_impact'] as Map;
    expect(impact('first', 'last')['affected_generators'], [
      'alpha',
      'card',
      'zeta',
    ]);
    expect(impact('last', 'first')['affected_generators'], [
      'alpha',
      'card',
      'zeta',
    ]);
    expect(impact('first', 'first')['affected_generators'], isEmpty);
    expect(impact('first', 'empty')['affected_generators'], [
      'card',
      'unchanged',
      'zeta',
    ]);
    expect(impact('empty', 'empty')['status'], 'available');
    expect(impact('first', 'partial')['status'], 'partial');
    expect(impact('legacy', 'legacy')['status'], 'unavailable');
    final older = impact('legacy', 'first');
    expect(older['status'], 'partial');
    expect(older['before_captured'], isFalse);
    expect(older['after_captured'], isTrue);
    expect(older['affected_generators'], isEmpty);
  });

  test(
    'rejects malformed binding evidence during creation and later reads',
    () {
      for (final invalid in [
        null,
        [],
        {'bad-name': {}},
        {
          'card': {
            'value': {'role': 'store', 'select': 'path'},
          },
        },
        {
          'card': {
            'value': {'role': 'store', 'select': 'symbol', 'extra': true},
          },
        },
        {
          'card': {
            'value': {'role': 'private\ninput', 'select': 'symbol'},
          },
        },
      ]) {
        expect(
          () => snapshots.create('bad', {
            ...report(),
            'generator_role_bindings': invalid,
          }),
          throwsFormatException,
        );
      }
      final file = save('original', report());
      final document = jsonDecode(file.readAsStringSync());
      document['report']['generator_role_bindings'] = {'card': 42};
      file.writeAsStringSync(jsonEncode(document));
      expect(
        () => snapshots.diff('original', 'original'),
        throwsFormatException,
      );
    },
  );

  group('API widget impact', () {
    const original = {
      'list': {'retry': 'private_action', 'error': 'private_notice'},
      'form': {'error': 'private_notice', 'submit': 'private_button'},
    };

    void check(
      String before,
      String after,
      List<String> slots, {
      String status = 'available',
      bool beforeCaptured = true,
      bool afterCaptured = true,
    }) {
      expect(snapshots.diff(before, after)['api_widget_impact'], {
        'status': status,
        'before_captured': beforeCaptured,
        'after_captured': afterCaptured,
        'affected_slots': slots,
        'scope': 'declared_api_widget_roles',
      });
    }

    test('compares added, removed and remapped slots in either direction', () {
      save('first', {...report(), 'api_widget_roles': original});
      save('last', {
        ...report(),
        'api_widget_roles': {
          'form': {'submit': 'private_button', 'error': 'private_other'},
          'list': {'error': 'private_notice', 'loading': 'private_spinner'},
        },
      });
      const changed = ['form.error', 'list.loading', 'list.retry'];
      check('first', 'last', changed);
      check('last', 'first', changed);
      check('first', 'first', []);
      expect(
        jsonEncode(snapshots.diff('first', 'last')),
        isNot(contains('private_')),
      );
    });

    test('propagates signature drift only to direct consumers with or without a graph', () {
      Map<String, Object?> capture(String result) => {
        ...report(
          symbols: [
            symbol(storeId, methods: [method('render', result: result)]),
            symbol(addedId),
          ],
          roles: [
            role('private_notice', storeId),
            role('private_button', addedId),
          ],
        ),
        'api_widget_roles': original,
        'library_units': [
          unit('package:demo/src/store.dart', 'lib/src/store.dart'),
        ],
      };
      save('before', capture('String'), includeGraph: true);
      save('after', capture('String?'), includeGraph: true);
      write(
        'devkit.yaml',
        'api_widget_roles: {list: {empty: private_notice}}\n',
      );
      const changed = ['form.error', 'list.error'];
      check('before', 'after', changed);
      final diff = snapshots.diff('before', 'after');
      expect(diff['affected_roles'], ['private_notice']);
      final graphDiff = snapshots.diff('before', 'after', includeGraph: true);
      expect(graphDiff['api_widget_impact'], diff['api_widget_impact']);
      save('legacy', capture('String')..remove('api_widget_roles'));
      check(
        'legacy',
        'after',
        changed,
        status: 'partial',
        beforeCaptured: false,
      );
      check(
        'after',
        'legacy',
        changed,
        status: 'partial',
        afterCaptured: false,
      );
    });

    test(
      'distinguishes missing history, captured empty defaults and findings',
      () {
        save('legacy', report());
        save('empty', {...report(), 'api_widget_roles': {}});
        save('first', {...report(), 'api_widget_roles': original});
        save('partial', {
          ...report(
            findings: [
              {'source': 'lib/missing', 'status': 'missing_root'},
            ],
          ),
          'api_widget_roles': {},
        });
        const all = ['form.error', 'form.submit', 'list.error', 'list.retry'];
        check('empty', 'empty', []);
        check('first', 'empty', all);
        check('partial', 'first', all, status: 'partial');
        check('first', 'partial', all, status: 'partial');
        check('legacy', 'first', [], status: 'partial', beforeCaptured: false);
        check('first', 'legacy', [], status: 'partial', afterCaptured: false);
        check(
          'legacy',
          'legacy',
          [],
          status: 'unavailable',
          beforeCaptured: false,
          afterCaptured: false,
        );
      },
    );

    test(
      'rejects malformed captures and altered records without exposing values',
      () {
        final file = save('original', {
          ...report(),
          'api_widget_roles': original,
        });
        final document = jsonDecode(file.readAsStringSync());
        final marker = 'ghp_${'x' * 36}';
        final invalid = throwsA(
          isA<FormatException>().having(
            (e) => e.toString(),
            'diagnostic',
            allOf(isNot(contains(marker)), isNot(contains('private_'))),
          ),
        );
        for (final value in <Object?>[
          null,
          [],
          {'private_kind': {}},
          {'list': null},
          {
            'form': {'retry': 'private_action'},
          },
          {
            'list': {'private_slot': 'private_action'},
          },
          for (final name in [
            null,
            42,
            '',
            ' private_action',
            'private_\ninput',
            marker,
          ])
            {
              'list': {'retry': name},
            },
        ]) {
          expect(
            () => snapshots.create('bad', {
              ...report(),
              'api_widget_roles': value,
            }),
            invalid,
          );
          document['report']['api_widget_roles'] = value;
          file.writeAsStringSync(jsonEncode(document));
          expect(() => snapshots.diff('original', 'original'), invalid);
        }
      },
    );
  });

  test('replays top-level variable type and kind evidence', () {
    const id = 'package:demo/src/store.dart#queue';
    final exact = {
      ...role('queue', id),
      'required_variable_type': 'List<String>',
    };
    final mismatch = {
      ...exact,
      'status': 'incompatible',
      'variable_type_mismatch': true,
    }..remove('contract_id');
    Map<String, Object?> capture(
      Map<String, Object?> row,
      String type, {
      String kind = 'top_level_variable',
    }) => report(
      symbols: [
        {...symbol(id), 'kind': kind, 'type': type},
      ],
      roles: [row],
    );
    save('exact', capture(exact, 'List<String>'));
    save('drift', capture(mismatch, 'List<String?>'));
    expect(snapshots.diff('exact', 'drift')['affected_roles'], ['queue']);
    for (final forged in [
      capture(exact, 'List<int>'),
      capture(exact, 'List<String>', kind: 'getter'),
      capture(mismatch, 'List<String>'),
      capture({...mismatch, 'variable_type_mismatch': false}, 'List<int>'),
      capture({...mismatch}..remove('required_variable_type'), 'List<int>'),
      capture({
        ...exact,
        'required_methods': ['add'],
      }, 'List<String>'),
    ]) {
      expect(() => snapshots.create('forged', forged), throwsFormatException);
    }
  });

  test('replays required static fields against recorded names and types', () {
    const required = {'zones': 'List<String>', 'count': 'int'};
    final exact = {
      ...role('store', storeId),
      'required_static_fields': required,
    };
    final incompatible = {...exact, 'status': 'incompatible'}
      ..remove('contract_id');
    final missing = {
      ...incompatible,
      'missing_static_fields': ['count', 'zones'],
    };
    final drift = {
      ...incompatible,
      'static_field_mismatches': ['count', 'zones'],
    };
    Map<String, Object?> capture(
      Map<String, Object?> row,
      Map<String, String> types, {
      bool isStatic = true,
    }) => report(
      symbols: [
        symbol(
          storeId,
          fields: [
            for (final field in types.entries)
              {
                'name': field.key,
                'kind': 'field',
                'static': isStatic,
                'type': field.value,
              },
          ],
        ),
      ],
      roles: [row],
    );
    const instance = {'zones': 'List<String>'};
    const changed = {'zones': 'List<String?>', 'count': 'int?'};
    save('exact', capture(exact, required));
    save('missing', capture(missing, instance, isStatic: false));
    save('drift', capture(drift, changed));
    for (final id in ['missing', 'drift']) {
      expect(snapshots.diff('exact', id)['affected_roles'], ['store']);
    }
    for (final forged in [
      capture(exact, changed),
      capture(exact, required, isStatic: false),
      capture(missing, required),
      capture(drift, {}),
      capture({...drift, 'contract_id': storeId}, changed),
      capture(incompatible, changed),
      capture(incompatible, {}),
      capture({...exact, 'missing_static_fields': []}, required),
      capture({...exact, 'static_field_mismatches': []}, required),
      capture({...missing}..remove('required_static_fields'), {}),
      capture({
        ...drift,
        'static_field_mismatches': ['zones'],
      }, changed),
      capture({
        ...missing,
        'missing_static_fields': ['other'],
      }, {}),
    ]) {
      expect(() => snapshots.create('forged', forged), throwsFormatException);
    }
  });

  test('records public import ambiguity and validates selected exports', () {
    const imports = ['package:demo/demo.dart', 'package:demo/other.dart'];
    final legacy = role('store', storeId);
    final ambiguous = {
      ...legacy,
      'status': 'ambiguous_import',
      'import_candidates': imports,
    }..remove('contract_id');
    Map<String, Object?> capture(Map<String, Object?> row) => report(
      symbols: [symbol(storeId, imports: imports)],
      roles: [row],
    );
    final selected = {
      ...legacy,
      'import_candidates': imports,
      'selected_import': imports.first,
    };
    save('legacy', capture(legacy));
    save('ambiguous', capture(ambiguous));
    save('selected', capture(selected));
    save('another', capture({...selected, 'selected_import': imports.last}));
    expect(snapshots.diff('legacy', 'ambiguous')['affected_roles'], ['store']);
    expect(snapshots.diff('ambiguous', 'selected')['affected_roles'], [
      'store',
    ]);
    expect(snapshots.diff('selected', 'another')['affected_roles'], ['store']);
    for (final malformed in [
      {...selected, 'selected_import': 'package:external/other.dart'},
      {...selected}..remove('selected_import'),
      {...ambiguous}..remove('import_candidates'),
      {...ambiguous, 'contract_id': storeId},
      {
        ...ambiguous,
        'import_candidates': [imports.first, imports.first],
      },
      {...ambiguous, 'selected_import': imports.first},
    ]) {
      expect(
        () => snapshots.create('bad', capture(malformed)),
        throwsFormatException,
      );
    }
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
      for (final (before, after, beforeRoots, afterRoots) in [
        ('legacy', 'current', null, ['lib/src']),
        ('current', 'legacy', ['lib/src'], null),
        ('legacy', 'legacy', null, null),
      ]) {
        final enriched = snapshots.diff(before, after, includeGraph: true);
        final graphDiff = enriched.remove('graph') as Map;
        expect(enriched, snapshots.diff(before, after));
        expect(graphDiff, {
          'status': 'unavailable',
          'before_roots': beforeRoots,
          'after_roots': afterRoots,
          'conditional_directives': {
            'status': 'unavailable',
            'before_evidence': 'unavailable',
            'after_evidence': 'unavailable',
            'limitations': isNotEmpty,
          },
          'limitations': isNotEmpty,
        });
      }
    },
  );

  test('compares captured nodes, source membership, imports, and exports', () {
    const reader = 'package:demo/src/reader.dart';
    const stable = 'package:demo/src/stable.dart';
    const addedA = 'package:demo/src/added_a.dart';
    const addedZ = 'package:demo/src/added_z.dart';
    const removedA = 'package:demo/src/removed_a.dart';
    const removedZ = 'package:demo/src/removed_z.dart';
    const outsideOld = 'package:vendor/old.dart';
    const outsideNew = 'package:vendor/new.dart';

    final before = save('before', {
      ...report(symbols: [symbol(storeId)], roots: ['lib/src', 'lib/api']),
      'library_units': [
        unit(removedZ, 'lib/src/removed_z.dart'),
        unit(reader, 'lib/src/reader_old_z.dart'),
        unit(
          reader,
          'lib/src/reader.dart',
          imports: [stable, removedA, outsideOld, addedZ],
          exports: [stable, removedZ, outsideOld, addedA],
        ),
        unit(removedA, 'lib/src/removed_a.dart'),
        unit(reader, 'lib/src/reader_old_a.dart'),
        unit(
          stable,
          'lib/src/stable.dart',
          imports: [removedZ],
          exports: [removedA],
        ),
      ],
    }, includeGraph: true);
    final after = save('after', {
      ...report(symbols: [symbol(addedId)], roots: ['lib/api', 'lib/src']),
      'library_units': [
        unit(reader, 'lib/src/reader_new_z.dart'),
        unit(addedZ, 'lib/src/added_z.dart'),
        unit(
          stable,
          'lib/src/stable.dart',
          imports: [addedA],
          exports: [addedZ],
        ),
        unit(addedA, 'lib/src/added_a.dart'),
        unit(
          reader,
          'lib/src/reader.dart',
          imports: [outsideNew, addedZ, removedA, stable],
          exports: [outsideNew, addedA, removedZ, stable],
        ),
        unit(reader, 'lib/src/reader_new_a.dart'),
      ],
    }, includeGraph: true);
    final beforeBytes = before.readAsBytesSync();
    final afterBytes = after.readAsBytesSync();
    final contractDiff = snapshots.diff('before', 'after');
    expect(contractDiff, isNot(contains('graph')));
    expect(contractDiff['before'], {
      'id': 'before',
      'sha256': sha256.convert(beforeBytes).toString(),
    });
    expect(contractDiff['after'], {
      'id': 'after',
      'sha256': sha256.convert(afterBytes).toString(),
    });

    final enriched = snapshots.diff('before', 'after', includeGraph: true);
    final graph = enriched.remove('graph') as Map;
    expect(enriched, contractDiff);
    expect(graph['status'], 'available');
    expect(graph['before_roots'], ['lib/api', 'lib/src']);
    expect(graph['after_roots'], ['lib/api', 'lib/src']);
    expect(graph['limitations'], isNotEmpty);
    expect(graph['nodes'], {
      'added': [
        {
          'id': addedA,
          'sources': ['lib/src/added_a.dart'],
        },
        {
          'id': addedZ,
          'sources': ['lib/src/added_z.dart'],
        },
      ],
      'removed': [
        {
          'id': removedA,
          'sources': ['lib/src/removed_a.dart'],
        },
        {
          'id': removedZ,
          'sources': ['lib/src/removed_z.dart'],
        },
      ],
      'changed': [
        {
          'id': reader,
          'added_sources': [
            'lib/src/reader_new_a.dart',
            'lib/src/reader_new_z.dart',
          ],
          'removed_sources': [
            'lib/src/reader_old_a.dart',
            'lib/src/reader_old_z.dart',
          ],
        },
      ],
    });
    expect(graph['edges'], {
      'added': [
        {'from': reader, 'to': addedZ},
        {'from': stable, 'to': addedA},
      ],
      'removed': [
        {'from': reader, 'to': removedA},
        {'from': stable, 'to': removedZ},
      ],
    });
    expect(graph['export_edges'], {
      'added': [
        {'from': reader, 'to': addedA},
        {'from': stable, 'to': addedZ},
      ],
      'removed': [
        {'from': reader, 'to': removedZ},
        {'from': stable, 'to': removedA},
      ],
    });
    expect(graph['outside_scope'], {
      'added': [
        {'from': reader, 'to': removedA},
        {'from': reader, 'to': outsideNew},
      ],
      'removed': [
        {'from': reader, 'to': addedZ},
        {'from': reader, 'to': outsideOld},
      ],
    });
    expect(graph['outside_scope_exports'], {
      'added': [
        {'from': reader, 'to': removedZ},
        {'from': reader, 'to': outsideNew},
      ],
      'removed': [
        {'from': reader, 'to': addedA},
        {'from': reader, 'to': outsideOld},
      ],
    });
    expect(before.readAsBytesSync(), beforeBytes);
    expect(after.readAsBytesSync(), afterBytes);
  });

  test('retains observed graph deltas across findings and scope gaps', () {
    const library = 'package:demo/src/store.dart';
    const source = 'lib/src/store.dart';
    const marker = 'unshared_graph_finding';
    save('complete', {...report(), 'library_units': []}, includeGraph: true);
    save('with_findings', {
      ...report(
        findings: [
          {'source': '/private/$marker.dart', 'status': 'analysis_errors'},
        ],
      ),
      'library_units': [unit(library, source)],
    }, includeGraph: true);
    save('broader', {
      ...report(roots: ['lib']),
      'library_units': [unit(library, source)],
    }, includeGraph: true);
    save('empty', {
      ...report(roots: []),
      'library_units': [],
    }, includeGraph: true);

    for (final (after, roots, findings) in [
      ('with_findings', ['lib/src'], 1),
      ('broader', ['lib'], 0),
    ]) {
      final diff = snapshots.diff('complete', after, includeGraph: true);
      expect(diff['finding_counts'], {'before': 0, 'after': findings});
      expect(diff.toString(), isNot(contains(marker)));
      final graph = diff['graph'] as Map;
      expect(graph['status'], 'partial');
      expect(graph['before_roots'], ['lib/src']);
      expect(graph['after_roots'], roots);
      expect(graph['limitations'], isNotEmpty);
      expect(graph['nodes'], {
        'added': [
          {
            'id': library,
            'sources': [source],
          },
        ],
        'removed': [],
        'changed': [],
      });
    }

    final empty =
        snapshots.diff('empty', 'empty', includeGraph: true)['graph'] as Map;
    expect(empty['status'], 'partial');
    expect(empty['before_roots'], isEmpty);
    expect(empty['after_roots'], isEmpty);
    expect(empty['nodes'], {'added': [], 'removed': [], 'changed': []});
  });

  test(
    'compares conditional shapes with ordered alternatives and multiplicity',
    () {
      const alternatives = [
        {
          'condition': 'dart.library.io',
          'target': 'dart:collection',
          'has_comparison': false,
        },
        {
          'condition': 'devkit.fixture.option',
          'target': 'dart:convert',
          'has_comparison': true,
        },
      ];
      final changedOrder = declaration(12, alternatives: alternatives);
      final newOrder = declaration(
        19,
        alternatives: alternatives.reversed.toList(),
      );
      final moved = declaration(31, kind: 'export');
      final early = declaration(7);
      final late = declaration(40);
      final removed = declaration(2, defaultTarget: 'dart:math');
      final added = declaration(8, source: 'lib/src/other.dart');
      final beforeKind = declaration(44, defaultTarget: 'dart:isolate');
      final afterKind = {...beforeKind, 'kind': 'export'};
      final firstAlternative = alternatives.first;
      final beforeComparison = declaration(
        21,
        alternatives: [
          {...firstAlternative, 'target': 'dart:convert'},
        ],
      );
      final afterComparison = declaration(
        24,
        alternatives: [
          {
            ...firstAlternative,
            'target': 'dart:convert',
            'has_comparison': true,
          },
        ],
      );
      final graphReport = {
        ...report(),
        'library_units': [
          unit('package:demo/src/store.dart', 'lib/src/store.dart'),
          unit('package:demo/src/other.dart', 'lib/src/other.dart'),
        ],
      };
      save('before', {
        ...graphReport,
        'conditional_directives': [
          late,
          moved,
          changedOrder,
          early,
          removed,
          beforeComparison,
          beforeKind,
        ],
      }, includeGraph: true);
      save('after', {
        ...graphReport,
        'conditional_directives': [
          newOrder,
          afterComparison,
          {...early, 'line': 51},
          {...moved, 'line': 43},
          added,
          afterKind,
        ],
      }, includeGraph: true);

      final graph =
          snapshots.diff('before', 'after', includeGraph: true)['graph'] as Map;
      expect(graph['status'], 'available');
      expect(graph['edges'], {'added': [], 'removed': []});
      expectDeclarations(graph, {
        'status': 'available',
        'before_evidence': 'captured',
        'after_evidence': 'captured',
        'added': [added, newOrder, afterComparison, afterKind],
        'removed': [removed, changedOrder, beforeComparison, late, beforeKind],
      });

      final reverse =
          snapshots.diff('after', 'before', includeGraph: true)['graph'] as Map;
      final reverseDeclarations = reverse['conditional_directives'] as Map;
      expect(reverseDeclarations['added'], [
        removed,
        changedOrder,
        beforeComparison,
        late,
        beforeKind,
      ]);
      expect(reverseDeclarations['removed'], [
        added,
        newOrder,
        afterComparison,
        afterKind,
      ]);
      expect(snapshots.diff('before', 'after'), isNot(contains('graph')));
    },
  );

  test('reports conditional evidence gaps without dropping observed partial deltas', () {
    final row = declaration(4);
    final units = [unit('package:demo/src/store.dart', 'lib/src/store.dart')];
    save('empty', {
      ...report(),
      'library_units': units,
      'conditional_directives': [],
    }, includeGraph: true);
    save('findings', {
      ...report(
        findings: [
          {'source': 'lib/src/unresolved.dart', 'status': 'analysis_errors'},
        ],
      ),
      'library_units': units,
      'conditional_directives': [row],
    }, includeGraph: true);
    save('broader', {
      ...report(roots: ['lib']),
      'library_units': units,
      'conditional_directives': [row],
    }, includeGraph: true);
    save('legacy', {...report(), 'library_units': units}, includeGraph: true);
    save('contracts', report());

    Map graph(String before, String after) =>
        snapshots.diff(before, after, includeGraph: true)['graph'] as Map;

    expectDeclarations(graph('empty', 'empty'), {
      'status': 'available',
      'before_evidence': 'captured',
      'after_evidence': 'captured',
      'added': [],
      'removed': [],
    });
    for (final id in ['findings', 'broader']) {
      final partial = graph('empty', id);
      expect(partial['status'], 'partial');
      expectDeclarations(partial, {
        'status': 'partial',
        'before_evidence': 'captured',
        'after_evidence': 'captured',
        'added': [row],
        'removed': [],
      });
    }

    for (final (before, after, graphStatus, beforeEvidence, afterEvidence) in [
      ('legacy', 'empty', 'available', 'unavailable', 'captured'),
      ('empty', 'legacy', 'available', 'captured', 'unavailable'),
      ('legacy', 'legacy', 'available', 'unavailable', 'unavailable'),
      ('contracts', 'empty', 'unavailable', 'unavailable', 'captured'),
    ]) {
      final legacy = graph(before, after);
      expect(legacy['status'], graphStatus);
      expectDeclarations(legacy, {
        'status': 'unavailable',
        'before_evidence': beforeEvidence,
        'after_evidence': afterEvidence,
      });
    }
  });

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
