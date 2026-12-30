import 'package:flutter_devkit/src/mason_source.dart';
import 'package:test/test.dart';

void main() {
  MasonSource parse(String source, {String? fallback}) => MasonSource.parse(
    source,
    allowed: {'name', 'visible', 'compact', 'value'},
    inputs: {'visible': fallback, 'compact': null, 'value': null},
  );

  test('Mason selects nested branches without changing Dart or reinterpreting values', () {
    const value = r'{{#compact}} \α & <List<T>> {{/compact}}';
    final source = parse(
      'start\r\n{{#visible}}<{{name}}>{{^compact}}: {{value}}{{/compact}}'
      '{{/visible}}{{^visible}}hidden{{/visible}}\r\nend',
    );
    for (final (visible, compact, expected) in [
      ('true', 'true', '<card>'),
      ('true', 'false', '<card>: $value'),
      ('false', 'true', 'hidden'),
      ('false', 'false', 'hidden'),
    ]) {
      expect(
        source.render({
          'visible': visible,
          'compact': compact,
          'name': 'card',
          'value': value,
        }),
        'start\r\n$expected\r\nend',
      );
    }
  });

  test('validates inactive branches and rejects non-data tags and malformed blocks', () {
    for (final expression in [
      '{{#name}}bad{{/name}}',
      '{{#visible}}{{undeclared}}{{/visible}}',
      '{{#visible}}{{^compact}}{{/visible}}{{/compact}}',
      '{{/visible}}',
      '{{#visible}}',
      '{{#}}',
      '{{{value}}}',
      '{{> partial}}',
      '{{! comment}}',
      '{{value.pascalCase()}}',
      '{{= <% %> =}}',
      '{{${' ' * 50000}!',
      '{{#visible}}' * 33 + '{{/visible}}' * 33,
      '{{value}}' * 8193,
    ]) {
      expect(() => parse(expression, fallback: 'false'), throwsFormatException);
    }
    expect(
      () => parse('{{^visible}}x{{/visible}}', fallback: 'yes'),
      throwsFormatException,
    );
  });

  test('bounds expanded UTF-8 and permits literal braces around a section', () {
    final block = parse('class A { {{#visible}}{{value}}{{/visible}}}');
    expect(
      block.render({'visible': 'true', 'value': 'int n = 1;'}),
      'class A { int n = 1;}',
    );
    final large = parse('{{value}}' * 1024);
    expect(() => large.render({'value': 'é' * 8193}), throwsFormatException);
  });
}
