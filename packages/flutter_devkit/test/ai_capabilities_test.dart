import 'package:flutter_devkit/flutter_devkit.dart';
import 'package:test/test.dart';

void main() {
  const report = <String, Object?>{
    'schema_version': 1,
    'id': 'test_provider',
    'kind': 'reasoning',
    'uses_network': true,
    'capabilities': ['structured_output', 'text', 'tool_proposals'],
    'readiness': 'unverified',
  };

  test('round-trips versioned capabilities with stable wire names', () {
    final adapter = AiAdapterReport.fromJson(report);
    expect(adapter.kind, AiAdapterKind.reasoning);
    expect(adapter.readiness, AiReadiness.unverified);
    expect(adapter.capabilities, {
      AiCapability.text,
      AiCapability.structuredOutput,
      AiCapability.toolProposals,
    });
    expect(adapter.toJson(), {
      ...report,
      'capabilities': ['text', 'structured_output', 'tool_proposals'],
    });
    expect(() => adapter.capabilities.clear(), throwsUnsupportedError);
  });

  test('rejects invalid report metadata without reflecting input', () {
    const raw = 'provider-response-or-credential';
    final invalid = [
      {...report, 'schema_version': 2},
      {...report, 'schema_version': 1.0},
      {...report, 'diagnostic': raw},
      {...report, 'readiness': raw},
      {...report, 'kind': raw},
      {...report, 'uses_network': 'true'},
      {...report, 'id': '$raw unsuitable identifier'},
      {
        ...report,
        'capabilities': ['text', 'text'],
      },
      {
        ...report,
        'capabilities': [raw],
      },
      {
        ...report,
        'capabilities': ['command_execution'],
      },
      {
        ...report,
        'kind': 'manual_handoff',
        'capabilities': ['file_access'],
      },
    ];
    for (final json in invalid) {
      expect(
        () => AiAdapterReport.fromJson(json),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'redacted message',
            isNot(contains(raw)),
          ),
        ),
      );
    }
  });

  test('preflight distinguishes declarations, observations and policy', () {
    const text = {AiCapability.text};
    AiAdapterReport adapter(AiReadiness readiness) =>
        AiAdapterReport.fromJson({...report, 'readiness': readiness.wireName});
    const expected = {
      AiReadiness.unverified: AiEligibility.unverified,
      AiReadiness.unavailable: AiEligibility.unavailable,
      AiReadiness.authenticationRequired: AiEligibility.authenticationRequired,
      AiReadiness.accountLimited: AiEligibility.accountLimited,
      AiReadiness.permissionDenied: AiEligibility.permissionDenied,
      AiReadiness.ready: AiEligibility.eligible,
    };
    for (final entry in expected.entries) {
      expect(
        adapter(
          entry.key,
        ).eligibility(requiredCapabilities: text, noAi: false, offline: false),
        entry.value,
      );
    }
    final ready = adapter(AiReadiness.ready);
    expect(
      ready.eligibility(requiredCapabilities: text, noAi: false, offline: true),
      AiEligibility.offline,
    );
    expect(
      ready.eligibility(requiredCapabilities: text, noAi: true, offline: false),
      AiEligibility.aiDisabled,
    );
    expect(
      ready.eligibility(
        requiredCapabilities: {AiCapability.commandExecution},
        noAi: false,
        offline: false,
      ),
      AiEligibility.missingCapability,
    );
    final local = AiAdapterReport(
      id: 'test_coding_agent',
      kind: AiAdapterKind.codingAgent,
      usesNetwork: false,
      capabilities: {AiCapability.commandExecution},
      readiness: AiReadiness.ready,
    );
    expect(
      local.eligibility(
        requiredCapabilities: {AiCapability.commandExecution},
        noAi: false,
        offline: true,
      ),
      AiEligibility.eligible,
    );
    expect(
      AiAdapterReport.fromJson({...report, 'kind': 'manual_handoff'})
          .eligibility(requiredCapabilities: text, noAi: false, offline: false),
      AiEligibility.manualOnly,
    );
  });
}
