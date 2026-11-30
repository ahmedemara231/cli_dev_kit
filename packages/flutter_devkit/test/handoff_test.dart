import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/handoff.dart';
import 'package:flutter_devkit/src/project.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;
  late HandoffService handoff;

  File write(String path, String contents) {
    final file = File(p.joinAll([root.path, ...path.split('/')]));
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(contents);
    return file;
  }

  List<String> files() =>
      root
          .listSync(recursive: true, followLinks: false)
          .map((entry) => p.relative(entry.path, from: root.path))
          .toList()
        ..sort();

  setUp(() {
    root = Directory.systemTemp.createTempSync('devkit handoff fixture ');
    handoff = HandoffService(Project.find(path: root.path));
    write(_specPath, _spec);
  });

  tearDown(() => root.deleteSync(recursive: true));

  test(
    'exports requirements and verification work with portable provenance',
    () {
      final document = handoff.build('catalog', 'properties');
      final feature = document['feature']! as Map<String, Object?>;
      final manifest = document['context_manifest']! as Map<String, Object?>;
      final resources = manifest['resources']! as List<Map<String, Object?>>;

      expect(document['schema_version'], 1);
      expect(document['kind'], 'feature_handoff');
      expect(feature['schema_version'], 1);
      expect(feature, isNot(contains('profile')));
      expect(feature, isNot(contains('profile_version')));
      expect(feature['status'], 'verification_pending');
      expect(feature['requirements'], ['List properties in München.']);
      expect(feature['acceptance'], ['Display an empty state.']);
      expect(feature['unknowns'], ['Which sorting order is approved?']);
      expect(feature['pending_enhancements'], [
        {
          'id': 'adapt_ui',
          'area': 'ui',
          'reason': 'Verify the recorded design [Figma link omitted] .',
          'required_inputs': ['Approved frame from [Figma link omitted]'],
          'status': 'pending',
        },
        {
          'id': 'review_reference',
          'area': 'ui',
          'reason': '[Reference]([Credential-bearing link omitted])',
          'required_inputs': [],
          'status': 'pending',
        },
      ]);
      expect(
        document['verification_checklist'],
        everyElement(containsPair('status', 'pending')),
      );
      expect(resources.single['path'], _specPath);
      expect(manifest['files_read'], 1);
      expect(manifest['provider_tokens'], isNull);
      expect(jsonEncode(document), isNot(contains(root.path)));
    },
  );

  test(
    'projects recorded v2 profile provenance with the existing envelope',
    () {
      write('devkit.yaml', 'unrelated config must not be read');
      final fingerprints = <String>{};
      final v2 = _spec.replaceFirst('schema_version: 1', 'schema_version: 2');
      for (final (profile, version) in [
        ('recorded_profile', '1.2.3-rc.1+build'),
        (null, null),
      ]) {
        write(
          _specPath,
          '${v2}profile: ${jsonEncode(profile)}\n'
          'profile_version: ${jsonEncode(version)}\n',
        );
        final before = files();
        final document = handoff.build('catalog', 'properties', maxBytes: 9999);
        final feature = document['feature']! as Map<String, Object?>;
        expect(document['schema_version'], 1);
        expect(feature['schema_version'], 2);
        expect(feature, containsPair('profile', profile));
        expect(feature, containsPair('profile_version', version));
        expect(feature['unknowns'], ['Which sorting order is approved?']);
        expect(handoff.plan('catalog', 'properties')['feature'], feature);

        final manifest = document['context_manifest']! as Map<String, Object?>;
        expect(manifest['files_read'], 1);
        final resources = manifest['resources']! as List<Map<String, Object?>>;
        final resource = resources.single;
        expect(resource['path'], _specPath);
        expect(resource['included_fields'], feature.keys.toList());
        final fingerprint = (resource['fingerprint']! as Map)['value'];
        expect(
          fingerprint,
          sha256.convert(utf8.encode(jsonEncode(feature))).toString(),
        );
        fingerprints.add(fingerprint as String);

        final budget = manifest['budget']! as Map<String, Object?>;
        final size = utf8.encode(jsonEncode(document)).length;
        expect(budget['payload_bytes'], size);
        final exact = handoff.build('catalog', 'properties', maxBytes: size);
        expect(utf8.encode(jsonEncode(exact)).length, size);
        expect(
          () => handoff.build('catalog', 'properties', maxBytes: size - 1),
          throwsFormatException,
        );
        expect(files(), before);
      }
      expect(fingerprints, hasLength(2));
    },
  );

  test('omits design URLs and auth links without reading unrelated files', () {
    final config = write('devkit.yaml', 'unused unrelated config marker');
    final source = write('lib/other.dart', 'unused unrelated source marker');
    final before = files();
    final document = handoff.build('catalog', 'properties');
    final json = jsonEncode(document);
    final manifest = document['context_manifest']! as Map<String, Object?>;

    expect(json, isNot(contains('figma.com')));
    expect(json, isNot(contains('figma.site')));
    expect(json, isNot(contains('design_refs')));
    expect(json, isNot(contains('sample_user:sample_password')));
    expect(json, isNot(contains('unused unrelated')));
    expect(manifest['redacted_figma_links'], 2);
    expect(manifest['redacted_credential_links'], 1);
    expect(files(), before);
    expect(config.readAsStringSync(), 'unused unrelated config marker');
    expect(source.readAsStringSync(), 'unused unrelated source marker');
  });

  test(
    'includes only effective linked decisions when explicitly requested',
    () {
      void record(
        String id,
        String title, {
        String status = 'accepted',
        String feature = 'catalog/properties',
        List<String> supersedes = const [],
      }) {
        write(
          '.devkit/decisions/$id.yaml',
          jsonEncode({
            'schema_version': 1,
            'id': id,
            'title': title,
            'date': '2026-11-30',
            'status': status,
            'context': 'Describe the feature constraints.',
            'decision':
                'Share reviewed content from https://figma.com/design/abc.',
            'rationale': 'Keep dependencies explicit.',
            'alternatives': [],
            'links': {
              'features': [feature],
            },
            'supersedes': supersedes,
          }),
        );
      }

      record('ADR-001', 'Earlier design');
      record('ADR-002', 'Other feature', feature: 'catalog/properties_next');
      record('ADR-003', 'Current decision', supersedes: ['ADR-001']);
      record('ADR-004', 'Unapproved proposal', status: 'proposed');

      expect(
        handoff.build('catalog', 'properties'),
        isNot(contains('architecture_decisions')),
      );
      final result = handoff.build(
        'catalog',
        'properties',
        includeDecisions: true,
      );
      final included = result['architecture_decisions'] as List;
      expect(included.single['id'], 'ADR-003');
      expect(included.single['decision'], contains('[Figma link omitted]'));
      expect(jsonEncode(result), isNot(contains('figma.com')));
      final manifest = result['context_manifest'] as Map;
      expect(manifest['files_read'], 5);
      final resources = manifest['resources'] as List;
      expect(resources.last['path'], '.devkit/decisions/ADR-003.yaml');
      expect(
        resources.last['fingerprint']['value'],
        matches(r'^[a-f0-9]{64}$'),
      );
      expect(
        () => handoff.build(
          'catalog',
          'properties',
          includeDecisions: true,
          maxBytes: 1,
        ),
        throwsFormatException,
      );
    },
  );

  test('counts exact UTF-8 payload bytes and honors the limit', () {
    Map<String, Object?> budget(Map<String, Object?> document) {
      final manifest = document['context_manifest']! as Map<String, Object?>;
      return manifest['budget']! as Map<String, Object?>;
    }

    final defaultDocument = handoff.build('catalog', 'properties');
    final defaultSize = utf8.encode(jsonEncode(defaultDocument)).length;
    expect(budget(defaultDocument)['payload_bytes'], defaultSize);
    expect(defaultSize, greaterThan(jsonEncode(defaultDocument).length));

    // Read the payload size again with a four-digit limit. Its metadata can
    // occupy a different number of bytes than the five-digit default limit.
    final sizedDocument = handoff.build(
      'catalog',
      'properties',
      maxBytes: 9999,
    );
    final limit = budget(sizedDocument)['payload_bytes']! as int;
    final exact = handoff.build('catalog', 'properties', maxBytes: limit);
    expect(utf8.encode(jsonEncode(exact)).length, limit);
    expect(budget(exact)['limit_bytes'], limit);
    expect(
      () => handoff.build('catalog', 'properties', maxBytes: limit - 1),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          allOf(
            contains('requires $limit UTF-8 bytes'),
            contains('requirements'),
          ),
        ),
      ),
    );
    expect(
      () => handoff.build('catalog', 'properties', maxBytes: 0),
      throwsA(isA<FormatException>()),
    );
  });

  test('is deterministic and fingerprints changed exported context', () {
    Object? fingerprint(Map<String, Object?> document) {
      final manifest = document['context_manifest']! as Map<String, Object?>;
      final resources = manifest['resources']! as List<Map<String, Object?>>;
      final fingerprint =
          resources.single['fingerprint']! as Map<String, Object?>;
      expect(fingerprint['algorithm'], 'sha256');
      expect(fingerprint['value'], matches(r'^[a-f0-9]{64}$'));
      return fingerprint['value'];
    }

    final original = handoff.build('catalog', 'properties');
    expect(handoff.build('catalog', 'properties'), original);
    write(_specPath, _spec.replaceFirst('empty state', 'loading state'));
    final changed = handoff.build('catalog', 'properties');
    expect(fingerprint(changed), isNot(fingerprint(original)));
  });

  test('rejects unknown or invalid scoped feature identity', () {
    expect(
      () => handoff.build('catalog', 'missing'),
      throwsA(isA<FormatException>()),
    );
    expect(
      () => handoff.build('../catalog', 'properties'),
      throwsA(isA<FormatException>()),
    );
  });
}

const _specPath = '.devkit/features/catalog/properties.yaml';
const _spec = '''
schema_version: 1
scope: catalog
name: properties
type: read
requirements: [List properties in München.]
acceptance: [Display an empty state.]
unknowns: [Which sorting order is approved?]
pending_enhancements:
  - id: adapt_ui
    area: ui
    reason: "Verify the recorded design https://www.figma.com/design/abc123 ."
    required_inputs:
      - Approved frame from preview.figma.site/property-preview
  - id: review_reference
    area: ui
    reason: "[Reference](https://sample_user:sample_password@demo.example/frame)"
design_refs:
  - url: https://www.figma.com/design/a1b2c3/Property-List?node-id=1-2
    role: empty_state
''';
