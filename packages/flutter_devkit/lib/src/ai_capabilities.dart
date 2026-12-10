/// Adapter reports describe the current trusted adapter inventory. Reasoning
/// and manual adapters cannot advertise direct file or command execution.
enum AiAdapterKind implements _WireValue {
  reasoning('reasoning'),
  codingAgent('coding_agent'),
  manualHandoff('manual_handoff');

  const AiAdapterKind(this.wireName);

  @override
  final String wireName;
}

enum AiCapability implements _WireValue {
  text('text'),
  structuredOutput('structured_output'),
  vision('vision'),
  toolProposals('tool_proposals'),
  fileAccess('file_access'),
  commandExecution('command_execution');

  const AiCapability(this.wireName);

  @override
  final String wireName;
}

enum AiReadiness implements _WireValue {
  unverified('unverified'),
  unavailable('unavailable'),
  authenticationRequired('authentication_required'),
  accountLimited('account_limited'),
  permissionDenied('permission_denied'),
  ready('ready');

  const AiReadiness(this.wireName);

  @override
  final String wireName;
}

/// Stable reasons for automatic adapter selection. Eligibility alone grants
/// no permission to request provider work or act on a project.
enum AiEligibility implements _WireValue {
  eligible('eligible'),
  aiDisabled('ai_disabled'),
  offline('offline'),
  manualOnly('manual_only'),
  unverified('unverified'),
  unavailable('unavailable'),
  authenticationRequired('authentication_required'),
  accountLimited('account_limited'),
  permissionDenied('permission_denied'),
  missingCapability('missing_capability');

  const AiEligibility(this.wireName);

  @override
  final String wireName;
}

/// A versioned capability and readiness report supplied by a trusted adapter.
/// Use a stable adapter identifier, never a provider response or secret, as
/// the ID. A descriptor by itself must use [AiReadiness.unverified].
final class AiAdapterReport {
  AiAdapterReport({
    required this.id,
    required this.kind,
    required this.usesNetwork,
    required Iterable<AiCapability> capabilities,
    this.readiness = AiReadiness.unverified,
  }) : capabilities = Set.unmodifiable(capabilities) {
    if (_adapterId.stringMatch(id) != id) {
      throw const FormatException('Invalid AI adapter identifier.');
    }
    if (kind != AiAdapterKind.codingAgent &&
        this.capabilities.any(_executionCapabilities.contains)) {
      throw const FormatException(
        'Direct execution capabilities require a coding-agent adapter.',
      );
    }
  }

  /// Parses reports exchanged with trusted adapters. Errors intentionally
  /// omit raw fields and their values.
  factory AiAdapterReport.fromJson(Map<String, Object?> json) {
    if (json['schema_version'] is! int ||
        json['schema_version'] != schemaVersion) {
      throw const FormatException('Unsupported AI capability report version.');
    }
    final id = json['id'];
    final usesNetwork = json['uses_network'];
    final rawCapabilities = json['capabilities'];
    if (json.length != 6 ||
        id is! String ||
        usesNetwork is! bool ||
        rawCapabilities is! List) {
      throw const FormatException('Invalid AI capability report fields.');
    }
    final capabilities = rawCapabilities
        .map((value) => _readEnum(AiCapability.values, value))
        .toSet();
    if (capabilities.length != rawCapabilities.length) {
      throw const FormatException('Duplicate AI capability.');
    }
    return AiAdapterReport(
      id: id,
      usesNetwork: usesNetwork,
      capabilities: capabilities,
      kind: _readEnum(AiAdapterKind.values, json['kind']),
      readiness: _readEnum(AiReadiness.values, json['readiness']),
    );
  }

  static const schemaVersion = 1;
  static final _adapterId = RegExp(r'^[a-z][a-z0-9_-]{0,39}$');
  static const _executionCapabilities = {
    AiCapability.fileAccess,
    AiCapability.commandExecution,
  };

  final String id;
  final AiAdapterKind kind;
  final bool usesNetwork;
  final Set<AiCapability> capabilities;
  final AiReadiness readiness;

  Map<String, Object?> toJson() => {
    'schema_version': schemaVersion,
    'id': id,
    'kind': kind.wireName,
    'uses_network': usesNetwork,
    'capabilities': [
      for (final capability in AiCapability.values)
        if (capabilities.contains(capability)) capability.wireName,
    ],
    'readiness': readiness.wireName,
  };

  /// Evaluates a request against reported capabilities and local policy. This
  /// method performs no probes, makes no requests, and never selects an adapter.
  AiEligibility eligibility({
    required Set<AiCapability> requiredCapabilities,
    required bool noAi,
    required bool offline,
  }) {
    if (noAi) return AiEligibility.aiDisabled;
    if (kind == AiAdapterKind.manualHandoff) return AiEligibility.manualOnly;
    if (offline && usesNetwork) return AiEligibility.offline;
    return switch (readiness) {
      AiReadiness.unverified => AiEligibility.unverified,
      AiReadiness.unavailable => AiEligibility.unavailable,
      AiReadiness.authenticationRequired =>
        AiEligibility.authenticationRequired,
      AiReadiness.accountLimited => AiEligibility.accountLimited,
      AiReadiness.permissionDenied => AiEligibility.permissionDenied,
      AiReadiness.ready when !capabilities.containsAll(requiredCapabilities) =>
        AiEligibility.missingCapability,
      AiReadiness.ready => AiEligibility.eligible,
    };
  }
}

abstract interface class _WireValue {
  String get wireName;
}

T _readEnum<T extends _WireValue>(List<T> values, Object? input) {
  for (final value in values) {
    if (value.wireName == input) return value;
  }
  throw const FormatException('Invalid AI capability report value.');
}
