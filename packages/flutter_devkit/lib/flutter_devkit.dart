/// Local discovery, generation, inspection and verification services for
/// Flutter and Dart projects.
library;

export 'src/ai_capabilities.dart'
    show
        AiAdapterKind,
        AiAdapterReport,
        AiCapability,
        AiEligibility,
        AiReadiness;
export 'src/api_models.dart' show ApiModelService;
export 'src/architecture.dart' show ArchitectureService;
export 'src/build_info.dart' show version;
export 'src/changes.dart' show CreateFiles, WriteFailure;
export 'src/contract_catalog.dart' show ContractCatalog;
export 'src/contracts.dart' show ContractService;
export 'src/core_bindings.dart' show CoreBindings;
export 'src/core_snapshots.dart' show CoreSnapshots;
export 'src/create_journal.dart' show CreateJournal, CreateOperation;
export 'src/decisions.dart' show DecisionService;
export 'src/dependency_graph.dart' show DependencyGraph;
export 'src/dependency_impact.dart' show DependencyImpact;
export 'src/features.dart' show FeatureService;
export 'src/flutter_releases.dart' show FlutterReleaseCatalog;
export 'src/generation.dart' show GenerationService;
export 'src/guidance.dart' show GuidanceService;
export 'src/handoff.dart' show HandoffService;
export 'src/infrastructure.dart' show InfrastructureService;
export 'src/localization.dart' show LocalizationService;
export 'src/maintenance.dart' show MaintenanceService;
export 'src/mcp.dart' show McpServer, McpToolCall;
export 'src/mock_data.dart' show MockDataGenerator;
export 'src/profiles.dart' show ProfileCatalog;
export 'src/project.dart' show Project;
export 'src/security.dart' show ProjectChecks;
export 'src/workflows.dart' show WorkflowPlan;
