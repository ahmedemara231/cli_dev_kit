import 'dart:io';

import 'package:flutter_devkit/src/contracts.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

const _fixture = r'''
openapi: '3.1.0'
info:
  title: Independent inventory
  version: '1'
paths:
  /items:
    get:
      operationId: listItems
      x-devkit-presentation:
        titleField: label
        subtitleField: count
      responses:
        '200':
          content:
            application/json:
              schema:
                type: array
                items:
                  $ref: '#/components/schemas/Item'
        '401':
          description: Unauthorized
    post:
      operationId: addItem
      requestBody:
        $ref: '#/components/requestBodies/AddItem'
      responses:
        '201':
          description: Created
components:
  schemas:
    Item:
      type: object
      required: [label]
      properties:
        label:
          type: string
        count:
          type: integer
        access_token:
          type: string
    Request:
      type: object
      required: ['item$label', count]
      properties:
        'item$label':
          type: string
          minLength: 1
          maxLength: 20
          default: 'special "$label"'
        count:
          type: integer
          minimum: 1
          maximum: 4
        cost:
          type: number
          minimum: 0
        active:
          type: boolean
          default: false
        category:
          type: string
          enum: [standard, 'daily $offer']
          default: standard
  requestBodies:
    AddItem:
      content:
        application/json:
          schema:
            $ref: '#/components/schemas/Request'
''';

ContractService _contract([String document = _fixture]) {
  final yaml = loadYaml(document) as Map;
  return ContractService(yaml.cast<String, dynamic>());
}

Matcher _formatError(String message) => isA<FormatException>().having(
  (error) => error.message,
  'message',
  contains(message),
);

void main() {
  test('indexes methods and statuses without including payload fields', () {
    expect(_contract().operations(), [
      {
        'id': 'listItems',
        'method': 'GET',
        'path': '/items',
        'requestBody': false,
        'responses': ['200', '401'],
      },
      {
        'id': 'addItem',
        'method': 'POST',
        'path': '/items',
        'requestBody': true,
        'responses': ['201'],
      },
    ]);
  });

  test('renders only selected list fields and typed application callback', () {
    final files = _contract().render('listItems', 'item', kind: 'list');
    expect(files.keys.single, 'lib/devkit_generated/item_list.dart');
    final source = files.values.single;
    expect(source, contains('_field<String>(data, "label", required: true)'));
    expect(source, contains('_field<int>(data, "count", required: false)'));
    expect(source, isNot(contains('access_token')));
    expect(source, contains('Future<List<ItemListRow>> Function() loadItems'));
    for (final state in [
      'Loading items',
      'Could not load items.',
      'No items.',
    ]) {
      expect(source, contains(state));
    }
  });

  test('uses the optional separately packaged Material import', () {
    final files = _contract().render(
      'listItems',
      'item',
      kind: 'list',
      useMaterialUi: true,
    );
    expect(
      files.values.single,
      startsWith("import 'package:material_ui/material_ui.dart';"),
    );
  });

  test('requires explicit field selection and blocks known private fields', () {
    expect(
      () =>
          _contract(_fixture.replaceAll('x-devkit-presentation', 'x-unused'))
              .render('listItems', 'item', kind: 'list'),
      throwsA(_formatError('x-devkit-presentation')),
    );
    expect(
      () => _contract(
        _fixture.replaceAll(
          'subtitleField: count',
          'subtitleField: access_token',
        ),
      ).render('listItems', 'item', kind: 'list'),
      throwsA(_formatError('Sensitive property')),
    );
    expect(
      () => _contract(
        _fixture.replaceAll('subtitleField: count', 'subtitleField: missing'),
      ).render('listItems', 'item', kind: 'list'),
      throwsA(_formatError('selected property missing')),
    );
  });

  test('form keeps contract defaults, bounds and accepted JSON types', () {
    final files = _contract().render('addItem', 'edit_item', kind: 'form');
    expect(files.keys.single, 'lib/devkit_generated/edit_item_form.dart');
    final source = files.values.single;
    expect(
      source,
      contains('Future<void> Function(Map<String, Object?> body)'),
    );
    expect(source, contains(r'"item\$label", _Kind.text, required: true'));
    expect(source, contains(r'"special \"\$label\""'));
    expect(source, contains('minimum: 1, maximum: 4'));
    expect(
      source,
      contains('_Kind.boolean, required: false, defaultValue: false'),
    );
    expect(source, contains(r'choices: ["standard", "daily \$offer"]'));
    expect(source, contains('field.name: ?field.parse(_inputs[field.name])'));
    expect(source, contains('if (_submitting ||'));
    expect(source, contains('Could not submit.'));
  });

  test('rejects unknown schema validation and incompatible defaults', () {
    expect(
      () =>
          _contract(_fixture.replaceAll('minLength: 1', "pattern: '^ABC'"))
              .render('addItem', 'item', kind: 'form'),
      throwsA(_formatError('Unsupported schema keyword pattern')),
    );
    expect(
      () =>
          _contract(_fixture.replaceAll('default: standard', 'default: other'))
              .render('addItem', 'item', kind: 'form'),
      throwsA(_formatError('Default value')),
    );
    expect(
      () => _contract(
        _fixture.replaceAll(
          "required: ['item\$label', count]",
          'required: [missing]',
        ),
      ).render('addItem', 'item', kind: 'form'),
      throwsA(_formatError('Required fields')),
    );
  });

  test('rejects remote and cyclic references', () {
    expect(
      () => _contract(
        _fixture.replaceAll(
          '#/components/schemas/Item',
          'https://example.test/schema',
        ),
      ).render('listItems', 'item', kind: 'list'),
      throwsA(_formatError('Only local JSON pointer references')),
    );
    expect(
      () => _contract(
        _fixture.replaceAll(
          '#/components/schemas/Item',
          '#/paths/~1items/get/responses/200/content/application~1json/schema/items',
        ),
      ).render('listItems', 'item', kind: 'list'),
      throwsA(_formatError('Cyclic schema reference')),
    );
    expect(
      () => _contract(
        _fixture.replaceAll('#/components/schemas/Item', '#/components/%'),
      ).render('listItems', 'item', kind: 'list'),
      throwsA(_formatError('Invalid local JSON pointer')),
    );
  });

  test('rejects ambiguous operations and malformed render requests', () {
    expect(
      () => _contract(_fixture.replaceAll('addItem', 'listItems')).operations(),
      throwsA(_formatError('Duplicate operationId')),
    );
    final contract = _contract();
    expect(
      () => contract.render('addItem', '../escape', kind: 'form'),
      throwsA(_formatError('snake_case')),
    );
    expect(
      () => contract.render('missing', 'item', kind: 'form'),
      throwsA(_formatError('Unknown operationId')),
    );
    expect(
      () => contract.render('listItems', 'item', kind: 'form'),
      throwsA(_formatError('requires a POST, PUT or PATCH')),
    );
  });

  test('generated source parses at Flutter 3.35’s Dart 3.9 minimum', () async {
    final project = await Directory.systemTemp.createTemp('devkit_contract_');
    addTearDown(() => project.delete(recursive: true));
    final contract = _contract();
    final outputs = {
      ...contract.render('listItems', 'item', kind: 'list'),
      ...contract.render('addItem', 'edit_item', kind: 'form'),
    };
    final paths = <String>[];
    for (final output in outputs.entries) {
      final file = File(p.join(project.path, output.key));
      await file.create(recursive: true);
      await file.writeAsString(output.value);
      paths.add(file.path);
    }
    final result = await Process.run(Platform.resolvedExecutable, [
      'format',
      '--output=none',
      '--language-version=3.9',
      ...paths,
    ]);
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
  });
}
