import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'decisions.dart';
import 'features.dart';
import 'project.dart';
import 'security.dart';

enum _HandoffKind { handoff, plan, context, prompt, resume }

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
  static final _featureDigest = RegExp(r'^[0-9a-f]{64}(?![\s\S])');

  /// Applies [maxBytes] to the compact JSON payload, including its manifest.
  /// The CLI envelope and trailing newline are outside the payload budget.
  /// Required content is kept intact when the limit is exceeded.
  Map<String, Object?> build(
    String scope,
    String name, {
    int maxBytes = 32768,
    bool includeDecisions = false,
  }) => _build(
    scope,
    name,
    maxBytes: maxBytes,
    includeDecisions: includeDecisions,
    kind: _HandoffKind.handoff,
  );

  /// Builds a reviewable plan with the effective local decisions for the
  /// exact recorded feature and the pending work named by its specification.
  Map<String, Object?> plan(
    String scope,
    String name, {
    int maxBytes = 32768,
    ({String id, String? version})? effectiveProfile,
  }) => _build(
    scope,
    name,
    maxBytes: maxBytes,
    includeDecisions: true,
    kind: _HandoffKind.plan,
    effectiveProfile: effectiveProfile,
  );

  /// Builds local requirements context with exact active source provenance.
  Map<String, Object?> context(
    String scope,
    String name, {
    int maxBytes = 32768,
  }) => _build(
    scope,
    name,
    maxBytes: maxBytes,
    includeDecisions: true,
    kind: _HandoffKind.context,
  );

  /// Renders instructions from redacted exact feature context without an agent.
  Map<String, Object?> prompt(
    String scope,
    String name, {
    int maxBytes = 32768,
  }) => _build(
    scope,
    name,
    maxBytes: maxBytes,
    includeDecisions: true,
    kind: _HandoffKind.prompt,
  );

  /// Refreshes recorded local context and compares it with an optional prior
  /// feature source fingerprint.
  Map<String, Object?> resume(
    String scope,
    String name, {
    int maxBytes = 32768,
    String? expectedSource,
  }) {
    if (expectedSource != null && !_featureDigest.hasMatch(expectedSource)) {
      throw const FormatException('Expected a lowercase feature SHA-256.');
    }
    return _build(
      scope,
      name,
      maxBytes: maxBytes,
      includeDecisions: true,
      kind: _HandoffKind.resume,
      expectedSource: expectedSource,
    );
  }

  Map<String, Object?> _build(
    String scope,
    String name, {
    required int maxBytes,
    required bool includeDecisions,
    required _HandoffKind kind,
    ({String id, String? version})? effectiveProfile,
    String? expectedSource,
  }) {
    final (label, documentKind) = switch (kind) {
      _HandoffKind.context => ('Feature context', 'feature_context'),
      _HandoffKind.plan => ('Feature plan', 'feature_plan'),
      _HandoffKind.prompt => ('Feature prompt', 'feature_prompt'),
      _HandoffKind.resume => ('Feature resume', 'feature_resume'),
      _HandoffKind.handoff => ('Handoff', 'feature_handoff'),
    };
    if (maxBytes <= 0) {
      throw FormatException('$label maxBytes must be greater than zero.');
    }

    final planning = kind == _HandoffKind.plan;
    final capture = switch (kind) {
      _HandoffKind.context ||
      _HandoffKind.prompt ||
      _HandoffKind.resume => _features.captureSpecification(scope, name),
      _ => null,
    };
    final recorded = capture?.spec ?? _features.inspect(scope, name);
    final profileComparison = planning && recorded.containsKey('profile')
        ? _compareProfile(recorded, effectiveProfile)
        : null;
    var redactedFigmaLinks = 0;
    var redactedCredentialLinks = 0;
    String portableText(String text) => text
        .replaceAllMapped(credentialBearingLink, (_) {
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

    final typedRequirements = {
      for (final section in [
        'navigation',
        'permissions',
        'apis',
        'business_rules',
        'related_features',
        'tests',
        'skill_versions',
        'rule_versions',
        'role_bindings',
        'pagination',
        'cache',
        'forms',
        'design_requirements',
        'pending_implementation',
      ])
        if (recorded.containsKey(section))
          section: recorded[section] as List<Map<String, String?>>?,
    };
    final requirementEvidence = {
      if (planning) ...{
        for (final item in typedRequirements.entries)
          item.key: featureRequirementEvidence(item.value),
        if (recorded.containsKey('presentation'))
          'presentation': featurePresentationEvidence(
            recorded['presentation'] as Map<String, Object?>?,
          ),
      },
    };
    final pending =
        recorded['pending_enhancements'] as List<Map<String, Object?>>;
    final feature = <String, Object?>{
      'schema_version': recorded['schema_version'],
      'scope': recorded['scope'],
      'name': recorded['name'],
      'type': recorded['type'],
      if (recorded.containsKey('profile')) ...{
        'profile': recorded['profile'],
        'profile_version': recorded['profile_version'],
      },
      'status': recorded['status'],
      'requirements': portableList(recorded['requirements'] as List<String>),
      'acceptance': portableList(recorded['acceptance'] as List<String>),
      'unknowns': portableList(recorded['unknowns'] as List<String>),
      for (final item in typedRequirements.entries)
        item.key: item.value == null
            ? null
            : [
                for (final entry in item.value!)
                  {
                    for (final MapEntry(key: field, value: value)
                        in entry.entries)
                      field: value == null ? null : portableText(value),
                  },
              ],
      if (recorded.containsKey('presentation'))
        'presentation': recorded['presentation'],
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
        ? _decisions.forFeature('$scope/$name', planning: planning)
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
          if (planning) ...{
            'status': 'accepted',
            'rejected_alternatives': portableList(
              decision['alternatives'] as List<String>,
            ),
          },
        },
    ];
    final rejectedDecisions = [
      for (final decision in selection?.rejectedDecisions ?? const [])
        {
          'id': decision['id'],
          'path': decision['path'],
          'title': portableText(decision['title'] as String),
          'decision': portableText(decision['decision'] as String),
          'status': 'rejected',
        },
    ];
    final linkDiscrepancies = <Map<String, String>>[
      if (planning)
        for (final decision in selection!.decisions)
          for (final row
              in (decision['link_verification'] as Map)['references']
                  as List<Map<String, String>>)
            if (row['status'] != 'resolved')
              {
                'decision_id': decision['id'] as String,
                'kind': row['kind']!,
                'reference': portableText(row['reference']!),
                'status': row['status']!,
                if (row['source'] case final source?) 'source': source,
              },
    ];
    final rejectedIds = [
      for (final decision in decisions)
        if ((decision['rejected_alternatives'] as List?)?.isNotEmpty == true)
          decision['id'],
      for (final decision in rejectedDecisions) decision['id'],
    ];
    final fingerprint = sha256.convert(utf8.encode(jsonEncode(feature)));
    final budget = <String, Object?>{
      'limit_bytes': maxBytes,
      'payload_bytes': 0,
      'measurement': 'UTF-8 compact JSON payload including this manifest',
    };
    final document = <String, Object?>{
      'schema_version': 1,
      'kind': documentKind,
      'feature': feature,
      if (includeDecisions) 'architecture_decisions': decisions,
      if (kind == _HandoffKind.prompt)
        'implementation_prompt': _implementationPrompt(
          scope,
          name,
          capture!.sha256,
          feature,
          decisions,
        ),
      if (kind == _HandoffKind.resume)
        'resume': {
          'source_status': switch (expectedSource) {
            null => 'current_context',
            _ when expectedSource == capture!.sha256 => 'same_source',
            _ => 'source_changed',
          },
          if (expectedSource != null) 'expected_source_sha256': expectedSource,
          'current_source_sha256': capture!.sha256,
          'verification': 'pending',
        },
      if (planning)
        'planning': {
          'status': 'review_required',
          'decision_authority': 'recorded_status_only',
          if (decisions.isNotEmpty)
            'decision_link_evidence': {
              'status': linkDiscrepancies.isEmpty
                  ? 'no_discrepancies'
                  : 'resolution_required',
              'discrepancies': linkDiscrepancies,
            },
          if (rejectedDecisions.isNotEmpty)
            'rejected_decisions': rejectedDecisions,
          if (profileComparison != null)
            'profile_comparison': profileComparison,
          if (requirementEvidence.isNotEmpty)
            'requirement_evidence': requirementEvidence,
          'steps': [
            if (profileComparison != null &&
                profileComparison['status'] != 'match')
              {
                'action': 'review_profile_provenance',
                'status': 'pending',
                'source': 'planning.profile_comparison',
              },
            if ((recorded['unknowns'] as List<String>).isNotEmpty)
              {
                'action': 'resolve_unknowns',
                'status': 'pending',
                'source': 'feature.unknowns',
              },
            for (final (section, action) in const [
              ('navigation', 'review_navigation_requirements'),
              ('permissions', 'review_permission_requirements'),
              ('apis', 'review_api_requirements'),
              ('business_rules', 'review_business_rules'),
              ('related_features', 'review_related_features'),
              ('tests', 'review_test_requirements'),
              ('skill_versions', 'review_skill_versions'),
              ('rule_versions', 'review_rule_versions'),
              ('role_bindings', 'review_role_bindings'),
              ('pagination', 'review_pagination_requirements'),
              ('cache', 'review_cache_requirements'),
              ('forms', 'review_form_requirements'),
              ('design_requirements', 'review_design_requirements'),
              ('pending_implementation', 'review_pending_implementation'),
              ('presentation', 'review_feature_presentation'),
            ])
              if (requirementEvidence[section] case final evidence?
                  when evidence['status'] != 'none')
                {
                  'action': action,
                  'status': 'pending',
                  'source': 'feature.$section',
                },
            if (decisions.isNotEmpty)
              {
                'action': 'review_recorded_decisions',
                'status': 'pending',
                'decision_ids': [for (final item in decisions) item['id']],
              },
            if (linkDiscrepancies.isNotEmpty)
              {
                'action': 'resolve_decision_links',
                'status': 'pending',
                'source': 'planning.decision_link_evidence',
              },
            if (rejectedIds.isNotEmpty)
              {
                'action': 'review_rejected_patterns',
                'status': 'pending',
                'decision_ids': rejectedIds,
                'approval_required_to_revisit': true,
              },
            for (final enhancement in pending)
              {
                'action': 'review_enhancement',
                'status': 'pending',
                'enhancement_id': enhancement['id'],
              },
            {
              'action': 'verify_acceptance',
              'status': 'pending',
              'source': 'feature.acceptance',
            },
          ],
        },
      'verification_checklist': _checklist,
      'context_manifest': {
        'files_read': 1 + (selection?.recordsRead ?? 0),
        'resources': [
          {
            'path': recorded['path'],
            'kind': 'feature_specification',
            'included_fields': feature.keys.toList(),
            if (capture != null)
              'source_fingerprint': {
                'algorithm': 'sha256',
                'scope': 'exact active feature file bytes',
                'value': capture.sha256,
              },
            'fingerprint': {
              'algorithm': 'sha256',
              'scope': 'exported feature object encoded as compact UTF-8 JSON',
              'value': fingerprint.toString(),
            },
          },
          for (final decision in [...decisions, ...rejectedDecisions])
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
        if (planning && decisions.isNotEmpty)
          'files_read_scope':
              'feature and decision records; linked catalog probes excluded',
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
        '$label requires $size UTF-8 bytes. The limit is $maxBytes. '
        'Increase the limit to keep all feature requirements.',
      );
    }
    return document;
  }

  static String _implementationPrompt(
    String scope,
    String name,
    String sourceSha256,
    Map<String, Object?> feature,
    List<Map<String, Object?>> decisions,
  ) {
    final context = const JsonEncoder.withIndent('  ').convert({
      'feature_source_sha256': sourceSha256,
      'feature': feature,
      'architecture_decisions': decisions,
    });
    final indented = const LineSplitter()
        .convert(context)
        .map((line) => '    $line')
        .join('\n');
    return '# Implement $scope/$name\n\n'
        'Use the recorded feature requirements and scoped decisions below. '
        'Keep unresolved inputs explicit and verify the acceptance criteria.\n\n'
        '## Recorded feature context\n\n$indented\n';
  }

  static Map<String, String> _compareProfile(
    Map<String, dynamic> recorded,
    ({String id, String? version})? effectiveProfile,
  ) {
    final profile = recorded['profile'] as String?;
    final version = recorded['profile_version'] as String?;
    final effectiveVersion = effectiveProfile?.version;
    final identity = profile == null || effectiveProfile == null
        ? 'unknown'
        : profile == effectiveProfile.id
        ? 'match'
        : 'mismatch';
    final versionStatus = identity != 'match'
        ? 'not_comparable'
        : version == null || effectiveVersion == null
        ? 'unknown'
        : version == effectiveVersion
        ? 'match'
        : 'mismatch';
    return {
      'status': identity == 'mismatch'
          ? 'mismatch'
          : versionStatus == 'not_comparable'
          ? 'unknown'
          : versionStatus,
      'identity': identity,
      'version': versionStatus,
    };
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
