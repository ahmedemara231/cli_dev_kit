import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'decisions.dart';
import 'features.dart';
import 'project.dart';

/// Builds a portable, read-only handoff from one recorded feature specification.
final class HandoffService {
  HandoffService(Project project)
    : _features = FeatureService(project),
      _decisions = DecisionService(project);

  final FeatureService _features;
  final DecisionService _decisions;

  static final _figmaLink = RegExp(
    r'''(?<![a-z0-9.-])(?:(?:https?:)?//)?(?:[a-z0-9-]+\.)*figma\.(?:com|site)(?![a-z0-9.-])(?:[/#?][^\s<>()\[\]{}"']*)?''',
    caseSensitive: false,
  );

  static final _urlWithCredentials = RegExp(
    r'''(?:[a-z][a-z0-9+.-]*:)?//[^\s/?#<>()\[\]{}"'@]+@[^\s<>()\[\]{}"']+''',
    caseSensitive: false,
  );

  /// Applies [maxBytes] to the compact JSON payload, including its manifest.
  /// The CLI envelope and trailing newline are outside the payload budget.
  /// Required content is kept intact when the limit is exceeded.
  Map<String, Object?> build(
    String scope,
    String name, {
    int maxBytes = 32768,
    bool includeDecisions = false,
  }) {
    if (maxBytes <= 0) {
      throw const FormatException(
        'Handoff maxBytes must be greater than zero.',
      );
    }

    final recorded = _features.inspect(scope, name);
    var redactedFigmaLinks = 0;
    var redactedCredentialLinks = 0;
    String portableText(String text) => text
        .replaceAllMapped(_urlWithCredentials, (_) {
          redactedCredentialLinks++;
          return '[Credential-bearing link omitted]';
        })
        .replaceAllMapped(_figmaLink, (_) {
          redactedFigmaLinks++;
          return '[Figma link omitted]';
        });
    List<String> portableList(List<String> values) => [
      for (final value in values) portableText(value),
    ];

    final pending =
        recorded['pending_enhancements'] as List<Map<String, Object?>>;
    final feature = <String, Object?>{
      'schema_version': recorded['schema_version'],
      'scope': recorded['scope'],
      'name': recorded['name'],
      'type': recorded['type'],
      'status': recorded['status'],
      'requirements': portableList(recorded['requirements'] as List<String>),
      'acceptance': portableList(recorded['acceptance'] as List<String>),
      'unknowns': portableList(recorded['unknowns'] as List<String>),
      'pending_enhancements': [
        for (final item in pending)
          {
            'id': item['id'],
            'area': item['area'],
            'reason': portableText(item['reason'] as String),
            'required_inputs': portableList(
              item['required_inputs'] as List<String>,
            ),
            'status': 'pending',
          },
      ],
    };
    final selection = includeDecisions
        ? _decisions.forFeature('$scope/$name')
        : null;
    final decisions = <Map<String, Object?>>[
      for (final decision in selection?.decisions ?? <Map<String, Object?>>[])
        {
          'id': decision['id'],
          'date': decision['date'],
          'path': decision['path'],
          'title': portableText(decision['title'] as String),
          'decision': portableText(decision['decision'] as String),
          'rationale': portableText(decision['rationale'] as String),
        },
    ];
    final fingerprint = sha256.convert(utf8.encode(jsonEncode(feature)));
    final budget = <String, Object?>{
      'limit_bytes': maxBytes,
      'payload_bytes': 0,
      'measurement': 'UTF-8 compact JSON payload including this manifest',
    };
    final document = <String, Object?>{
      'schema_version': 1,
      'kind': 'feature_handoff',
      'feature': feature,
      if (includeDecisions) 'architecture_decisions': decisions,
      'verification_checklist': _checklist,
      'context_manifest': {
        'files_read': 1 + (selection?.recordsRead ?? 0),
        'resources': [
          {
            'path': recorded['path'],
            'kind': 'feature_specification',
            'included_fields': feature.keys.toList(),
            'fingerprint': {
              'algorithm': 'sha256',
              'scope': 'exported feature object encoded as compact UTF-8 JSON',
              'value': fingerprint.toString(),
            },
          },
          for (final decision in decisions)
            {
              'path': decision['path'],
              'kind': 'architecture_decision',
              'included_fields': decision.keys.toList(),
              'fingerprint': {
                'algorithm': 'sha256',
                'scope':
                    'exported decision object encoded as compact UTF-8 JSON',
                'value': sha256
                    .convert(utf8.encode(jsonEncode(decision)))
                    .toString(),
              },
            },
        ],
        'excluded': const [
          {
            'resource': 'Figma references',
            'reason': 'Select and share design references separately.',
          },
          {
            'resource': 'Project source, configuration, rules and skills',
            'reason': 'Review these in the receiving project.',
          },
          {
            'resource': 'API documents and examples',
            'reason':
                'Review and share applicable contract context separately.',
          },
        ],
        'redacted_figma_links': redactedFigmaLinks,
        'redacted_credential_links': redactedCredentialLinks,
        'provider_tokens': null,
        'budget': budget,
      },
    };

    // Update the self-describing byte count until its digit width settles.
    var size = utf8.encode(jsonEncode(document)).length;
    while (budget['payload_bytes'] != size) {
      budget['payload_bytes'] = size;
      size = utf8.encode(jsonEncode(document)).length;
    }
    if (size > maxBytes) {
      throw FormatException(
        'Handoff requires $size UTF-8 bytes. The limit is $maxBytes. '
        'Increase the limit to keep all feature requirements.',
      );
    }
    return document;
  }

  static const _checklist = [
    {
      'id': 'confirm_scope',
      'status': 'pending',
      'instruction':
          'Confirm scope, acceptance criteria and consequential unknowns.',
    },
    {
      'id': 'review_project_policy',
      'status': 'pending',
      'instruction':
          'Read the applicable project rules, skills and protected paths. '
          'Confirm reusable infrastructure against its current public contracts.',
    },
    {
      'id': 'review_pending_work',
      'status': 'pending',
      'instruction':
          'Resolve required inputs and select the enhancement areas '
          'before changing implementation. Preserve existing feature behavior '
          'outside the agreed scope.',
    },
    {
      'id': 'run_checks',
      'status': 'pending',
      'instruction':
          'Run the applicable analyzer, project rules and scoped tests. '
          'Use flutter analyze and flutter test for Flutter packages, or '
          'dart analyze and dart test for Dart packages where configured.',
    },
    {
      'id': 'record_evidence',
      'status': 'pending',
      'instruction':
          'Record the check commands, results, relevant revisions and '
          'unresolved acceptance criteria. Verify the final diff against the scope.',
    },
  ];
}
