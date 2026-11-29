import 'dart:convert';
import 'dart:io';

import 'project.dart';

/// Audits explicit Flutter ARB catalogs without changing translations.
final class LocalizationService {
  LocalizationService(this.project);

  final Project project;

  static final _identifier = RegExp(r'^[a-zA-Z_$][a-zA-Z0-9_$]*$');

  Map<String, Object?> audit(String source, List<String> targets) {
    if (targets.isEmpty) {
      throw const FormatException('Supply at least one target ARB catalog.');
    }
    final unique = <String>{source.toLowerCase()};
    for (final path in targets) {
      if (!unique.add(path.toLowerCase())) {
        throw const FormatException(
          'Supply distinct source and target catalogs.',
        );
      }
    }

    final template = _read(source);
    if (template.messages.isEmpty) {
      throw const FormatException('The source ARB catalog has no messages.');
    }

    final catalogs = <Map<String, Object?>>[];
    var errors = 0;
    var warnings = 0;
    for (final path in targets) {
      final catalog = _read(path);
      final result = _compare(template, catalog);
      catalogs.add(result);
      for (final finding in result['findings'] as List<Map<String, Object?>>) {
        if (finding['severity'] == 'error') {
          errors++;
        } else {
          warnings++;
        }
      }
    }

    return {
      'status': _status(errors, warnings),
      'source': {
        'path': template.path,
        'locale': template.locale,
        'message_count': template.messages.length,
      },
      'targets': catalogs,
      'counts': {
        'targets': catalogs.length,
        'errors': errors,
        'warnings': warnings,
      },
      'limitations': const [
        'Blank and source-identical messages are candidates for human review.',
        'Obsolete keys here are absent from the source catalog. Usage is not scanned.',
        'Placeholder checks compare explicitly declared names, types and formats. '
            'Missing declarations, ICU message syntax and translation quality '
            'require separate verification.',
      ],
    };
  }

  _Catalog _read(String relative) {
    if (!relative.toLowerCase().endsWith('.arb')) {
      throw const FormatException('Specify a project-relative .arb catalog.');
    }
    final absolute = project.resolve(relative);
    if (FileSystemEntity.typeSync(absolute, followLinks: false) !=
        FileSystemEntityType.file) {
      throw FormatException('Expected a regular ARB file at $relative.');
    }
    final data = _decode(File(absolute), relative);
    final locale = _optionalString(data['@@locale'], '@@locale in $relative');

    final messages = <String, String>{};
    final metadata = <String, Map<String, Map<String, String>>>{};
    for (final MapEntry(:key, :value) in data.entries) {
      if (!key.startsWith('@')) {
        if (!_identifier.hasMatch(key) || value is! String) {
          throw FormatException(
            'ARB messages must have identifier keys and string values in $relative.',
          );
        }
        messages[key] = value;
        continue;
      }
      if (key.startsWith('@@')) continue;

      final message = key.substring(1);
      if (!_identifier.hasMatch(message) ||
          value is! Map<String, dynamic> ||
          !data.containsKey(message)) {
        throw FormatException(
          'ARB message metadata must map to an existing message in $relative.',
        );
      }
      if (value.containsKey('placeholders')) {
        final declarations = value['placeholders'];
        if (declarations is! Map<String, dynamic>) {
          throw FormatException(
            'Placeholder declarations must be a mapping in $relative.',
          );
        }
        metadata[message] = {
          for (final entry in declarations.entries)
            entry.key: _placeholder(entry.key, entry.value, relative),
        };
      }
    }

    return _Catalog(relative, locale, messages, metadata);
  }

  static Map<String, dynamic> _decode(File file, String relative) {
    // The JSON reviver receives every parsed property, while each resulting
    // object keeps one entry per decoded key. Count losses as duplicate keys,
    // including escaped equivalents and duplicates in nested metadata.
    var lostProperties = 0;
    final Object? decoded;
    try {
      decoded = jsonDecode(
        utf8.decode(file.readAsBytesSync()),
        reviver: (key, value) {
          if (key is String) lostProperties++;
          if (value is Map<String, dynamic>) lostProperties -= value.length;
          return value;
        },
      );
    } on FormatException {
      throw FormatException('Invalid JSON in $relative.');
    }
    if (decoded is! Map<String, dynamic>) {
      throw FormatException('Expected a JSON object in $relative.');
    }
    if (lostProperties != 0) {
      throw FormatException('Duplicate JSON object keys in $relative.');
    }
    return decoded;
  }

  static Map<String, String> _placeholder(
    String name,
    Object? value,
    String relative,
  ) {
    if (!_identifier.hasMatch(name) || value is! Map<String, dynamic>) {
      throw FormatException(
        'Each ARB placeholder requires an identifier and metadata mapping in $relative.',
      );
    }
    return {
      for (final field in const ['type', 'format'])
        if (_optionalString(value[field], '$field in $relative')
            case final String attribute)
          field: attribute,
    };
  }

  static String? _optionalString(Object? value, String field) {
    if (value == null) return null;
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('$field must be a nonempty string when provided.');
    }
    return value;
  }

  static Map<String, Object?> _compare(_Catalog template, _Catalog catalog) {
    var missing = 0;
    var untranslated = 0;
    var obsolete = 0;
    var checked = 0;
    var unchecked = 0;
    var mismatches = 0;
    final findings = <Map<String, Object?>>[];
    for (final key in template.messages.keys.toList()..sort()) {
      final message = catalog.messages[key];
      if (message == null) {
        missing++;
        findings.add(_finding('missing_translation', key, error: true));
        continue;
      }
      if (message.trim().isEmpty ||
          message.trim() == template.messages[key]!.trim()) {
        untranslated++;
        findings.add({
          ..._finding('untranslated_candidate', key),
          'reason': message.trim().isEmpty ? 'blank' : 'identical_to_source',
        });
      }
      final sourceMetadata = template.placeholders[key];
      final targetMetadata = catalog.placeholders[key];
      if (sourceMetadata != null && targetMetadata != null) {
        checked++;
        final mismatch = _compareMetadata(key, sourceMetadata, targetMetadata);
        if (mismatch != null) {
          mismatches++;
          findings.add(mismatch);
        }
      } else if ((sourceMetadata?.isNotEmpty ?? false) ||
          (targetMetadata?.isNotEmpty ?? false)) {
        unchecked++;
      }
    }
    for (final key in catalog.messages.keys.toList()..sort()) {
      if (!template.messages.containsKey(key)) {
        obsolete++;
        findings.add(_finding('obsolete_key_candidate', key));
      }
    }

    return {
      'path': catalog.path,
      'locale': catalog.locale,
      'status': _status(missing + mismatches, untranslated + obsolete),
      'counts': {
        'messages': catalog.messages.length,
        'present': template.messages.length - missing,
        'missing': missing,
        'untranslated_candidates': untranslated,
        'obsolete_candidates': obsolete,
        'placeholder_metadata_checked': checked,
        'placeholder_metadata_unchecked': unchecked,
        'placeholder_metadata_mismatches': mismatches,
      },
      'findings': findings,
    };
  }

  static Map<String, Object?>? _compareMetadata(
    String key,
    Map<String, Map<String, String>> template,
    Map<String, Map<String, String>> translation,
  ) {
    final missing = template.keys.toSet().difference(translation.keys.toSet());
    final extra = translation.keys.toSet().difference(template.keys.toSet());
    final attributes = <Map<String, String>>[];
    for (final placeholder in template.keys.toList()..sort()) {
      final left = template[placeholder]!;
      final right = translation[placeholder];
      if (right == null) continue;
      for (final field in left.keys) {
        if (right.containsKey(field) && left[field] != right[field]) {
          attributes.add({'placeholder': placeholder, 'attribute': field});
        }
      }
    }

    if (missing.isEmpty && extra.isEmpty && attributes.isEmpty) return null;
    return {
      ..._finding('placeholder_metadata_mismatch', key, error: true),
      'missing_placeholders': missing.toList()..sort(),
      'extra_placeholders': extra.toList()..sort(),
      'attribute_mismatches': attributes,
    };
  }

  static Map<String, Object?> _finding(
    String kind,
    String key, {
    bool error = false,
  }) => {
    'kind': kind,
    'key': key,
    'severity': error ? 'error' : 'warning',
    'status': error ? 'failed' : 'review_required',
  };

  static String _status(int errors, int warnings) {
    if (errors > 0) return 'failed';
    if (warnings > 0) return 'review_required';
    return 'passed';
  }
}

final class _Catalog {
  const _Catalog(this.path, this.locale, this.messages, this.placeholders);

  final String path;
  final String? locale;
  final Map<String, String> messages;
  final Map<String, Map<String, Map<String, String>>> placeholders;
}
