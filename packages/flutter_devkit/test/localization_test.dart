import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/localization.dart';
import 'package:flutter_devkit/src/project.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;
  late LocalizationService localization;

  File write(String relative, String data) {
    final file = File(p.joinAll([root.path, ...relative.split('/')]));
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(data);
    return file;
  }

  void catalog(String path, Map<String, Object?> data) {
    write(path, jsonEncode(data));
  }

  List<Map<String, Object?>> targets(Map<String, Object?> result) =>
      result['targets']! as List<Map<String, Object?>>;

  setUp(() {
    root = Directory.systemTemp.createTempSync('devkit ARB fixture ');
    localization = LocalizationService(Project.find(path: root.path));
  });

  tearDown(() => root.deleteSync(recursive: true));

  test('reports coverage for each catalog without exposing message values', () {
    const source = {
      '@@locale': 'en',
      'welcome': 'Welcome',
      'save': 'Save',
      'month': 'January',
      'brand': 'Example Brand',
    };
    const french = {
      '@@locale': 'fr',
      'welcome': 'Bienvenue',
      'month': '   ',
      'brand': 'Example Brand',
      'legacy': 'Legacy value',
    };
    catalog('l10n/app_en.arb', source);
    catalog('l10n/app_fr.arb', french);
    catalog('l10n/app_es.arb', {
      '@@locale': 'es',
      'welcome': 'Bienvenido',
      'save': 'Guardar',
      'month': 'Enero',
      'brand': 'Nombre',
    });

    final result = localization.audit('l10n/app_en.arb', [
      'l10n/app_fr.arb',
      'l10n/app_es.arb',
    ]);
    expect(result['status'], 'failed');
    expect(result['counts'], {'targets': 2, 'errors': 1, 'warnings': 3});
    expect(result['source'], {
      'path': 'l10n/app_en.arb',
      'locale': 'en',
      'message_count': 4,
    });
    final broken = targets(result).first;
    expect(broken['status'], 'failed');
    expect(broken['counts'], {
      'messages': 4,
      'present': 3,
      'missing': 1,
      'untranslated_candidates': 2,
      'obsolete_candidates': 1,
      'placeholder_metadata_checked': 0,
      'placeholder_metadata_unchecked': 0,
      'placeholder_metadata_mismatches': 0,
    });
    final findings = broken['findings']! as List<Map<String, Object?>>;
    expect(findings, [
      {
        'kind': 'untranslated_candidate',
        'key': 'brand',
        'severity': 'warning',
        'status': 'review_required',
        'reason': 'identical_to_source',
      },
      {
        'kind': 'untranslated_candidate',
        'key': 'month',
        'severity': 'warning',
        'status': 'review_required',
        'reason': 'blank',
      },
      {
        'kind': 'missing_translation',
        'key': 'save',
        'severity': 'error',
        'status': 'failed',
      },
      {
        'kind': 'obsolete_key_candidate',
        'key': 'legacy',
        'severity': 'warning',
        'status': 'review_required',
      },
    ]);
    expect(targets(result).last['status'], 'passed');
    final encoded = jsonEncode(result);
    expect(encoded, isNot(contains('Example Brand')));
    expect(encoded, isNot(contains('Legacy value')));
    expect(
      File(p.join(root.path, 'l10n', 'app_fr.arb')).readAsStringSync(),
      jsonEncode(french),
    );
  });

  test('compares declared placeholder names, types and formats', () {
    catalog('source.arb', {
      'summary': 'From {start} to {end}, {total}',
      '@summary': {
        'description': 'Source metadata',
        'placeholders': {
          'start': {},
          'end': {},
          'total': {'type': 'double', 'format': 'currency'},
        },
      },
    });
    catalog('target.arb', {
      'summary': 'De {start} à {alternate}, {total}',
      '@summary': {
        'description': 'Translated metadata',
        'placeholders': {
          'start': {},
          'alternate': {},
          'total': {'type': 'int', 'format': 'decimalPattern'},
        },
      },
    });

    final result = localization.audit('source.arb', ['target.arb']);
    final target = targets(result).single;
    expect(target['locale'], isNull);
    expect(
      target['counts'],
      containsPair('placeholder_metadata_mismatches', 1),
    );
    expect(target['counts'], containsPair('placeholder_metadata_checked', 1));
    expect(target['findings'], [
      {
        'kind': 'placeholder_metadata_mismatch',
        'key': 'summary',
        'severity': 'error',
        'status': 'failed',
        'missing_placeholders': ['end'],
        'extra_placeholders': ['alternate'],
        'attribute_mismatches': [
          {'placeholder': 'total', 'attribute': 'type'},
          {'placeholder': 'total', 'attribute': 'format'},
        ],
      },
    ]);
  });

  test(
    'allows absent translated metadata and records unchecked declarations',
    () {
      catalog('source.arb', {
        'summary': 'Total {total}',
        '@summary': {
          'placeholders': {
            'total': {'type': 'double', 'example': '1.25'},
          },
        },
      });
      catalog('target.arb', {'summary': 'Suma {total}'});

      final result = localization.audit('source.arb', ['target.arb']);
      final target = targets(result).single;
      expect(result['status'], 'passed');
      expect(target['findings'], isEmpty);
      expect(target['counts'], containsPair('placeholder_metadata_checked', 0));
      expect(
        target['counts'],
        containsPair('placeholder_metadata_unchecked', 1),
      );
      expect(result['limitations'], contains(contains('ICU')));
    },
  );

  test('returns review_required when only untranslated candidates remain', () {
    catalog('source.arb', {'product': 'DevKit'});
    catalog('target.arb', {'product': 'DevKit'});

    final result = localization.audit('source.arb', ['target.arb']);
    expect(result['status'], 'review_required');
    expect(result['counts'], {'targets': 1, 'errors': 0, 'warnings': 1});
  });

  test(
    'rejects duplicate JSON object keys including decoded and nested keys',
    () {
      catalog('source.arb', {'title': 'Title'});
      for (final input in [
        '{"title":"Título","title":"Título"}',
        r'{"title":"Título","titl\u0065":"Otro"}',
        '{"title":"Título","@title":{"placeholders":{"name":{},"name":{}}}}',
        '{"title":"Título","@title":{"examples":[{"a":1,"a":2}]}}',
      ]) {
        write('target.arb', input);
        expect(
          () => localization.audit('source.arb', ['target.arb']),
          throwsA(
            isA<FormatException>().having(
              (error) => error.message,
              'message',
              contains('Duplicate JSON'),
            ),
          ),
          reason: input,
        );
      }
    },
  );

  test('rejects malformed or incompatible catalog structures', () {
    catalog('source.arb', {'title': 'Title'});
    for (final input in [
      '',
      'title: Título',
      '{"title":"Título",}',
      '{"title":"Título",//comment\n"subtitle":"A"}',
      '[{"title":"Título"}]',
      '{"@@locale":12,"title":"Título"}',
      '{"title":false}',
      '{"not a key":"Título"}',
      '{"@title":{},"subtitle":"A"}',
      '{"title":"Título","@title":null}',
      '{"title":"Título","@title":{"placeholders":[]}}',
      '{"title":"Título","@title":{"placeholders":{"name":"String"}}}',
      '{"title":"Título","@title":{"placeholders":{"name":{"type":true}}}}',
    ]) {
      write('target.arb', input);
      expect(
        () => localization.audit('source.arb', ['target.arb']),
        throwsA(isA<FormatException>()),
        reason: input,
      );
    }

    write('target.arb', '').writeAsBytesSync([0xff, 0xff]);
    expect(
      () => localization.audit('source.arb', ['target.arb']),
      throwsA(isA<FormatException>()),
    );

    catalog('source.arb', {'@@locale': 'en'});
    catalog('target.arb', {'title': 'Título'});
    expect(
      () => localization.audit('source.arb', ['target.arb']),
      throwsA(isA<FormatException>()),
    );
  });

  test(
    'rejects paths outside the project, duplicate inputs and directories',
    () {
      catalog('source.arb', {'title': 'Title'});
      catalog('target.arb', {'title': 'Título'});
      Directory(p.join(root.path, 'directory.arb')).createSync();

      for (final inputs in [
        <String>[],
        ['../target.arb'],
        ['source.arb'],
        ['target.arb', 'TARGET.arb'],
        ['target.json'],
        ['directory.arb'],
        ['missing.arb'],
      ]) {
        expect(
          () => localization.audit('source.arb', inputs),
          throwsA(isA<FormatException>()),
          reason: inputs.toString(),
        );
      }
    },
  );

  test(
    'rejects symlinked catalogs and parent directories',
    () {
      catalog('source.arb', {'title': 'Title'});
      final target = write('real/target.arb', '{"title":"Título"}');
      Link(p.join(root.path, 'link.arb')).createSync(target.path);
      Link(p.join(root.path, 'linked')).createSync(target.parent.path);
      for (final input in ['link.arb', 'linked/target.arb']) {
        expect(
          () => localization.audit('source.arb', [input]),
          throwsA(isA<FormatException>()),
        );
      }
    },
    skip: Platform.isWindows
        ? 'Windows link creation needs a developer-mode or privileged runner.'
        : false,
  );
}
