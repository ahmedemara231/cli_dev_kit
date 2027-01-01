import 'sdk_guidance_types.dart';

const _retrievedOn = '2026-12-01';
const _flutterRaw = 'https://raw.githubusercontent.com/flutter/flutter';
const _breakingChanges = 'https://docs.flutter.dev/release/breaking-changes';

const _patch3477 = SdkGuidanceSource(
  url: '$_flutterRaw/abaf9c523780a608bd46686fd5e53740a07077f8/CHANGELOG.md',
  retrievedOn: '2026-12-02',
  sha256: 'b45f155adf263cf5d4ef2bfa158d97e3b32c51ea3393f283a16b00c6fe9a1fdb',
);

/// Pinned 3.47.9 changelog that also documents earlier 3.47 hotfixes.
const flutter347HotfixVersion = '3.47.8';
const flutter347HotfixRevision = 'c197ca5199e9ee5661e865596c9c07294dfab51c';

const flutter347HotfixChangelog = SdkGuidanceSource(
  url: '$_flutterRaw/$flutter347HotfixRevision/CHANGELOG.md',
  retrievedOn: _retrievedOn,
  sha256: '643b3d7dd8a5a2b377b2f4f77ab024034e05cd574c23a7d1ca5f49d569427e09',
);
const _patch350 = SdkGuidanceSource(
  url: '$_flutterRaw/ae9b586f34a8443573f82ef57c3bf914a908cbf7/CHANGELOG.md',
  retrievedOn: _retrievedOn,
  sha256: '5f552d1210ff9cde59ac161e010ba74f7a9c3414ef6bc2a638da05851fb45173',
);
const flutter3502Revision = '7ba05ddf9b7af365a5d690bd7c42718d74a17a75';
const flutter3502Changelog = SdkGuidanceSource(
  url: '$_flutterRaw/$flutter3502Revision/CHANGELOG.md',
  retrievedOn: '2026-12-06',
  sha256: 'c8232d9541ba483997b19e933a38682cc22a63e3592d4530599a255848f83a25',
);
const _release350 = SdkGuidanceSource(
  url: 'https://docs.flutter.dev/release/release-notes/release-notes-3.50.0',
  retrievedOn: _retrievedOn,
  sha256: '844927e2c8ce448e42fd09a47d4d1c2174ec3236b35af6dcb394caa3d9183a17',
);
const _minor350 = SdkGuidanceSource(
  url: 'https://docs.flutter.dev/release/release-notes/release-notes-3.50.0.md',
  retrievedOn: '2026-12-02',
  sha256: 'f22704442121e7c6a45ad64cefbdfa5e7e6521a3e5e7c1bc0430a7eef06a5f67',
);
const _designLibraries = SdkGuidanceSource(
  url: '$_breakingChanges/material-ui-and-cupertino-ui.md',
  retrievedOn: _retrievedOn,
  sha256: '3d2eedaeab297e4fae482abb9a6724c82809f540d86044403c4a99645cc7b67b',
);
const _androidEngineFlags = SdkGuidanceSource(
  url: '$_breakingChanges/restrict-android-engine-flags-release-mode.md',
  retrievedOn: _retrievedOn,
  sha256: '2f68e1d937d698e3f19e90fa75a42ca03764dd2ecd228b0e744867740dc02bbe',
);
const _androidEntrypoints = SdkGuidanceSource(
  url: '$_breakingChanges/stricter-android-entrypoint-intent-verification.md',
  retrievedOn: _retrievedOn,
  sha256: '81a409a0104e68f98d3474faed0930997118561145dd87a5f12061714a50857f',
);
const _softHyphens = SdkGuidanceSource(
  url: '$_breakingChanges/soft-hyphen-rendering.md',
  retrievedOn: _retrievedOn,
  sha256: '0501276b8f49609f06241140995c5ce1f5dff8f334868299083e6d93d6f0e47b',
);
const _webSafeArea = SdkGuidanceSource(
  url: '$_breakingChanges/viewport-fit-cover-safe-area.md',
  retrievedOn: _retrievedOn,
  sha256: 'd26e979f5e0c621b623015cbb2e46b15609003fe1b222fd9771a8c4a91d5e286',
);
const _widgetSpanRtl = SdkGuidanceSource(
  url: '$_breakingChanges/widgetspan-rtl-bidi-order.md',
  retrievedOn: _retrievedOn,
  sha256: '00024f7122ceece993c8a470c7adc6a46a881f97a7889f298c688787fef1f91a',
);

/// Reviewed findings keyed by the exact stable Flutter release.
const flutterGuidanceData = <String, List<SdkGuidanceFinding>>{
  '3.47.7': [
    SdkGuidanceFinding(
      id: 'flutter_3477_ios_accessibility',
      category: 'compatibility_fix',
      summary:
          'Fixes iOS OverlayPortal accessibility frame placement for VoiceOver '
          'and XCUITest, and fixes VoiceOver focus in ReorderableListView.',
      source: flutter347HotfixChangelog,
      section: 'Flutter 3.47 Changes / 3.47.7 (182604, 100946)',
    ),
  ],
  '3.47.8': [
    SdkGuidanceFinding(
      id: 'flutter_3478_dart_certificate_security',
      category: 'dependency',
      summary:
          'Bundles Dart 3.13.7 certificate security updates, including updated '
          'BoringSSL and the updatable Android 14+ Conscrypt root store. The '
          'advisory recommends upgrading and rebuilding shipped Android, '
          'Windows, and Linux apps.',
      source: flutter347HotfixChangelog,
      section: 'Flutter 3.47 Changes / 3.47.8 / Security advisory GHSA-frr6-h895-5pxp',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3478_flutter_tool_crashes',
      category: 'toolchain',
      summary:
          'Fixes crashes involving existing or broken desktop plugin symlinks '
          'and focus or layer tree dumps during isolate startup or teardown.',
      source: flutter347HotfixChangelog,
      section: 'Flutter 3.47 Changes / 3.47.8 (190235, 192934)',
    ),
  ],
  '3.47.9': [
    SdkGuidanceFinding(
      id: 'flutter_3479_windows_path_diagnostics',
      category: 'toolchain',
      summary:
          'Reports Windows path and command length errors as actionable tool '
          'failures instead of uncaught exceptions.',
      source: flutter347HotfixChangelog,
      section: 'Flutter 3.47 Changes / 3.47.9 (194570)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3479_native_assets_workspaces',
      category: 'compatibility_fix',
      summary:
          'Fixes native asset compilation during flutter test in Pub '
          'workspaces, monorepos, or symlinked directories on all platforms.',
      source: flutter347HotfixChangelog,
      section: 'Flutter 3.47 Changes / 3.47.9 (192933)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3479_extensible_context_menu',
      category: 'optional_modernization',
      summary:
          'Adds extensible ContextMenuButtonKind for custom text selection '
          'menu actions, where exhaustive switches on ContextMenuButtonType '
          'otherwise make new actions difficult to support.',
      source: flutter347HotfixChangelog,
      section: 'Flutter 3.47 Changes / 3.47.9 (193527)',
    ),
  ],
  '3.50.0': [
    SdkGuidanceFinding(
      id: 'flutter_3500_design_libraries_deprecation',
      category: 'deprecation',
      summary:
          'Deprecates the in-framework Material and Cupertino widget '
          'libraries. The independently versioned material_ui and '
          'cupertino_ui packages were introduced as opt-ins in Flutter 3.47.',
      source: _designLibraries,
      section: 'Summary and Background',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_standalone_design_packages',
      category: 'optional_modernization',
      summary:
          'The migration guide offers a reviewed switch to standalone '
          'material_ui and cupertino_ui imports and dependencies. Check '
          'ambiguous imports and localization delegate selection if adopting them.',
      source: _designLibraries,
      section: 'Migration guide / Automated migration with dart fix',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_standalone_gen_l10n_delegates',
      category: 'required_compatibility',
      summary:
          'Apps combining the standalone design libraries with Flutter 3.50 '
          'gen-l10n need to review generated delegates. The guide recommends '
          'combining the app delegate with delegates from the standalone '
          'libraries to support non-English locales.',
      source: _designLibraries,
      section: 'Migration guide / Apps that use gen-l10n',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_standalone_create_templates',
      category: 'dependency',
      summary:
          'The shared Flutter app scaffold uses material_ui ^1.1.0 for '
          'normal and empty app templates. Generated app entrypoints and the '
          'standard widget test import the standalone library. Plugin '
          'example apps reuse the shared scaffold.',
      source: _release350,
      section: 'What\'s changed / Migrate flutter create templates to material_ui (192947)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_android_release_engine_flags',
      category: 'native_configuration',
      summary:
          'Android release builds read engine configuration from the compiled '
          'manifest or startup configuration and ignore flags in intent extras. '
          'Runners passing flags to prebuilt release APKs must review their '
          'launch configuration.',
      source: _androidEngineFlags,
      section: 'Description of change and Migration guide',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_android_entrypoint_verification',
      category: 'native_configuration',
      summary:
          'The Android release embedder verifies intent senders before using '
          'routing, entrypoint, and cached-engine extras. Review affected launch '
          'flows and ensure supported deep links match manifest intent filters.',
      source: _androidEntrypoints,
      section: 'Description of change and Migration guide',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_android_gradle_plugin_minimum',
      category: 'toolchain',
      summary:
          'Raises the minimum Android Gradle Plugin version to 9.1.1. '
          'Check existing Android builds against the new minimum.',
      source: _release350,
      section: 'What\'s changed / Raise Minimum Version to AGP 9.1.1 (193813)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_experimental_linux_window_registration_and_popup_controllers',
      category: 'unverified_issue',
      summary:
          'The internal LinuxWindowRegistrar lets custom Linux window owners '
          'register native windows and views by view ID so child windows can '
          'find them. Popup controllers share platform operations through '
          'BaseWindowControllerLinux in the tagged SDK. This windowing feature '
          'is experimental and opt-in on master.',
      source: _minor350,
      section: 'Framework (188917, 189189)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_web_font_change_notification_await',
      category: 'compatibility_fix',
      summary:
          'The Flutter web implementation of loadFontFromList awaits the '
          'font-change notification after loading the font bytes.',
      source: _minor350,
      section: 'Framework (189198)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_text_style_nan_height_assertions',
      category: 'compatibility_fix',
      summary:
          'Debug assertions reject NaN heights passed to the TextStyle '
          'constructor or TextStyle.getParagraphStyle before text layout.',
      source: _minor350,
      section: 'Framework (186617)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_web_text_field_focus_across_tab_switches',
      category: 'compatibility_fix',
      summary:
          'Keeps the Flutter web text input connection alive when a browser tab '
          'is backgrounded, allowing a focused field to regain focus when the '
          'tab is shown again.',
      source: _minor350,
      section: 'Framework (188738)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_experimental_window_scope_updates_and_destruction',
      category: 'unverified_issue',
      summary:
          'In experimental desktop windowing, WindowScope compares snapshots of '
          'controller properties and notifies dependents when their tracked '
          'values change. BaseWindowController.isDestroyed reports native '
          'window destruction, and WindowScope exposes isDestroyedOf and '
          'maybeIsDestroyedOf for descendants.',
      source: _minor350,
      section: 'Framework (189208, 189061)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_android_platform_view_golden_synchronization',
      category: 'unverified_issue',
      summary:
          'Waits for the native Android platform view to draw before taking '
          'golden screenshots in the Flutter repository hardware smoke tests.',
      source: _minor350,
      section: 'Framework (189151)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_hook_record_use_dependency_roll',
      category: 'dependency',
      summary:
          'Updates Flutter’s hook tooling to the record_use 1.x series and uses '
          'a compatible version range in the record_use integration fixture.',
      source: _minor350,
      section: 'Framework (189366)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_zero_size_widget_tests',
      category: 'unverified_issue',
      summary:
          'Adds Flutter repository zero-size coverage for scrolling, selection, '
          'SafeArea and semantics widgets.',
      source: _minor350,
      section: 'Framework (185187)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_impeller_playground_render_coverage',
      category: 'unverified_issue',
      summary:
          'Makes Flutter repository Impeller Playground tests render at least '
          'one frame per test and allows golden generation from '
          'impeller_unittests.',
      source: _minor350,
      section: 'Framework (188889)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_scroll_semantics_test_imports',
      category: 'unverified_issue',
      summary:
          'Removes Material imports from Flutter’s scrollable semantics and '
          'selectable-region context-menu tests.',
      source: _minor350,
      section: 'Framework (186611)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_gesture_arena_rejected_eager_winner',
      category: 'compatibility_fix',
      summary:
          'Clears the eager winner when a gesture arena member accepts and then '
          'rejects before the arena closes, allowing the remaining recognizers '
          'to resolve the gesture.',
      source: _minor350,
      section: 'Framework (187008)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_render_object_attachment_and_widget_tester_animation_contracts',
      category: 'required_compatibility',
      summary:
          'Marks RenderObject.attached as nonvirtual. Custom render objects '
          'manage attachment through attach and detach. '
          'WidgetTester.hasRunningAnimations requires both a scheduled frame '
          'and pending transient callbacks.',
      source: _minor350,
      section: 'Framework (186832)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_cupertino_magnifier_sample_paths',
      category: 'unverified_issue',
      summary:
          'Relocates Cupertino magnifier examples and their tests to the '
          'Cupertino directory in Flutter’s API samples.',
      source: _minor350,
      section: 'Framework (188876)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_overlapping_drag_targets',
      category: 'compatibility_fix',
      summary:
          'Lets a lower DragTarget enter and accept a drag when the pointer '
          'moves into an overlapping region and the upper target has rejected '
          'the drag.',
      source: _minor350,
      section: 'Framework (188979)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_value_key_type_literal_simplification',
      category: 'unverified_issue',
      summary:
          'Simplifies the internal type comparison in ValueKey.toString using a '
          'generic type literal directly.',
      source: _minor350,
      section: 'Framework (189291)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_raw_image_blend_mode',
      category: 'optional_modernization',
      summary:
          'RawImage and RenderImage accept a blendMode that controls how the '
          'image is composited onto the canvas. Both default to '
          'BlendMode.srcOver.',
      source: _minor350,
      section: 'Framework (185938)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_ios_semantics_bridge_lifetime',
      category: 'compatibility_fix',
      summary:
          'Guards iOS semantics callbacks when UIKit or VoiceOver retains an '
          'accessibility object after its Flutter accessibility bridge has been '
          'torn down.',
      source: _minor350,
      section: 'Framework (189630)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_android_email_otp_autofill_hint',
      category: 'optional_modernization',
      summary:
          'Adds AutofillHints.emailOTPCode for fields expecting one-time codes '
          'sent by email. The Android embedder passes the corresponding email '
          'OTP autofill hint to the platform.',
      source: _minor350,
      section: 'Framework (188123)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_widgets_scroll_cache_extent_export',
      category: 'optional_modernization',
      summary:
          'Exports ScrollCacheExtent through package:flutter/widgets.dart so '
          'widgets-layer callers can use the type from that import.',
      source: _minor350,
      section: 'Framework (189483)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_drag_test_independence',
      category: 'unverified_issue',
      summary:
          'Lets Flutter’s repository draggable tests use automatically assigned '
          'pointer IDs and removes their test-order restriction.',
      source: _minor350,
      section: 'Framework (186898)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_stack_trace_package_async_gap_parsing',
      category: 'compatibility_fix',
      summary:
          'Treats the async-gap marker emitted by package:stack_trace as an '
          'asynchronous suspension, preventing stack parsing assertions in '
          'utilities such as debugPrintStack.',
      source: _minor350,
      section: 'Framework (185791)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_stretching_overscroll_controller_cleanup',
      category: 'compatibility_fix',
      summary:
          'Cleans up only the active stretch animation controller when '
          'overscroll animation completes, preventing null dereferences and '
          'double disposal after replacement or disposal.',
      source: _minor350,
      section: 'Framework (189667)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_flutter_test_widgets_app_export',
      category: 'optional_modernization',
      summary:
          'Moves the TestWidgetsApp test helper into flutter_test and exports '
          'it from package:flutter_test/flutter_test.dart.',
      source: _minor350,
      section: 'Framework (189435)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_box_decoration_custom_border_interpolation',
      category: 'compatibility_fix',
      summary:
          'BoxDecoration animations support custom BoxBorder subclasses through '
          'BoxBorder.lerp. Custom borders can return a BoxBorder from lerpFrom '
          'or lerpTo. When neither hook supplies a result, interpolation '
          'switches borders at the midpoint. Border and BorderDirectional keep '
          'their specialized interpolation.',
      source: _minor350,
      section: 'Framework (186348)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_ios_embedder_unused_parameters_cleanup',
      category: 'unverified_issue',
      summary:
          'Removes unused iOS engine and platform view parameters and no-op '
          'accessibility overrides after iOS thread-merged operation became '
          'mandatory.',
      source: _minor350,
      section: 'Framework (189754)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_overlay_portal_layout_builder_sample',
      category: 'optional_modernization',
      summary:
          'Adds an OverlayPortal.overlayChildLayoutBuilder sample that '
          'transforms the trigger’s bounds into overlay coordinates and places '
          'the overlay content below the trigger.',
      source: _minor350,
      section: 'Framework (188930)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_general_dialog_route_barrier_builder',
      category: 'optional_modernization',
      summary:
          'showGeneralDialog and RawDialogRoute accept an optional '
          'RouteBarrierBuilder. The callback receives the default modal barrier '
          'and its animation, color, label and dismissibility, allowing callers '
          'to wrap the barrier and retain its built-in gestures and semantics.',
      source: _minor350,
      section: 'Framework (187992)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_android_engine_embedding_test_assertions',
      category: 'unverified_issue',
      summary:
          'Cleans up assertions and expected-value ordering in Flutter’s '
          'Android engine and embedding tests.',
      source: _minor350,
      section: 'Framework (189276)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_directional_focus_history_reset',
      category: 'compatibility_fix',
      summary:
          'Clears directional focus traversal history when focus changes '
          'outside directional navigation, such as after a direct focus '
          'request. Reversing arrow-key navigation then uses the new focus '
          'position.',
      source: _minor350,
      section: 'Framework (187957)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_selectable_region_sample_super_parameters',
      category: 'unverified_issue',
      summary:
          'Uses a super parameter in the SelectableRegion API sample '
          'constructor.',
      source: _minor350,
      section: 'Framework (186194)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_experimental_window_manager_and_controller_names',
      category: 'unverified_issue',
      summary:
          'In the experimental desktop windowing API, WindowManager sits above '
          'the app widgets so top-level windows can have separate app and focus '
          'trees. RegularWindow types become Window types and the '
          'sizedToContent factories become shrinkWrap. The windowing feature '
          'requires opting in on Flutter’s main channel.',
      source: _minor350,
      section: 'Framework (188866, 189363)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_impeller_gles_io_context_program_setup',
      category: 'compatibility_fix',
      summary:
          'Impeller’s OpenGL ES backend can compile and link graphics programs '
          'through the shared I/O context, allowing program setup to run off '
          'the rendering thread.',
      source: _minor350,
      section: 'Framework (185723)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_git_worktree_rebase_guide',
      category: 'unverified_issue',
      summary:
          'Adds a Flutter contributor guide for managing Git worktrees and '
          'rebasing development branches.',
      source: _minor350,
      section: 'Framework (189992)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_vector_math_dependency_rolls',
      category: 'dependency',
      summary:
          'These rolls raise the vector_math constraints in flutter, '
          'flutter_test and the repository workspace through 2.4.1 and 2.4.2. '
          'The 3.50.0 tag uses ^2.4.3 for the SDK package constraints and '
          'resolves vector_math 2.4.3 in the repository lockfile.',
      source: _minor350,
      section: 'Framework (189872, 190259)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_macos_arm_golden_shards',
      category: 'unverified_issue',
      summary:
          'Moves the macOS library, Impeller and widget framework golden-test '
          'shards to arm64 CI workers.',
      source: _minor350,
      section: 'Framework (189465)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_scrollable_semantics_test_isolation',
      category: 'unverified_issue',
      summary:
          'Scopes each SemanticsTester to its own scrollable semantics test so '
          'the tests can run independently.',
      source: _minor350,
      section: 'Framework (189800)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_two_dimensional_test_super_parameter',
      category: 'unverified_issue',
      summary:
          'Uses a super parameter in the two-dimensional scrolling test '
          'utilities.',
      source: _minor350,
      section: 'Framework (189957)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_driver_extension_test_shuffle',
      category: 'unverified_issue',
      summary:
          'Enables shuffled execution for the repository’s flutter_driver '
          'extension tests and mocks the flutter.process method channel in '
          'those tests.',
      source: _minor350,
      section: 'Framework (187559)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_tree_sliver_first_node_animation_clipping',
      category: 'compatibility_fix',
      summary:
          'TreeSliver clips the first expanding or collapsing node’s children '
          'at that node’s trailing edge, preventing the children from painting '
          'over their parent during the animation.',
      source: _minor350,
      section: 'Framework (188626)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_custom_scroll_view_sliver_use_case_docs',
      category: 'optional_modernization',
      summary:
          'Clarifies how CustomScrollView combines lists, grids and expanding '
          'headers in one scrollable and how SliverToBoxAdapter includes a '
          'box-layout widget.',
      source: _minor350,
      section: 'Framework (189692)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_web_selectable_region_context_menu_lifecycle',
      category: 'compatibility_fix',
      summary:
          'On web, SelectableRegion attaches its context-menu client when '
          'focused and detaches that client on focus loss and disposal, '
          'including after the browser context-menu setting changes. This '
          'avoids stale selection delegates on right-click during route '
          'transitions.',
      source: _minor350,
      section: 'Framework (189587)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_decoration_hit_test_and_physical_shadow_work',
      category: 'compatibility_fix',
      summary:
          'BoxDecoration uses squared distances for circular hit tests. '
          'RenderPhysicalModel builds the shadow path only when it paints an '
          'elevated shadow.',
      source: _minor350,
      section: 'Framework (187891)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_inspector_generalized_widget_creation_location',
      category: 'toolchain',
      summary:
          'Moves the widget inspector’s creation-location tracking to the '
          'shared Dart CreationLocation API and uses the generalized '
          'creation-location option when invoking the frontend compiler.',
      source: _minor350,
      section: 'Framework (189725)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_nested_scroll_view_sample_desktop_scrollbars',
      category: 'optional_modernization',
      summary:
          'The NestedScrollView tab sample disables default inner scrollbars '
          'through ScrollConfiguration. This avoids a desktop scrollbar '
          'assertion when the shared inner controller temporarily has multiple '
          'scroll positions during a tab transition.',
      source: _minor350,
      section: 'Framework (186993)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_flutter_test_cross_imports',
      category: 'unverified_issue',
      summary:
          'Updates flutter_test’s own tests, test-fix fixtures and repository '
          'tooling to comply with rules on cross-importing test files.',
      source: _minor350,
      section: 'Framework (189265)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_proxy_box_absent_dry_baseline',
      category: 'compatibility_fix',
      summary:
          'RenderProxyBoxMixin returns the child’s dry baseline directly, '
          'including null when the child has no baseline. This avoids an '
          'assertion for baseline layout cases such as a baseline-aligned '
          'WidgetSpan wrapping Semantics.',
      source: _minor350,
      section: 'Framework (189723)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_shape_border_hit_test_fast_paths',
      category: 'optional_modernization',
      summary:
          'ShapeBorder.hitTest checks the outer boundary. Its default uses '
          'getOuterPath, and built-in shapes can use geometric fast paths for '
          'hit testing.',
      source: _minor350,
      section: 'Framework (187962)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_layers_example_material_ui',
      category: 'unverified_issue',
      summary:
          'Moves the Flutter repository layers example to the standalone '
          'material_ui package.',
      source: _minor350,
      section: 'Framework (190237)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_text_selection_handle_direction',
      category: 'compatibility_fix',
      summary:
          'Determines the start and end handle orientation from the writing '
          'direction at the selection endpoints. iOS keeps handle orientation '
          'aligned with the text field direction.',
      source: _minor350,
      section: 'Framework (179928)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_media_query_reduce_motion',
      category: 'optional_modernization',
      summary:
          'MediaQuery exposes the platform Reduce Motion setting as its own '
          'aspect through reduceMotionOf and maybeReduceMotionOf. Custom '
          'animation code can observe it independently of disableAnimations.',
      source: _minor350,
      section: 'Framework (190287)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_web_semantics_grouped_autofill',
      category: 'compatibility_fix',
      summary:
          'Keeps the full AutofillGroup represented in the browser form while '
          'semantics mode is active, so values autofilled into nonfocused '
          'fields reach Flutter as well.',
      source: _minor350,
      section: 'Framework (187108)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_ios_metal_renderer_selection_cleanup',
      category: 'unverified_issue',
      summary:
          'Uses Metal explicitly for Flutter repository iOS rendering tests and '
          'removes the engine\'s obsolete iOS rendering API selection code. The '
          'shipped iOS renderer uses Metal.',
      source: _minor350,
      section: 'Framework (190422, 190636)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_icon_tree_shaker_record_use',
      category: 'dependency',
      summary:
          'Migrates Flutter\'s icon tree shaker to package:record_use and adds '
          'the SDK tool dependency on record_use 1.0.0 in the upstream change.',
      source: _minor350,
      section: 'Framework (190225)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_windows_impeller_text_gamma',
      category: 'compatibility_fix',
      summary:
          'Adjusts the Windows Impeller glyph coverage correction to more '
          'closely match Skia\'s perceived text weight and edge sharpness.',
      source: _minor350,
      section: 'Framework (190477)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_windows_experimental_window_destroy_notification',
      category: 'compatibility_fix',
      summary:
          'For experimental Win32 desktop windows, forwards native destruction '
          'to the Dart controllers before clearing the window message callback '
          'and guards later controller calls against destroyed windows.',
      source: _minor350,
      section: 'Framework (185807)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_widgets_localizations_spanish_spain',
      category: 'dependency',
      summary:
          'Refreshes bundled Widgets localizations, with an explicit Spanish '
          '(Spain) bundle for translated reorder and search messages.',
      source: _minor350,
      section: 'Framework (190503)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_render_proxy_box_default_optional_baseline',
      category: 'compatibility_fix',
      summary:
          'RenderProxyBoxMixin delegates dry and actual baseline queries to its '
          'child and returns null when no child baseline is available.',
      source: _minor350,
      section: 'Framework (190269)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_widgets_api_sample_locations',
      category: 'unverified_issue',
      summary:
          'Moves widgets API samples out of the Material example directory in '
          'the Flutter repository.',
      source: _minor350,
      section: 'Framework (189532)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_skwasm_thread_local_glyph_caches',
      category: 'toolchain',
      summary:
          'Uses thread-local Skia glyph strike caches in skwasm and coordinates '
          'the resource-cache limit with its render worker.',
      source: _minor350,
      section: 'Framework (190048)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_framework_documentation_and_comment_cleanup',
      category: 'unverified_issue',
      summary:
          'Repairs the PrimaryScrollController.maybeOf documentation reference, '
          'documents the State.didChangeDependencies super-call order, and '
          'removes obsolete Offset formatting comments.',
      source: _minor350,
      section: 'Framework (190386, 185945, 190138)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_focus_order_dot_shorthand',
      category: 'optional_modernization',
      summary:
          'FocusOrder exposes lexical and numeric named factories for use '
          'through Dart dot shorthand when the context supplies the FocusOrder '
          'type.',
      source: _minor350,
      section: 'Framework (190062)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_android_embedding_numeric_password',
      category: 'toolchain',
      summary:
          'Maps a numeric password request on Flutter\'s Android text input '
          'channel to Android\'s TYPE_NUMBER_VARIATION_PASSWORD keyboard '
          'variation. The framework constructor is documented separately.',
      source: _minor350,
      section: 'Framework (190207)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_web_selectable_region_scope_on_menu_changes',
      category: 'compatibility_fix',
      summary:
          'Preserves SelectableRegion\'s state and selection scope when the '
          'browser context-menu setting rebuilds its desktop Web wrapper.',
      source: _minor350,
      section: 'Framework (186553)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_debug_semantics_tree_service_extension',
      category: 'optional_modernization',
      summary:
          'Registers the debug ext.flutter.accessibility.getSemanticsTree VM '
          'service extension. With semantics enabled, it returns the semantics '
          'tree from the first render view that has a SemanticsOwner.',
      source: _minor350,
      section: 'Framework (189635)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_hero_geometry_during_navigator_resize',
      category: 'compatibility_fix',
      summary:
          'Positions an in-flight Hero from its animation rectangle so a '
          'Navigator resize does not unexpectedly change the Hero geometry.',
      source: _minor350,
      section: 'Framework (190025)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_engine_and_widget_test_maintenance',
      category: 'unverified_issue',
      summary:
          'Adds an engine text-rendering golden and updates Flutter repository '
          'binding, inherited-widget and accessibility-window tests for '
          'isolated setup and shared test imports.',
      source: _minor350,
      section: 'Framework (190678, 188963, 190650)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_tool_redirect_documentation',
      category: 'unverified_issue',
      summary:
          'Updates the Flutter repository contributor instructions for adding a '
          'Flutter tool documentation redirect.',
      source: _minor350,
      section: 'Framework (190324)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_navigator_pop_until_with_result',
      category: 'compatibility_fix',
      summary:
          'Navigator.popUntilWithResult checks whether the route it is popping '
          'handles the pop internally, so the last route actually popped '
          'receives the result even when the destination route itself handles '
          'local history.',
      source: _minor350,
      section: 'Framework (190596)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_web_ios_caret_drag_keyboard',
      category: 'compatibility_fix',
      summary:
          'The original Web caret-drag fix was reverted and relanded in PR '
          '190942 at publisher line 198. The released Web engine briefly defers '
          'transient input blur on iOS Safari so native caret or selection '
          'drags keep the text connection and keyboard open when focus returns.',
      source: _minor350,
      section: 'Framework (190014, 190926)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_windows_text_shadow_benchmark',
      category: 'unverified_issue',
      summary:
          'Adds a Windows text-shadow performance benchmark to Flutter '
          'Devicelab and generates the Windows runner for macrobenchmarks when '
          'the benchmark task runs.',
      source: _minor350,
      section: 'Framework (190861, 190932)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_translucent_hit_test_event_order_documentation',
      category: 'unverified_issue',
      summary:
          'Documents that a descendant receives a shared pointer event before '
          'its translucent ancestor and typically enters the gesture arena '
          'first.',
      source: _minor350,
      section: 'Framework (190163)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_android_process_text_background_queue',
      category: 'compatibility_fix',
      summary:
          'Runs Android ProcessText channel handling and text-action lookups on '
          'a background task queue. It posts activity launches and tracks their '
          'result requests on the main thread.',
      source: _minor350,
      section: 'Framework (189823)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_accessibility_assessment_batch',
      category: 'unverified_issue',
      summary:
          'Adds a batch of Material control examples and tests to Flutter\'s '
          'repository accessibility assessment app for VPAT work. The app was '
          'removed later in the same release cycle by PR 193671.',
      source: _minor350,
      section: 'Framework (189042)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_debug_accessibility_inspector_service_response_maps',
      category: 'compatibility_fix',
      summary:
          'Returns mutable empty response maps from the debug '
          'AccessibilityInspector enableSemantics and disposeSemantics service '
          'extensions.',
      source: _minor350,
      section: 'Framework (190888)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_raw_tooltip_animation_style_updates',
      category: 'compatibility_fix',
      summary:
          'RawTooltip refreshes its show and hide durations and curves when '
          'AnimationStyle changes. A supplied reverseCurve applies when hiding '
          'from the fully shown state. Dismissal during the show animation '
          'continues along the show curve.',
      source: _minor350,
      section: 'Framework (190889)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_impeller_text_shadow_content_cache',
      category: 'toolchain',
      summary:
          'Impeller keys eligible blurred text shadows by glyph and font '
          'content together with scale, blur and color, allowing separate text '
          'frames with matching content and settings to reuse cached shadows.',
      source: _minor350,
      section: 'Framework (190681)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_toggleable_radial_reaction_duration',
      category: 'compatibility_fix',
      summary:
          'ToggleableStateMixin uses reactionAnimationDuration when '
          'initializing the radial reaction controller and uses 100 ms when the '
          'getter returns null.',
      source: _minor350,
      section: 'Framework (190857)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_analyzer_plugin_reland',
      category: 'toolchain',
      summary:
          'Relands flutter_analyzer_plugin for custom diagnostics in Flutter '
          'SDK repository subpackages. Generated app and package templates use '
          'flutter_lints.',
      source: _minor350,
      section: 'Framework (191022)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_analyzer_plugin_internal_import_rules',
      category: 'toolchain',
      summary:
          'Moves the SDK repository check for recursive framework imports and '
          'restricted package:meta imports into the analyzer plugin\'s '
          'no_bad_imports_in_flutter rule.',
      source: _minor350,
      section: 'Framework (191036)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_analyzer_plugin_test_rules',
      category: 'toolchain',
      summary:
          'Moves the Flutter repository\'s checks for skip-justification '
          'comments and integration-test timeouts into flutter_analyzer_plugin.',
      source: _minor350,
      section: 'Framework (191038)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_flutter_test_widgets_app_initial_routes',
      category: 'optional_modernization',
      summary:
          'Migrates Flutter\'s navigator restoration tests to shared '
          'widget-layer helpers and adds TestWidgetsApp.onGenerateInitialRoutes '
          'so flutter_test callers can supply an initial route list generator.',
      source: _minor350,
      section: 'Framework (190996)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_ios_ui_driver_simulator_jobs',
      category: 'unverified_issue',
      summary:
          'Moves Flutter Devicelab iOS UI driver, frame-number, keyboard-resize '
          'and text-field jobs to iOS simulators on Mac hosts.',
      source: _minor350,
      section: 'Framework (190679)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_analyzer_plugin_golden_test_tags',
      category: 'toolchain',
      summary:
          'Moves the Flutter repository\'s reduced-test-set tag validation for '
          'framework golden tests into flutter_analyzer_plugin.',
      source: _minor350,
      section: 'Framework (191122)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_box_constraints_overshoot_normalization',
      category: 'compatibility_fix',
      summary:
          'BoxConstraints.lerp normalizes interpolated constraints, including '
          'interpolation with a null endpoint, so overshooting animation values '
          'produce nonnegative, ordered bounds.',
      source: _minor350,
      section: 'Framework (190971)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_license_entry_crlf_paragraphs',
      category: 'compatibility_fix',
      summary:
          'LicenseEntryWithLineBreaks strips the carriage return from CRLF line '
          'endings so paragraph text is parsed as it is with LF.',
      source: _minor350,
      section: 'Framework (189336)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_analyzer_plugin_link_syntax',
      category: 'toolchain',
      summary:
          'Moves Flutter repository validations for GitHub issue creation links '
          'and repository links into flutter_analyzer_plugin.',
      source: _minor350,
      section: 'Framework (191127)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_analyzer_legacy_private_lints_cleanup',
      category: 'toolchain',
      summary:
          'Removes Flutter\'s legacy custom rule runner and the private-lints '
          'step from dev/bots/analyze.dart after the migration to analyzer '
          'plugin diagnostics.',
      source: _minor350,
      section: 'Framework (191128)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_widget_of_the_week_api_videos',
      category: 'unverified_issue',
      summary:
          'Adds Widget of the Week videos to API documentation for widgets '
          'including Semantics, Expansible, RawMagnifier, NestedScrollView, '
          'OverlayPortal and SliverFillViewport.',
      source: _minor350,
      section: 'Framework (191070)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_text_input_type_numeric_password',
      category: 'optional_modernization',
      summary:
          'TextInputType.numberWithOptions(password: true) requests the '
          'numeric-password keyboard variation on Android only. EditableText '
          'also uses the flag to disable spell checking. Text masking is '
          'controlled by obscureText.',
      source: _minor350,
      section: 'Framework (190637)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_dirty_view_rendering_revert',
      category: 'unverified_issue',
      summary:
          'The change to render only views that need updates was reverted. '
          'PR 192128 relanded it, and PR 193360 reverted the reland. The '
          '3.50.0 renderer composites all registered views when sending '
          'a frame to the engine.',
      source: _minor350,
      section: 'Framework (179874, 191252)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_unused_html_canvas_element_declaration',
      category: 'unverified_issue',
      summary:
          'Removes the unused HTMLCanvasElement JS interop declaration from '
          'the framework\'s internal web library.',
      source: _minor350,
      section: 'Framework (191165)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_resize_image_logical_cache_size',
      category: 'optional_modernization',
      summary:
          'ResizeImage.useLogicalSize is an opt-in to interpret cache '
          'dimensions as logical pixels and scale them by the image '
          'configuration\'s device pixel ratio. Image and FadeInImage '
          'constructors with cache dimensions expose useLogicalCacheSize. '
          'Physical pixel sizing is the default.',
      source: _minor350,
      section: 'Framework (184549)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_box_shadow_paint_cache_revert',
      category: 'unverified_issue',
      summary:
          'Flutter reverted the BoxShadow paint cache in '
          '_BoxDecorationPainter. The 3.50.0 painter still calls '
          'BoxShadow.toPaint for each shadow during painting.',
      source: _minor350,
      section: 'Framework (190194, 191346)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_linux_popup_tooltip_initial_placement_revert',
      category: 'unverified_issue',
      summary:
          'Flutter reverted the experimental Linux popup and tooltip change '
          'that deferred showing the window until content sizing. The 3.50.0 '
          'controllers show these windows from their first-frame callbacks.',
      source: _minor350,
      section: 'Framework (189994, 191498)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_fuchsia_touch_source_migration_revert',
      category: 'unverified_issue',
      summary:
          'Flutter reverted the Fuchsia pointer injection migration to '
          'TouchSource. The 3.50.0 Fuchsia embedder retains its '
          'PointerInjectorDelegate platform message path.',
      source: _minor350,
      section: 'Framework (190855, 191509)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_design_package_triage_docs',
      category: 'unverified_issue',
      summary:
          'Updates Flutter repository team links, triage guidance and '
          'GitHub labeling for the standalone material_ui and cupertino_ui '
          'packages.',
      source: _minor350,
      section: 'Framework (191231)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_actions_handler_typed_lookup',
      category: 'compatibility_fix',
      summary:
          'Actions.handler<T> passes both T and the supplied intent to '
          'Actions.maybeFind<T>, so it can find an action registered for the '
          'specific intent and return a callback when that action is enabled.',
      source: _minor350,
      section: 'Framework (191052)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_sliver_clip_widgets',
      category: 'optional_modernization',
      summary:
          'Adds SliverClipRect and SliverClipRRect to clip a child sliver '
          'with a rectangle or rounded rectangle. Both accept custom '
          'clippers and clipOverlap settings for pinned slivers. The '
          'corresponding render objects are exported by flutter/rendering.dart.',
      source: _minor350,
      section: 'Framework (179003)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_service_extension_response_fields',
      category: 'required_compatibility',
      summary:
          'BindingBase.registerServiceExtension serializes the callback map '
          'directly as the successful result. Clients that assumed Flutter '
          'would supply type and method fields must handle their absence.',
      source: _minor350,
      section: 'Framework (190946)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_web_decoration_image_lerp_test_history',
      category: 'unverified_issue',
      summary:
          'Flutter reverted the initial re-enable of Web decoration image '
          'lerp tests. PR 191435 subsequently enabled those tests using '
          'precacheTestImage, as seen in the 3.50.0 test sources.',
      source: _minor350,
      section: 'Framework (191426, 191462)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_sliver_fill_remaining_overscroll_extent',
      category: 'compatibility_fix',
      summary:
          'SliverFillRemaining with fillOverscroll stretches its child '
          'far enough to reach the viewport edge during trailing overscroll '
          'and uses the actual child size to position it on reversed axes.',
      source: _minor350,
      section: 'Framework (191236)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_json_message_codec_utf8',
      category: 'toolchain',
      summary:
          'JSONMessageCodec encodes directly to UTF-8 JSON and uses a fused '
          'UTF-8 and JSON decoder that respects the ByteData view bounds.',
      source: _minor350,
      section: 'Framework (190529)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_android_platform_view_first_layout',
      category: 'compatibility_fix',
      summary:
          'RenderAndroidView waits for layout before sending size or offset '
          'updates to the platform view, including when a controller changes '
          'during a route transition.',
      source: _minor350,
      section: 'Framework (190895)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_text_editing_controller_formatter_documentation',
      category: 'unverified_issue',
      summary:
          'Documents that programmatic TextEditingController updates bypass '
          'input formatters. Code that needs formatting for programmatic '
          'values applies it before updating the controller.',
      source: _minor350,
      section: 'Framework (190166)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_impeller_cached_single_glyph_shadow_position',
      category: 'compatibility_fix',
      summary:
          'Impeller includes glyph positions in the cache key for blurred '
          'single-glyph text shadows, preventing reuse of a shadow rendered '
          'for a differently positioned glyph.',
      source: _minor350,
      section: 'Framework (191325)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_widgets_error_message_design_references',
      category: 'unverified_issue',
      summary:
          'Updates shared widgets diagnostics to reference framework APIs '
          'such as WidgetsApp, Navigator and showRawDialog.',
      source: _minor350,
      section: 'Framework (191305)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_text_style_paint_test_cleanup',
      category: 'unverified_issue',
      summary:
          'Removes a stale dither TODO and updates the TextStyle diagnostic '
          'test to compare against a Paint with the expected background color.',
      source: _minor350,
      section: 'Framework (190936)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_app_exit_removed_observers',
      category: 'compatibility_fix',
      summary:
          'WidgetsBinding skips an app exit observer removed while awaiting '
          'another observer\'s exit response, including disposed '
          'AppLifecycleListener instances.',
      source: _minor350,
      section: 'Framework (190343)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_backdrop_filter_group_blur_documentation',
      category: 'unverified_issue',
      summary:
          'Clarifies that a shared BackdropKey enables a shared backdrop '
          'capture, and combining filter passes requires identical resolved '
          'filters. Distinct widget bounds for bounded blurs require separate '
          'filter passes.',
      source: _minor350,
      section: 'Framework (191613)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_cupertino_private_generic_constructor_cleanup',
      category: 'unverified_issue',
      summary:
          'Removes unused key and route settings parameters from private '
          'Cupertino context-menu, gesture, segmented-control and sheet '
          'constructors.',
      source: _minor350,
      section: 'Framework (191398)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_synchronous_future_completion_refactor',
      category: 'unverified_issue',
      summary:
          'Refactors SynchronousFuture.whenComplete to catch errors from '
          'invoking the completion callback, then handles its returned value '
          'outside the try block.',
      source: _minor350,
      section: 'Framework (191129)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_const_enum_comparisons_in_assertions',
      category: 'unverified_issue',
      summary:
          'Uses direct enum comparisons in the existing const constructor '
          'assertions for PointerEnterEvent and Flex.',
      source: _minor350,
      section: 'Framework (191537)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_hsv_hsl_shortest_hue_interpolation',
      category: 'compatibility_fix',
      summary:
          'HSVColor.lerp and HSLColor.lerp interpolate hue along the shorter '
          'arc on the color wheel, including across the zero-degree boundary.',
      source: _minor350,
      section: 'Framework (191186)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_paint_image_center_slice_rounding',
      category: 'compatibility_fix',
      summary:
          'The paintImage centerSlice assertion tolerates floating-point '
          'rounding from image scaling and skips the source-size comparison '
          'when the destination is too small for the slice borders.',
      source: _minor350,
      section: 'Framework (185789)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_android_embedding_input_type_three_argument_removal',
      category: 'toolchain',
      summary:
          'Removes the Java embedding\'s three-argument '
          'TextInputChannel.InputType convenience constructor. Direct '
          'construction takes a fourth isPassword argument, and the embedding '
          'already supplied it when decoding the Dart text input configuration.',
      source: _minor350,
      section: 'Framework (191244)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_experimental_linux_window_missing_title',
      category: 'compatibility_fix',
      summary:
          'The experimental Linux windowing implementation turns a null GTK '
          'window title into an empty string.',
      source: _minor350,
      section: 'Framework (191767)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_navigator_named_route_completion_type',
      category: 'compatibility_fix',
      summary:
          'Navigator.pushNamed, pushReplacementNamed and '
          'pushNamedAndRemoveUntil check the requested type T against the '
          'completed route result. A route factory can supply a route with a '
          'broader result type, and an incompatible completed result fails the '
          'returned future\'s cast.',
      source: _minor350,
      section: 'Framework (188148)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_pinned_header_show_on_screen_test',
      category: 'unverified_issue',
      summary:
          'Removes the follow-up TODO beside Flutter\'s existing pinned-header '
          'showOnScreen semantics regression test.',
      source: _minor350,
      section: 'Framework (190410)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_agp9_test_fixture_revert_and_reland',
      category: 'unverified_issue',
      summary:
          'The Flutter repository\'s AGP 9 test migration, including add-to-app '
          'fixtures, was reverted and then relanded in PR 192142 at publisher '
          'line 203. The stable tag contains the migrated fixtures.',
      source: _minor350,
      section: 'Framework (191824, 191863)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_android_hcpp_channel_default',
      category: 'toolchain',
      summary:
          'Android Hybrid Composition++ (HCPP) is enabled by default on beta '
          'and master and available as an opt-in on stable. Application builds '
          'honor explicit --[no-]enable-hcpp and manifest settings ahead of the '
          'channel default. HCPP requires Impeller and Android API 34 or newer.',
      source: _minor350,
      section: 'Framework (190623)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_macos_text_input_out_of_bounds_ranges',
      category: 'compatibility_fix',
      summary:
          'The macOS text input plugin clamps native selection and replacement '
          'ranges to the relevant text length. The shared text model validates '
          'incoming ranges before replacing editing state.',
      source: _minor350,
      section: 'Framework (191780)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_scroll_physics_should_update',
      category: 'optional_modernization',
      summary:
          'Scrollable consults ScrollPhysics.shouldUpdate when a new physics '
          'instance has the same type and rebuilds its ScrollPosition if the '
          'configuration changes. BouncingScrollPhysics checks decelerationRate '
          'and PageView reacts to allowImplicitScrolling changes.',
      source: _minor350,
      section: 'Framework (189664)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_form_field_state_wrapper_hooks',
      category: 'optional_modernization',
      summary:
          'FormFieldState exposes protected hooks for validation semantics and '
          'focus wrappers, allowing subclasses to supply sliver-compatible '
          'wrappers and control the semantics added by Focus.',
      source: _minor350,
      section: 'Framework (185795)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_live_widget_test_frame_pointer_zone',
      category: 'compatibility_fix',
      summary:
          'LiveTestWidgetsFlutterBinding runs begin-frame, draw-frame and '
          'pointer callbacks in the active widget test\'s Dart zone.',
      source: _minor350,
      section: 'Framework (191595)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_ios_simulator_driver_jobs_second_batch',
      category: 'unverified_issue',
      summary:
          'Moves Flutter Devicelab\'s iOS platform-channel, routing and '
          'platform-interaction jobs to simulators and removes the standalone '
          'platform-view driver task.',
      source: _minor350,
      section: 'Framework (190930)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_experimental_linux_window_controller_mixins',
      category: 'unverified_issue',
      summary:
          'Consolidates shared implementation for experimental Linux regular, '
          'dialog, tooltip and popup controllers in mixins. Controllers check '
          'whether windowing is enabled before creating GTK windows.',
      source: _minor350,
      section: 'Framework (191930)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_viewport_pinned_sliver_reveal_offset',
      category: 'compatibility_fix',
      summary:
          'RenderViewportBase.getOffsetToReveal uses the leading scroll offset '
          'and current viewport position to produce finite reveal offsets for '
          'leading-aligned forward and trailing-aligned reverse pinned slivers.',
      source: _minor350,
      section: 'Framework (191329)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_absorb_pointer_ignore_pointer_hit_testing_sample',
      category: 'unverified_issue',
      summary:
          'Updates the pointer API example to show that IgnorePointer can pass '
          'a tap through to a target behind it, while AbsorbPointer consumes '
          'the tap.',
      source: _minor350,
      section: 'Framework (188940)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_foundation_listen_package_dependency',
      category: 'dependency',
      summary:
          'Flutter foundation re-exports ChangeNotifier, Listenable, '
          'ValueListenable and ValueNotifier from package:listen and connects '
          'the package to Flutter error reporting and memory tracking. The SDK '
          'locks listen to 1.0.1.',
      source: _minor350,
      section: 'Framework (189111)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_windows_cmake_warning_suppression',
      category: 'toolchain',
      summary:
          'Corrects the MSVC /wd4100 unused-parameter warning switch in the '
          'Windows app CMake template and Flutter repository examples.',
      source: _minor350,
      section: 'Framework (190873)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_tap_region_navigation_test_coordinates',
      category: 'unverified_issue',
      summary:
          'Flutter\'s TapRegion navigation tests calculate an outside tap from '
          'the rendered region\'s current bounds.',
      source: _minor350,
      section: 'Framework (185397)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_pointer_ignoring_semantics_parameter_removal',
      category: 'required_compatibility',
      summary:
          'Removes the deprecated ignoringSemantics parameter from '
          'IgnorePointer, AbsorbPointer and SliverIgnorePointer and their '
          'render objects. The pointer-blocking flags remove pointer-related '
          'semantics actions while retaining other subtree semantics.',
      source: _minor350,
      section: 'Framework (191493)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_render_semantics_geometry_and_focus_blocking',
      category: 'compatibility_fix',
      summary:
          'Recomputes stale semantics geometry when a dropped child with dirty '
          'parent data rejoins the tree. Setting accessibilityFocusBlockType to '
          'its current value leaves the semantics configuration\'s annotation '
          'state intact.',
      source: _minor350,
      section: 'Framework (191620)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_test_semantics_matchers',
      category: 'unverified_issue',
      summary:
          'Fixes Flutter repository semantics test helpers to compare '
          'controlsNodes and attributed string locales with the actual node. '
          'The includesNodeWith assertion recognizes more standalone fields, '
          'including attributed text and minimum and maximum values.',
      source: _minor350,
      section: 'Framework (191938)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_raw_scrollbar_mouse_cursor',
      category: 'optional_modernization',
      summary:
          'RawScrollbar.mouseCursor accepts a WidgetStateProperty for hovered, '
          'dragged and disabled states. The cursor can remain active during '
          'a thumb drag outside the scrollbar, and a null cursor defers to '
          'ancestors.',
      source: _minor350,
      section: 'Framework (185750)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_fade_in_image_overlay_transition',
      category: 'optional_modernization',
      summary:
          'FadeInImageTransition.fadeInOver keeps the placeholder fully opaque '
          'until the loaded image fades in over it. Leave fadeOutDuration and '
          'fadeOutCurve unset for this mode. The default remains sequential.',
      source: _minor350,
      section: 'Framework (186246)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_decoration_image_placeholder',
      category: 'optional_modernization',
      summary:
          'DecorationImage.placeholder accepts an ImageProvider to paint while '
          'the primary image loads. The painter releases the placeholder '
          'once the primary image arrives.',
      source: _minor350,
      section: 'Framework (191528)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_analyzer_plugin_compilation',
      category: 'toolchain',
      summary:
          'Updates Flutter tooling and the repository analyzer plugin to '
          'package:analyzer 14.3.0, enabling compilation of custom repository '
          'diagnostics and registering additional lint rules.',
      source: _minor350,
      section: 'Framework (191590)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_web_voiceover_child_focus_direction',
      category: 'compatibility_fix',
      summary:
          'The Web engine sends ViewFocusDirection.undefined when focus '
          'lands on a DOM child inside a Flutter view, preserving focus '
          'on the intended child for VoiceOver. Root focus retains the '
          'recorded keyboard traversal direction.',
      source: _minor350,
      section: 'Framework (188820)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_paged_view_selection_edge_scrolling',
      category: 'compatibility_fix',
      summary:
          'PageScrollPhysics disables edge auto-scrolling during text '
          'selection so dragging across a PageView or TabBarView edge '
          'does not advance the page. Custom physics can override '
          'allowSelectionEdgeScrolling.',
      source: _minor350,
      section: 'Framework (189544)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_nested_scroll_view_fling_extent',
      category: 'compatibility_fix',
      summary:
          'NestedScrollView corrects an out-of-range outer scroll position '
          'before computing affected fling metrics, including when a header '
          'sliver changes size mid-fling.',
      source: _minor350,
      section: 'Framework (191130)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_focusable_action_detector_skip_traversal',
      category: 'optional_modernization',
      summary:
          'FocusableActionDetector forwards its optional skipTraversal '
          'parameter to Focus. This can exclude the node from focus '
          'traversal while retaining explicit focus requests.',
      source: _minor350,
      section: 'Framework (191308)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_merge_semantics_sibling_node_updates',
      category: 'compatibility_fix',
      summary:
          'Preserves the merged state of cached sibling semantics nodes '
          'when MergeSemantics updates a sibling merge group, preventing '
          'a crash when that group is rebuilt.',
      source: _minor350,
      section: 'Framework (191587)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_text_input_surrogate_pair_deletion',
      category: 'compatibility_fix',
      summary:
          'The engine text input model deletes complete UTF-16 surrogate '
          'pairs in DeleteSurrounding and adjusts composing bounds to '
          'the deleted span.',
      source: _minor350,
      section: 'Framework (190514)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_blocked_semantics_geometry_updates',
      category: 'compatibility_fix',
      summary:
          'The rendering pipeline defers and retries geometry updates '
          'for blocked semantics branches so nodes that move while '
          'blocked rejoin the semantics tree with current geometry.',
      source: _minor350,
      section: 'Framework (192146)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_ios_hardware_keyboard_dead_key_composition',
      category: 'compatibility_fix',
      summary:
          'The iOS text input view replaces the entire marked range when '
          'committing composed text, allowing hardware keyboard dead keys '
          'to enter accented characters correctly.',
      source: _minor350,
      section: 'Framework (191062)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_list_view_separated_item_extent_builder',
      category: 'optional_modernization',
      summary:
          'ListView.separated accepts itemExtentBuilder. The extent '
          'callback receives interleaved child indices, with even '
          'indices for items and odd indices for separators.',
      source: _minor350,
      section: 'Framework (191157)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_flutter_test_precache_image',
      category: 'optional_modernization',
      summary:
          'flutter_test exports precacheTestImage to decode and cache '
          'images in a real async zone before pumping widgets. Flutter '
          'uses the helper to re-enable its Web image tests, including '
          'the previously reverted decoration image lerp tests.',
      source: _minor350,
      section: 'Framework (191435)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_web_local_golden_tests',
      category: 'toolchain',
      summary:
          'Adds local Flutter Web golden testing support using browser '
          'configuration aligned with CI, cached Skia Gold baselines '
          'and tolerance-aware image comparison.',
      source: _minor350,
      section: 'Framework (191386)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_flutter_logo_enum_comparisons',
      category: 'unverified_issue',
      summary:
          'Updates FlutterLogoDecoration position checks to use '
          'FlutterLogoStyle equality and adjusts its framework tests.',
      source: _minor350,
      section: 'Framework (192229)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_cupertino_segmented_control_super_parameters',
      category: 'unverified_issue',
      summary:
          'Uses super parameters to forward keys in private Cupertino '
          'sliding segmented control constructors.',
      source: _minor350,
      section: 'Framework (192148)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_experimental_macos_window_content_sizing',
      category: 'unverified_issue',
      summary:
          'The experimental macOS window controllers use rendered content '
          'to size regular and dialog windows. A resizable window with no '
          'explicit size uses its first frame, and a nonresizable window '
          'continues to follow its content size.',
      source: _minor350,
      section: 'Framework (185256)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_zero_area_layout_widget_tests',
      category: 'unverified_issue',
      summary:
          'Extends Flutter repository zero-area viewport tests for baseline, '
          'flex and positioned layout widgets.',
      source: _minor350,
      section: 'Framework (187529)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_experimental_linux_window_rendering_and_drag',
      category: 'unverified_issue',
      summary:
          'Adds internal experimental Linux window controls for decorations, '
          'background painting and GTK move and resize drags. Translucent '
          'windows use an RGBA visual when the compositor supports it.',
      source: _minor350,
      section: 'Framework (192356)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_pointer_event_device_kind_comparisons',
      category: 'unverified_issue',
      summary:
          'Uses PointerDeviceKind equality in trackpad exclusion assertions '
          'for several framework pointer event constructors.',
      source: _minor350,
      section: 'Framework (191788)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_web_ios_semantics_input_font_size',
      category: 'compatibility_fix',
      summary:
          'On iOS Safari, the Web engine floors invisible editable '
          'semantics elements at 16 CSS pixels to prevent focus zoom. '
          'Larger framework font sizes are kept.',
      source: _minor350,
      section: 'Framework (192328)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_sdk_pub_dependency_roll',
      category: 'dependency',
      summary:
          'Updates Flutter SDK repository dependencies, including test_api '
          '0.7.14 in flutter_test and webdriver 3.2.0, dart_style 3.1.13 and '
          'yaml 3.1.4 in Flutter tooling.',
      source: _minor350,
      section: 'Framework (192517)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_text_input_editing_delta_reexport',
      category: 'unverified_issue',
      summary:
          'Enables the TextEditingDelta re-export in the text input '
          'implementation library. The services barrel already exposes '
          'TextEditingDelta.',
      source: _minor350,
      section: 'Framework (191539)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_accessibility_evaluations_feature_flag_removal',
      category: 'toolchain',
      summary:
          'Removes the experimental enable-accessibility-evaluations '
          'configuration flag and its runtime gate. Flutter\'s internal '
          'accessibility evaluation APIs run without the flag.',
      source: _minor350,
      section: 'Framework (192266)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_dart_313_constructor_style',
      category: 'unverified_issue',
      summary:
          'Updates Flutter\'s contributor style guide for Dart 3.13, covering '
          'private named initializing formals and limiting primary constructors '
          'and in-body constructor syntax in framework code.',
      source: _minor350,
      section: 'Framework (192639)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_unawaited_futures_ignore_cleanup',
      category: 'unverified_issue',
      summary:
          'Removes obsolete unawaited_futures ignore comments from the I/O '
          'NetworkImage implementation and Flutter\'s restoration and widget '
          'inspector tests.',
      source: _minor350,
      section: 'Framework (192026)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_engine_clang_revision_roll',
      category: 'dependency',
      summary:
          'Pins the Flutter engine build\'s Clang dependency to '
          '07d67299a15ce03b053736e2d31a668ee0576987 and updates engine build '
          'settings and source for that compiler.',
      source: _minor350,
      section: 'Framework (192607)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_design_documents_rfc_process',
      category: 'unverified_issue',
      summary:
          'Updates Flutter\'s contributor guides and design-document issue '
          'template to direct formal design proposals to the flutter/rfc '
          'repository.',
      source: _minor350,
      section: 'Framework (192648)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_android_platform_view_unbuffered_motion_dispatch',
      category: 'compatibility_fix',
      summary:
          'When Flutter wins a gesture over an Android platform view, the '
          'view\'s gesture recognizer reports the rejected sequence to the '
          'embedding. The native view requests unbuffered dispatch on the next '
          'matching move event.',
      source: _minor350,
      section: 'Framework (192259)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_bouncing_scroll_physics_stationary_overscroll_spring',
      category: 'compatibility_fix',
      summary:
          'BouncingScrollPhysics uses a dedicated rubber-band spring to '
          'approximate iOS overscroll recovery when the position is outside its '
          'bounds and release velocity is below the stationary tolerance.',
      source: _minor350,
      section: 'Framework (187568)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_ios_engine_native_translate_support',
      category: 'optional_modernization',
      summary:
          'On iOS 17.4 and later, the engine can show the system translation '
          'sheet or popover for selected text from the native edit menu or a '
          'Translate.invoke platform-channel call.',
      source: _minor350,
      section: 'Framework (189878)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_reorderable_drag_start_listener_enabled_documentation',
      category: 'unverified_issue',
      summary:
          'Documents that ReorderableDragStartListener.enabled defaults to '
          'true.',
      source: _minor350,
      section: 'Framework (192019)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_widgets_app_router_focus_scope',
      category: 'compatibility_fix',
      summary:
          'WidgetsApp.router wraps the Router in an autofocus FocusScope, '
          'including with RouterConfig. The app builder receives that '
          'FocusScope as its routing child.',
      source: _minor350,
      section: 'Framework (192601)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_web_ios_caret_drag_keyboard_reland',
      category: 'compatibility_fix',
      summary:
          'Relands the iOS Safari caret-and-selection drag fix. The released '
          'Web engine defers a transient input blur and view focus-out for up '
          'to 100 ms, preserving the connection and on-screen keyboard when the '
          'input regains focus.',
      source: _minor350,
      section: 'Framework (190942)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_framework_doc_import_directives',
      category: 'unverified_issue',
      summary:
          'Adds missing @docImport directives for API documentation references '
          'across the Flutter framework and flutter_test.',
      source: _minor350,
      section: 'Framework (192734)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_experimental_win32_window_position_callback_allocation',
      category: 'toolchain',
      summary:
          'Experimental Win32 popup and tooltip positioning passes '
          'GetWindowPositionCallback a caller-owned WindowRect to fill in, '
          'removing the per-callback heap allocation across the native '
          'boundary.',
      source: _minor350,
      section: 'Framework (192990)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_lazy_debug_fields_analyzer_rule',
      category: 'toolchain',
      summary:
          'Converts expensive debug-only framework fields to late final '
          'initialization and enables the SDK repository analyzer rule '
          'lazy_initialized_debug_expensive_fields.',
      source: _minor350,
      section: 'Framework (192438)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_router_semantics_test_overlay_disposal',
      category: 'unverified_issue',
      summary:
          'Disposes the OverlayEntry after removing it in Flutter\'s '
          'WidgetsApp.router semantics tree regression test.',
      source: _minor350,
      section: 'Framework (192995)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_agp9_add_to_app_fixture_reland',
      category: 'unverified_issue',
      summary:
          'Relands Flutter\'s AGP 9 repository test and benchmark migration. The '
          'tagged fixtures preserve the newDsl opt-out in the multiple-Flutter '
          'benchmark and the Compose compiler plugin in the Kotlin add-to-app '
          'host.',
      source: _minor350,
      section: 'Framework (192142)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_media_query_lookup_and_padding_documentation',
      category: 'unverified_issue',
      summary:
          'Clarifies MediaQuery documentation for property-specific rebuilds, '
          'full-data lookups, removing padding already handled by an ancestor, '
          'and the MediaQuery installed by runApp.',
      source: _minor350,
      section: 'Framework (183702)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_framework_and_tooling_pub_dependency_roll',
      category: 'dependency',
      summary:
          'Rolls dependencies for Flutter and its development tooling, '
          'including vector_math 2.4.3, code_assets 2.1.0, hooks_runner 1.6.4 '
          'and mustache_template 2.0.6.',
      source: _minor350,
      section: 'Framework (193129)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_experimental_linux_gtk_type_documentation_cleanup',
      category: 'unverified_issue',
      summary:
          'Fixes documentation in experimental Linux windowing wrappers by '
          'converting references to GTK and GDK C types to plain type names.',
      source: _minor350,
      section: 'Framework (192977)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_raw_tooltip_escape_dismissal_reland',
      category: 'compatibility_fix',
      summary:
          'After the original fix and revert, the release dismisses open '
          'RawTooltip overlays on Escape. An early focus handler consumes the '
          'key when it dismisses a tooltip, and a hardware-key fallback handles '
          'the case with no primary focus.',
      source: _minor350,
      section: 'Framework (192966, 193183, 193192)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_web_content_hash_original_asset_key_resolution',
      category: 'toolchain',
      summary:
          'Unhides the opt-in flutter build web --web-content-hash flag. The '
          'Web asset manager resolves original asset keys to hashed files using '
          'the build configuration and manifest, and AssetManifest.listAssets '
          'continues to expose the original keys.',
      source: _minor350,
      section: 'Framework (193040)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_framework_api_doc_reference_fixes',
      category: 'unverified_issue',
      summary:
          'Fixes unresolved API documentation references in painting, viewport '
          'rendering, windowing, editable text and text selection.',
      source: _minor350,
      section: 'Framework (193087)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_painting_and_widget_doc_reference_fixes',
      category: 'unverified_issue',
      summary:
          'Repairs API documentation references in framework painting, '
          'the Web selectable region context menu, scroll delegates, '
          'the widget inspector and test helpers.',
      source: _minor350,
      section: 'Framework (193216)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_web_snapshot_widget_tests',
      category: 'unverified_issue',
      summary:
          'Enables the repository SnapshotWidget tests on Web by removing '
          'browser skips.',
      source: _minor350,
      section: 'Framework (193172)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_slider_semantics_role_reland',
      category: 'optional_modernization',
      summary:
          'The relanded SemanticsRole.slider describes adjustable ranges. '
          'Framework checks validate value, minValue and maxValue. Android '
          'exposes the role as a SeekBar with a set-progress action, and Web '
          'uses ARIA slider semantics.',
      source: _minor350,
      section: 'Framework (184029, 193288, 193324)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_experimental_win32_popup_message_routing',
      category: 'compatibility_fix',
      summary:
          'The experimental Win32 popup controller handles activation to '
          'track focus changes and limits destroy handling to its own view. '
          'The patch removes its close-on-parent-resize handler.',
      source: _minor350,
      section: 'Framework (193233)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_web_painting_font_filter_tests',
      category: 'unverified_issue',
      summary:
          'Re-enables six repository Web tests for notched shapes, system '
          'font changes and image filters.',
      source: _minor350,
      section: 'Framework (193171)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_dirty_view_rendering_reland_revert',
      category: 'unverified_issue',
      summary:
          'PR 192128 relanded selective view rendering after its first '
          'revert, and PR 193360 reverted the reland. The 3.50.0 render '
          'binding composites every registered view when sending a frame '
          'to the engine.',
      source: _minor350,
      section: 'Framework (192128, 193360)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_web_proxy_box_editable_text_tests',
      category: 'unverified_issue',
      summary:
          'Removes Web skips from six repository proxy-box rendering and '
          'editable text tests.',
      source: _minor350,
      section: 'Framework (193237)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_flutter_test_completer_null_cleanup',
      category: 'unverified_issue',
      summary:
          'Omits redundant null values from Completer.complete calls in '
          'the flutter_test binding and its tests.',
      source: _minor350,
      section: 'Framework (193242)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_dartdoc_example_directives',
      category: 'toolchain',
      summary:
          'Flutter\'s code sample checker accepts standard dartdoc '
          '{@example} links with optional regions. Selected framework API '
          'examples move from @tool directives to the standard form.',
      source: _minor350,
      section: 'Framework (189670)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_web_text_opacity_tests',
      category: 'unverified_issue',
      summary:
          'Removes Web skips from twelve repository text and opacity tests.',
      source: _minor350,
      section: 'Framework (193298)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_material_drawer_test_location',
      category: 'unverified_issue',
      summary:
          'Moves drawer tests from the repository widgets test suite to '
          'the standalone Material UI package and removes their widgets '
          'test import exception.',
      source: _minor350,
      section: 'Framework (188486)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_hit_test_matrix_multiplication',
      category: 'unverified_issue',
      summary:
          'Uses typed Matrix4.multiplied calls in framework hit-test '
          'transform assertions and removes the corresponding dynamic-call '
          'lint suppressions.',
      source: _minor350,
      section: 'Framework (192028)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_widgets_scrollbar_test_imports',
      category: 'unverified_issue',
      summary:
          'Migrates RawScrollbar tests to widgets-only test fixtures and '
          'removes their exception from the cross-import check.',
      source: _minor350,
      section: 'Framework (185396)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_zero_area_viewport_and_widget_tests',
      category: 'unverified_issue',
      summary:
          'Adds repository zero-area tests for Viewport, RawImage, Builder, '
          'Flow, RichText and Wrap.',
      source: _minor350,
      section: 'Framework (191466)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_selection_handle_drag_caret_autoscroll',
      category: 'compatibility_fix',
      summary:
          'EditableText skips automatic caret reveal during selection '
          'drags. Drag-specific scrolling keeps the active handle in view '
          'and prevents the viewport snapping to the other selection end.',
      source: _minor350,
      section: 'Framework (185206)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_text_selection_documentation_typo',
      category: 'unverified_issue',
      summary:
          'Corrects a typo in the Text documentation for excluding nested '
          'content from selection.',
      source: _minor350,
      section: 'Framework (192427)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_unawaited_future_call_cleanup',
      category: 'toolchain',
      summary:
          'Addresses remaining unawaited_futures violations across the '
          'Flutter repository, including explicit unawaited calls for '
          'futures intended to run independently.',
      source: _minor350,
      section: 'Framework (193135)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_text_painter_offset_line_metrics_cache',
      category: 'toolchain',
      summary:
          'TextPainter.computeLineMetrics caches metrics adjusted for '
          'paint offset and reuses the same list while layout and offset '
          'stay stable.',
      source: _minor350,
      section: 'Framework (191223)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_web_scrollable_menu_and_named_route_roles',
      category: 'compatibility_fix',
      summary:
          'Web semantics assign role="none" to unlabeled scrollables '
          'inside menus and menu bars. Named route nodes with a nonblank '
          'label receive role="region".',
      source: _minor350,
      section: 'Framework (192965)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_native_asset_hook_cmake_comments',
      category: 'unverified_issue',
      summary:
          'Updates Linux and Windows CMake comments to identify '
          'hook/build.dart as the source of native assets.',
      source: _minor350,
      section: 'Framework (192205)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_standard_test_apps_android_agp',
      category: 'toolchain',
      summary:
          'Updates the Flutter repository\'s Standard Test Apps to '
          'Android Gradle Plugin 9.3.1 for Android 17.',
      source: _minor350,
      section: 'Framework (193263)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_flutter_test_teardown_invariants_revert',
      category: 'unverified_issue',
      summary:
          'Flutter reverted the initial test-invariant change. PR 193476 '
          'subsequently restored verification of framework invariants after '
          'per-test addTearDown callbacks, with immediate post-pump checks '
          'still running before teardown.',
      source: _minor350,
      section: 'Framework (192082, 193383)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_rendering_driver_and_goldens_doc_references',
      category: 'unverified_issue',
      summary:
          'Repairs documentation references in rendering, the VM service '
          'driver and golden comparison helpers.',
      source: _minor350,
      section: 'Framework (193336)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_explicit_pattern_variable_types',
      category: 'unverified_issue',
      summary:
          'Adds explicit Dart pattern variable types in framework actions, '
          'selection handling and the Widget Preview code generator.',
      source: _minor350,
      section: 'Framework (192632)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_web_framework_test_coverage',
      category: 'unverified_issue',
      summary:
          'Re-enables Web repository tests for image painting, caching and '
          'rendering, TextPainter.getWordBoundary, gesture resampling, Scribe '
          'and widget behavior. A binding diagnostic case continues to skip '
          'Wasm.',
      source: _minor350,
      section: 'Framework (193377, 193378, 193512)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_widgets_and_fixture_documentation_references',
      category: 'unverified_issue',
      summary:
          'Repairs Material and Cupertino documentation references in the '
          'widgets library and its tests, along with unresolved references in '
          'repository integration tests and benchmarks.',
      source: _minor350,
      section: 'Framework (193334, 193433)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_navigator_widget_layer_test_helpers',
      category: 'unverified_issue',
      summary:
          'Migrates Flutter navigator, focus-traversal and route-notification '
          'tests to shared widget-layer app, page and route helpers, and '
          'updates flutter_test navigator fixtures.',
      source: _minor350,
      section: 'Framework (190954)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_unawaited_futures_lint',
      category: 'toolchain',
      summary:
          'Enables unawaited_futures in Flutter\'s shared SDK repository '
          'analysis options. The framework test options opt out because the '
          'frozen Material and Cupertino suites still contain violations.',
      source: _minor350,
      section: 'Framework (193125)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_integration_test_androidx_test_dependency_pins',
      category: 'dependency',
      summary:
          'Pins integration_test\'s Android dependencies to AndroidX Test runner '
          '1.3.0, rules 1.2.0 and Espresso Core 3.3.0.',
      source: _minor350,
      section: 'Framework (193316)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_gen_defaults_test_randomization',
      category: 'unverified_issue',
      summary:
          'Removes the no-shuffle tag and its configuration from Flutter\'s '
          'gen_defaults tests so the suite participates in requested test-order '
          'randomization.',
      source: _minor350,
      section: 'Framework (192280)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_form_field_supporting_text_documentation',
      category: 'unverified_issue',
      summary:
          'Updates FormField documentation to call helper and error decoration '
          'supporting text and retains guidance on how it affects a '
          'TextFormField\'s height.',
      source: _minor350,
      section: 'Framework (183582)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_flutter_logo_painter_alpha_values',
      category: 'optional_modernization',
      summary:
          'Uses Color.withValues(alpha:) for the Flutter logo painter\'s opacity '
          'modulation.',
      source: _minor350,
      section: 'Framework (192583)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_android_platform_view_gesture_id_null_aware_entries',
      category: 'unverified_issue',
      summary:
          'Uses null-aware map entries to omit unset gesture IDs from Android '
          'platform-view rejectGesture messages on both platform-view channels.',
      source: _minor350,
      section: 'Framework (193214)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_web_soft_wrap_line_boundary_affinity',
      category: 'compatibility_fix',
      summary:
          'Web paragraph getLineBoundary honors TextAffinity at a soft wrap. '
          'Upstream selects the preceding line and downstream selects the '
          'following line in CanvasKit, skwasm and WebParagraph.',
      source: _minor350,
      section: 'Framework (192664)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_android_embedded_view_multitouch_pointer_order',
      category: 'compatibility_fix',
      summary:
          'Sorts Android platform-view motion-event pointers by Android pointer '
          'ID so coordinates and the action index stay aligned when an ID is '
          'recycled during multi-touch.',
      source: _minor350,
      section: 'Framework (191631)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_explicit_sibling_semantics_geometry_on_resize',
      category: 'compatibility_fix',
      summary:
          'Invalidates cached geometry for explicit semantics nodes contributed '
          'by sibling merge groups when render geometry changes, so sibling '
          'accessibility bounds update after resize.',
      source: _minor350,
      section: 'Framework (191220)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_inherited_model_and_render_object_element_updates',
      category: 'toolchain',
      summary:
          'InheritedModelElement reuses a constant empty set for unconditional '
          'dependencies, and single-child and multi-child render-object element '
          'updates use their typed widget arguments directly.',
      source: _minor350,
      section: 'Framework (192913)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_web_wimp_missing_glyph_test',
      category: 'unverified_issue',
      summary:
          'Re-enables the Web engine\'s tab and missing-glyph rendering '
          'regression on Wimp and verifies that missing glyphs visibly draw '
          'placeholder boxes. The test suite still skips Safari and Firefox.',
      source: _minor350,
      section: 'Framework (193426)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_web_semantics_dom_focus_and_accessibility_blocking',
      category: 'compatibility_fix',
      summary:
          'Preserves or restores DOM focus when a Web semantics role replaces '
          'an element. The engine honors isAccessibilityFocusBlocked by '
          'removing tab stops and label representations as applicable and '
          'hiding blocked leaves from assistive technology.',
      source: _minor350,
      section: 'Framework (192963)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_android_enable_suggestions_keyboard_language_documentation',
      category: 'unverified_issue',
      summary:
          'Documents that enableSuggestions: false can limit available '
          'languages on Android keyboards such as Gboard that use suggestions '
          'for input. On iOS, autocorrect controls suggestions.',
      source: _minor350,
      section: 'Framework (192714)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_symmetric_border_side_documentation',
      category: 'unverified_issue',
      summary:
          'Clarifies that Border.symmetric and BoxBorder.symmetric apply '
          'vertical to the left and right sides and horizontal to the top and '
          'bottom.',
      source: _minor350,
      section: 'Framework (193222)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_windows_text_input_composing_range_extent',
      category: 'compatibility_fix',
      summary:
          'Windows TextInput.setEditingState reads composingExtent separately '
          'from composingBase and updates the text model with both composing '
          'and selection ranges.',
      source: _minor350,
      section: 'Framework (189968)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_fuchsia_input_test_sysmem_headers',
      category: 'unverified_issue',
      summary:
          'Removes unused Fuchsia sysmem headers from the engine\'s text-input '
          'and touch-input integration tests.',
      source: _minor350,
      section: 'Framework (193244)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_cupertino_refresh_completer_cleanup',
      category: 'unverified_issue',
      summary:
          'Omits redundant null arguments from Completer.complete calls '
          'in the repository Cupertino refresh control tests.',
      source: _minor350,
      section: 'Framework (193718)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_flutter_test_teardown_invariants_reland',
      category: 'compatibility_fix',
      summary:
          'The relanded flutter_test binding checks framework invariants '
          'in postTest after per-test addTearDown callbacks. Tests can reset '
          'debug flags and clear timers during teardown. Immediate checks '
          'that depend on the final pump run before teardown.',
      source: _minor350,
      section: 'Framework (193476)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_ci_java_25',
      category: 'toolchain',
      summary:
          'Switches Flutter repository CI jobs to OpenJDK 25.0.2 and '
          'updates Gradle-related test fixtures for that CI environment.',
      source: _minor350,
      section: 'Framework (193468)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_semantics_sibling_conflict_rebuild',
      category: 'compatibility_fix',
      summary:
          'Rebuilds semantics fragments when they gain or lose a sibling '
          'merge conflict so stale cached semantics nodes are replaced. '
          'The upstream regression test covers toggling an overlay child.',
      source: _minor350,
      section: 'Framework (190431)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_safari_wasm_ci',
      category: 'toolchain',
      summary:
          'Runs Safari dart2wasm tests for CanvasKit and skwasm in the '
          'Web engine CI on macOS 26.6, including cross-origin-isolated '
          'skwasm suites.',
      source: _minor350,
      section: 'Framework (193681)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_no_shuffle_tag_removal_history',
      category: 'unverified_issue',
      summary:
          'Removes the no-shuffle tag definitions across Flutter repository '
          'test configurations. A later release-branch change, PR 195922, '
          'restores the framework definition for the Material text field test.',
      source: _minor350,
      section: 'Framework (191499)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_flutter_test_post_test_engine_state_reset',
      category: 'compatibility_fix',
      summary:
          'The flutter_test binding resets engine internal state through '
          'the platform dispatcher in postTest to isolate consecutive tests '
          'from cached rendering state.',
      source: _minor350,
      section: 'Framework (193842)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_multiframe_image_listener_restart',
      category: 'compatibility_fix',
      summary:
          'MultiFrameImageStreamCompleter skips a stale frame callback '
          'when re-adding a listener restarts decoding and clears the '
          'queued frame. Animation resumes when another frame is decoded.',
      source: _minor350,
      section: 'Framework (193575)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_web_autofill_form_config_updates',
      category: 'compatibility_fix',
      summary:
          'The Web text editing engine preserves the active DOM autofill '
          'form when TextInput.updateConfig describes a focused field in '
          'an autofill group, so the form can be reused across connections.',
      source: _minor350,
      section: 'Framework (193269)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_ai_contribution_policy_documentation',
      category: 'unverified_issue',
      summary:
          'Consolidates Flutter repository guidance for AI-assisted issue '
          'triage, pull requests and reviews in CONTRIBUTING.ai.md and updates '
          'the contributor documentation links.',
      source: _minor350,
      section: 'Framework (193967)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_ios_text_focus_native_responder_restore',
      category: 'compatibility_fix',
      summary:
          'When UIKit restores the first responder to a Flutter text input '
          'view, the iOS engine notifies the framework for the same text '
          'input client. If the request is declined, the view resigns again '
          'when that client remains active.',
      source: _minor350,
      section: 'Framework (191781)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_editable_text_multiline_selection_width',
      category: 'compatibility_fix',
      summary:
          'EditableText and RenderEditable default to BoxWidthStyle.tight on '
          'all platforms. Multiline selection highlights follow the selected '
          'text on each line, including a short line followed by a longer one.',
      source: _minor350,
      section: 'Framework (185239)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_debug_accessibility_issues_and_semantics_tree',
      category: 'optional_modernization',
      summary:
          'Adds the debug ext.flutter.accessibility.getIssuesAndSemanticsTree '
          'service extension. With semantics enabled, it returns matching '
          'semantics nodes and violations for minimum tap target size, missing '
          'tap target labels and unlabeled leaf nodes.',
      source: _minor350,
      section: 'Framework (191994)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_web_ui_typo_cleanup',
      category: 'unverified_issue',
      summary:
          'Corrects spelling in Web engine documentation, code identifiers, '
          'diagnostics and tests.',
      source: _minor350,
      section: 'Framework (193188)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_experimental_win32_satellite_windows',
      category: 'optional_modernization',
      summary:
          'Adds satellite windows to experimental Win32 windowing. These '
          'decorated, activatable auxiliary windows follow the owning window at '
          'a logical offset and can be reparented while retaining their screen '
          'position.',
      source: _minor350,
      section: 'Framework (192939)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_scroll_physics_constructor_dot_shorthands',
      category: 'optional_modernization',
      summary:
          'Adds const ScrollPhysics factories alwaysScrollable, bouncing, '
          'clamping, neverScrollable and rangeMaintaining for use with Dart dot '
          'shorthand in a ScrollPhysics context.',
      source: _minor350,
      section: 'Framework (193082)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_experimental_desktop_windowing_view_lookup_binding',
      category: 'compatibility_fix',
      summary:
          'Experimental window controllers on Linux, macOS and Win32 resolve '
          'FlutterView IDs through WidgetsBinding.instance.platformDispatcher, '
          'so window tests can use binding-provided view metrics.',
      source: _minor350,
      section: 'Framework (192666)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_overlay_portal_shrink_wrapped_overlay_constraints',
      category: 'compatibility_fix',
      summary:
          'OverlayPortal lays out deferred children against the shrink-wrapped '
          'overlay\'s actual size using cached layout constraints. This also '
          'gives OverlayPortal.overlayChildLayoutBuilder the resolved overlay '
          'size.',
      source: _minor350,
      section: 'Framework (193079)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_gradient_and_modal_barrier_alpha_values',
      category: 'optional_modernization',
      summary:
          'LinearGradient.withOpacity and modal barrier animation use '
          'Color.withValues(alpha:) to set alpha. Updates the associated '
          'gradient, border painter and route tests.',
      source: _minor350,
      section: 'Framework (193559)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_object_runtime_type_parameter_assignment_cleanup',
      category: 'unverified_issue',
      summary:
          'Updates objectRuntimeType to assign the debug type string to a local '
          'variable, resolving the parameter_assignments lint.',
      source: _minor350,
      section: 'Framework (193669)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_web_semantics_dom_text_label_hit_testing',
      category: 'compatibility_fix',
      summary:
          'Clips overflowing DOM text labels to their Web semantics node\'s '
          'bounds so a long label does not intercept taps on nearby controls. '
          'The engine restores visible overflow when it removes the DOM text '
          'representation.',
      source: _minor350,
      section: 'Framework (194011)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_macos_text_input_view_test_fixture',
      category: 'unverified_issue',
      summary:
          'The beta cherry-pick fixes the macOS FlutterTextInputPluginTest '
          'fixture by loading a real NSView and providing a separate mocked '
          'FlutterView.',
      source: _minor350,
      section: 'Framework (195340)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_framework_repository_ios_skia_benchmark_cleanup',
      category: 'unverified_issue',
      summary:
          'The beta cherry-pick removes Flutter Devicelab\'s iOS Skia gallery '
          'transition benchmark and runs the long-picture scrolling benchmark '
          'with Impeller.',
      source: _minor350,
      section: 'Framework (195370)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_material_design_package_fix_data',
      category: 'optional_modernization',
      summary:
          'Adds Flutter Fix data for replacing framework Material and '
          'Cupertino library imports with their standalone package counterparts.',
      source: _minor350,
      section: 'Material (189140)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_material_api_documentation_maintenance',
      category: 'toolchain',
      summary:
          'Moves framework API examples into the package for dartdoc, '
          'updates related CI paths, and repairs unresolved Material and '
          'Cupertino documentation references.',
      source: _minor350,
      section: 'Material (190481, 193283)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_material_private_constructor_parameters',
      category: 'unverified_issue',
      summary:
          'Removes unused constructor parameters from private generic '
          'Material implementation classes and a private scaffold test '
          'fixture. Project applicability is unverified.',
      source: _minor350,
      section: 'Material (191399, 191764)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_material_legacy_defaults_ci_checks',
      category: 'unverified_issue',
      summary:
          'Removes Flutter repository analysis checks for the legacy '
          'gen_defaults tool used by the frozen in-framework Material '
          'library. Application impact is unverified.',
      source: _minor350,
      section: 'Material (191629)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_material_test_shuffle_history',
      category: 'unverified_issue',
      summary:
          'Updates no-shuffle tags in Flutter Material tests. The release '
          'branch restores the text-field test tag in PR 195922 following '
          'its removal. Project test applicability is unverified.',
      source: _minor350,
      section: 'Material (186655, 186656, 186398, 193550)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_material_constructor_super_parameters',
      category: 'unverified_issue',
      summary:
          'Uses super parameters to forward existing Material constructor '
          'arguments, including in DrawerController and DropdownMenuFormField. '
          'Application impact from the refactor is unverified.',
      source: _minor350,
      section: 'Material (192149)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_material_repository_dart_313_formatting',
      category: 'toolchain',
      summary:
          'Updates Dart constraints in the Flutter repository to 3.13 where '
          'applicable, reformats repository sources, and re-enables the CI '
          'formatting check.',
      source: _minor350,
      section: 'Material (192649)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_material_decoupled_localization_deprecation',
      category: 'deprecation',
      summary:
          'Deprecates Material and Cupertino localization classes, supported '
          'language constants and translation helpers in flutter_localizations. '
          'Targeted Dart Fix rules replace references with equivalents in '
          'material_ui or cupertino_ui.',
      source: _minor350,
      section: 'Material (192954)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_material_accessibility_assessment_app_move',
      category: 'unverified_issue',
      summary:
          'Moves Flutter\'s accessibility assessment test app to the '
          'standalone Material package repository. Application impact is unverified.',
      source: _minor350,
      section: 'Material (193671)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_material_extensible_context_menu',
      category: 'optional_modernization',
      summary:
          'Carries the additive ContextMenuButtonKind and '
          'ContextMenuButtonItem.kind API from Flutter 3.47.9 into 3.50.0. '
          'Consumers can use the extensible kind API for custom text menus.',
      source: _minor350,
      section: 'Material (195922)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_swift_build_wrapper',
      category: 'toolchain',
      summary:
          'The Apple engine build wrapper uses the underlying swiftc flag names for '
          'module name, bridging header and target. Shared GN rules now supply the '
          'Darwin target and simulator suffix mapping.',
      source: _minor350,
      section: 'iOS (189174)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_test_maintenance',
      category: 'unverified_issue',
      summary:
          'Updates Flutter test infrastructure for display links, keyboard '
          'animations, physical-device unit tests and shared Darwin plugin tests. '
          'Swift test migrations and test timing changes have unverified '
          'application relevance.',
      source: _minor350,
      section: 'iOS (188627, 189353, 189543, 189411, 190063, 190055, 190054, 190203, 190285, 187801, 190283, 190335)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_tool_device_cpu_arch',
      category: 'unverified_issue',
      summary:
          'Adds CPU architecture to the Flutter tool device model, uses the x64 '
          'spelling and consolidates the Android and Darwin architecture types. '
          'Application target impact is unverified.',
      source: _minor350,
      section: 'iOS (189207, 189478, 189315)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_keyboard_and_display_link_internals',
      category: 'unverified_issue',
      summary:
          'Ports the internal keyboard inset manager to Swift and moves '
          'display-link coordination to a shared, main-actor-initialized manager '
          'injected into engine clients. Application behavior remains unverified by '
          'these refactors.',
      source: _minor350,
      section: 'iOS (189425, 189492, 189749, 189751, 189752, 189764, 189815)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_accessibility_handler_lifetime',
      category: 'compatibility_fix',
      summary:
          'Fixes a potential use-after-free in the iOS accessibility bridge channel '
          'handler.',
      source: _minor350,
      section: 'iOS (189637)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_obsolete_renderer_internals',
      category: 'unverified_issue',
      summary:
          'Removes an unused antialiasing line shader and obsolete Skia selection '
          'parameters from the Impeller-only iOS renderer. The entries concern '
          'internal code.',
      source: _minor350,
      section: 'iOS (189619, 190416)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_obsolete_threading_plumbing',
      category: 'unverified_issue',
      summary:
          'Removes unused raster-thread merger plumbing for iOS platform views and '
          'a synchronous first-frame call that had become a no-op on the merged iOS '
          'thread.',
      source: _minor350,
      section: 'iOS (189753, 190432)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_workspace_optional_build',
      category: 'toolchain',
      summary:
          'Flutter can build iOS projects without Runner.xcworkspace, including '
          'Swift Package Manager projects using an Xcode project directly.',
      source: _minor350,
      section: 'iOS (186239)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_merged_thread_flag_validation',
      category: 'native_configuration',
      summary:
          'The iOS embedder rejects the raw '
          'merged-platform-ui-thread=mergeAfterLaunch flag because it uses merged '
          'platform and UI threads from launch.',
      source: _minor350,
      section: 'iOS (190051)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_engine_shell_teardown_race',
      category: 'compatibility_fix',
      summary:
          'Fixes an iOS engine shell use-after-free race when teardown overlaps '
          'first-frame waiting.',
      source: _minor350,
      section: 'iOS (190132)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_target_platform_architecture_split_revert',
      category: 'unverified_issue',
      summary:
          'The Flutter tool TargetPlatform platform and CPU architecture split was '
          'attempted and reverted after a postsubmit failure. Shipped applicability '
          'of that split is unverified by these entries.',
      source: _minor350,
      section: 'iOS (189479, 190258)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_device_screenshot_xcode27',
      category: 'toolchain',
      summary:
          'For iOS device screenshots, flutter screenshot uses devicectl with Xcode '
          '27 or later and drops the idevicescreenshot path.',
      source: _minor350,
      section: 'iOS (189091)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_nonrectangular_platform_view_revert',
      category: 'unverified_issue',
      summary:
          'Reverts an earlier nonrectangular platform view rendering change '
          'following a reported regression. The effect on a specific app remains '
          'unverified.',
      source: _minor350,
      section: 'iOS (190003)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_darwin_logger_thread_safety',
      category: 'compatibility_fix',
      summary:
          'The iOS and macOS Swift Logger accepts deferred messages and '
          'synchronizes shared mutable logging settings to prevent data races.',
      source: _minor350,
      section: 'iOS (190417, 190488)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_platform_view_test_context_reland',
      category: 'unverified_issue',
      summary:
          'Removes IOSContextNoop use in iOS platform view tests, reverts the '
          'change, and relands it. Application behavior is unverified by these test '
          'entries.',
      source: _minor350,
      section: 'iOS (190419, 190501, 190509)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_device_support_symbol_preparation',
      category: 'toolchain',
      summary:
          'Flutter invokes Xcode device support preparation for physical iOS '
          'debugging so the host has the device support symbols needed for launch.',
      source: _minor350,
      section: 'iOS (190369)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_metal_unavailable_startup',
      category: 'required_compatibility',
      summary:
          'The iOS embedder removes the no-op rendering fallback and fails '
          'immediately when Metal is unavailable, including in affected simulator '
          'environments.',
      source: _minor350,
      section: 'iOS (190590)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_internal_swift_symbol_visibility',
      category: 'unverified_issue',
      summary:
          'Marks InternalFlutterSwift and InternalFlutterSwiftCommon API members '
          'internal so the iOS framework can hide their symbols. Application use of '
          'these internals is unverified.',
      source: _minor350,
      section: 'iOS (190494)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_syslog_os_log_revert',
      category: 'unverified_issue',
      summary:
          'The notes record a switch from syslog to os_log and its explicit revert '
          'after device-lab failures. These entries leave a shipped logging '
          'migration unverified.',
      source: _minor350,
      section: 'iOS (190595, 190643)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_unit_test_host_and_coverage',
      category: 'unverified_issue',
      summary:
          'Removes unused OCMock imports and migrates Flutter’s iOS unit-test host '
          'to UIScene for iOS 27 simulator runs. Adds or improves repository tests '
          'for GPU state and task queues, FlutterEngineGroup, stylus pointers and '
          'headless execution. Application migration requirements come from '
          'separate UIScene guidance.',
      source: _minor350,
      section: 'iOS (190648, 190646, 190836, 191563, 191564, 191635)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_merged_thread_topology_cleanup',
      category: 'unverified_issue',
      summary:
          'Removes the old unmerged platform/UI thread branches from the iOS '
          'engine. Public routes to unmerged operation were already rejected at '
          'startup.',
      source: _minor350,
      section: 'iOS (190698)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_platform_view_background_guard',
      category: 'compatibility_fix',
      summary:
          'Guards deferred iOS platform-view composition when backgrounding has '
          'cleared the Flutter view, fixing an assertion-enabled scenario-test '
          'flake.',
      source: _minor350,
      section: 'iOS (190816)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_xcode_workspace_clean_opt_in',
      category: 'toolchain',
      summary:
          'After an initial revert, flutter clean skips Xcode workspace cleaning by '
          'default. Use --include-xcode-workspace to clean the iOS or macOS '
          'workspace with a supported Xcode. An explicit --scheme also requests the '
          'Xcode clean.',
      source: _minor350,
      section: 'iOS (190091, 190890, 191023)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_embedder_api_flag_documentation',
      category: 'unverified_issue',
      summary:
          'Documents the existing opt-in FLTEnableIOSEmbedderAPI switch used during '
          'the iOS embedder migration. Enabling it at this stage populates the '
          'engine procedure table and emits a log message.',
      source: _minor350,
      section: 'iOS (190828)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_unhandled_universal_links',
      category: 'compatibility_fix',
      summary:
          'Removes the iOS embedder’s manual Safari handoff when Flutter does not '
          'handle a universal link, including cold and warm app starts.',
      source: _minor350,
      section: 'iOS (185430)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_swift_package_resolution_and_cache',
      category: 'dependency',
      summary:
          'Removes -skipPackageUpdates from affected xcodebuild calls. Refreshes '
          'generated SwiftPM plugin manifest inputs while preserving relative paths '
          'for inter-plugin dependencies.',
      source: _minor350,
      section: 'iOS (190886, 188647)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_device_support_and_lldb_diagnostics',
      category: 'toolchain',
      summary:
          'Sets iOS Device Support symbol paths in LLDB when found and warns when '
          'symbols may be missing. On iOS 27 and later physical devices, the debug '
          'workflow processes LLDB stops manually.',
      source: _minor350,
      section: 'iOS (189993, 191434)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_engine_initial_gpu_availability',
      category: 'compatibility_fix',
      summary:
          'Preserves GPU state assigned before the iOS engine runs where safe. App '
          'and scene lifecycle checks still disable GPU use in the background, and '
          'an extension with no readable scene keeps its prior state.',
      source: _minor350,
      section: 'iOS (191055)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_device_test_and_benchmark_maintenance',
      category: 'unverified_issue',
      summary:
          'Removes the repository iOS debug workflow test and deep-link integration '
          'tests from bringup, moves a batch of driver tests to simulators, and '
          'pins the iOS compile benchmark builder to an M1 Mac.',
      source: _minor350,
      section: 'iOS (191141, 192459, 192463, 192472)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_tool_context_refactors',
      category: 'unverified_issue',
      summary:
          'Refactors Flutter tool dependency injection across runner contexts, '
          'executable entry points and Apple build tooling, and removes unused '
          'declarations. Project impact is unverified.',
      source: _minor350,
      section: 'iOS (190922, 191163, 190780)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_engine_gpu_property_deprecation',
      category: 'deprecation',
      summary:
          'Deprecates the public iOS FlutterEngine.isGpuDisabled property. The '
          'engine manages GPU availability and the property is slated for removal '
          'from the public API.',
      source: _minor350,
      section: 'iOS (191393)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_missing_xcode_diagnostics',
      category: 'toolchain',
      summary:
          'Handles missing or misconfigured Xcode in the shared project-info lookup '
          'and macOS build tooling with an actionable tool error.',
      source: _minor350,
      section: 'iOS (191180)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_touch_latency_vsync_pipeline',
      category: 'compatibility_fix',
      summary:
          'Adds a null-task-runner guard to the then-current touch-rate correction '
          'path. The later VSync cleanup removes that correction client and '
          'simplifies iOS touch dispatch to reduce touch-to-presentation latency.',
      source: _minor350,
      section: 'iOS (191641, 191444)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_swiftpm_disable_warning',
      category: 'deprecation',
      summary:
          'Warns when Swift Package Manager is disabled through Flutter '
          'configuration or pubspec.yaml. The warning announces a future '
          'requirement.',
      source: _minor350,
      section: 'iOS (188695)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_engine_main_thread',
      category: 'required_compatibility',
      summary:
          'Documents main-thread creation and startup for iOS FlutterEngine and '
          'checks the main thread when starting it. Custom app and app-extension '
          'embeddings must start the engine on the main queue.',
      source: _minor350,
      section: 'iOS (191626)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_platform_view_type_validation',
      category: 'compatibility_fix',
      summary:
          'Validates that the requested iOS or macOS platform view type is a string '
          'before creating the view.',
      source: _minor350,
      section: 'iOS (191777)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_devicectl_existing_process',
      category: 'toolchain',
      summary: 'Passes --terminate-existing when launching an iOS app via devicectl.',
      source: _minor350,
      section: 'iOS (191885)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_platform_view_factory_registry',
      category: 'unverified_issue',
      summary:
          'Changes internal iOS platform-view factory and gesture-policy registry '
          'keys to NSString. Project behavior changes are unverified.',
      source: _minor350,
      section: 'iOS (191855)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_shell_first_frame_callback',
      category: 'unverified_issue',
      summary:
          'Replaces the engine shell’s blocking first-frame wait with an '
          'asynchronous callback aligned with shell threading. Destroying the shell '
          'before its first frame leaves the callback uncalled.',
      source: _minor350,
      section: 'iOS (191841)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_semantics_parent_and_bounds',
      category: 'compatibility_fix',
      summary:
          'Preserves iOS semantics parents after reparenting and corrects '
          'OverlayPortal semantics bounds.',
      source: _minor350,
      section: 'iOS (189686, 192139)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_swiftpm_diagnostic_analytics',
      category: 'unverified_issue',
      summary:
          'Adds Flutter tool analytics for selected SwiftPM migration failures and '
          'Apple dependency-management warnings.',
      source: _minor350,
      section: 'iOS (191746)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_engine_repeat_run_result',
      category: 'compatibility_fix',
      summary:
          'Returns NO when run is called on an already running or terminated iOS '
          'FlutterEngine. Repeated destroyContext calls are safe no-ops.',
      source: _minor350,
      section: 'iOS (192465)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_engine_shell_setup_refactor',
      category: 'unverified_issue',
      summary:
          'Splits iOS FlutterEngine shell setup into internal helpers. Project '
          'behavior changes are unverified.',
      source: _minor350,
      section: 'iOS (192808)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_accessibility_bridge_reattachment',
      category: 'compatibility_fix',
      summary:
          'Rebinds the iOS accessibility bridge when an existing engine attaches to '
          'another FlutterViewController, preserving accessibility for add-to-app '
          'integrations that reuse an engine.',
      source: _minor350,
      section: 'iOS (187167)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_swiftpm_flavor_diagnostics',
      category: 'toolchain',
      summary:
          'Excludes schemes from local Swift packages from the list of Flutter '
          'flavors reported when flavor selection fails.',
      source: _minor350,
      section: 'iOS (191098)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_attach_mdns_socket_errors',
      category: 'toolchain',
      summary:
          'Allows flutter attach to fall back to log-based VM service discovery '
          'after an mDNS socket error. When mDNS is required on macOS, reports a '
          'UDP 5353 address-in-use conflict explicitly.',
      source: _minor350,
      section: 'iOS (191440)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_foreground_rendering_resume',
      category: 'compatibility_fix',
      summary:
          'Resumes iOS rendering at the foreground lifecycle transition, allowing '
          'frames to update while the app is foregrounded but still inactive.',
      source: _minor350,
      section: 'iOS (191350)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_ios_foldable_display_size',
      category: 'compatibility_fix',
      summary:
          'Reports display size from the correct UIScreen on iPhone Duo and updates '
          'it on fold or unfold.',
      source: _minor350,
      section: 'iOS (195690)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_android_gradle_validation',
      category: 'toolchain',
      summary:
          'Records an interim AGP 9-series warning update, adds '
          'unsupported-version handling, and checks dependency versions before '
          'accessing Android DSL extensions. Applying kotlin-android now '
          'surfaces the actual error.',
      source: _minor350,
      section: 'Android (189109, 193609, 195060, 195691)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_android_test_maintenance',
      category: 'unverified_issue',
      summary:
          'Updates Flutter repository tests and their tooling, including '
          'Mockito and MockK usage, Robolectric, compileSdkExtension warning '
          'coverage, and JDK 25 engine testing. Project impact is unverified.',
      source: _minor350,
      section: 'Android (189280, 189281, 189804, 189884, 191281, 192117, 193369, 193470)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_android_api37_flutter_library_loader',
      category: 'compatibility_fix',
      summary:
          'The Android embedding loads libflutter.so through the platform '
          'loader on Android 17 (API 37) and later, where ReLinker fallback '
          'loading is incompatible with read-only library requirements.',
      source: _minor350,
      section: 'Android (189146)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_android_ndk_build_configuration',
      category: 'toolchain',
      summary: 'forceNdkDownload skips CMake configuration when the build uses ndk-build.',
      source: _minor350,
      section: 'Android (187201)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_android_engine_gradle_dependencies',
      category: 'dependency',
      summary:
          'The Flutter engine build updates its AGP dependency to 9.1.0 and '
          'then to 9.3.1, with Gradle 9.5.0 in the latter update.',
      source: _minor350,
      section: 'Android (189417, 193265)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_android_hcpp_rendering_fixes',
      category: 'compatibility_fix',
      summary:
          'HCPP fixes a clip rectangle lag during scrolling, a rotation '
          'deadlock, a SurfaceControl transaction-list race, and a '
          'SurfaceControl transaction lifetime error.',
      source: _minor350,
      section: 'Android (189946, 190638, 192606, 192969)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_android_hcpp_build_switch',
      category: 'optional_modernization',
      summary: 'Adds the --[no-]enable-hcpp build switch and passes it through the Gradle manifest transformation.',
      source: _minor350,
      section: 'Android (189955)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_android_accessibility_runtime_guards',
      category: 'compatibility_fix',
      summary:
          'Handles a missing bold-text setting field on noncompliant vendor '
          'runtimes and isolates the API 34 high-contrast listener behind an '
          'API-specific implementation.',
      source: _minor350,
      section: 'Android (190972, 192502)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_android_deferred_library_search_order',
      category: 'compatibility_fix',
      summary:
          'Corrects the deferred native library search order so Android '
          'prefers OS-installed signed APKs over app-writable shared libraries.',
      source: _minor350,
      section: 'Android (189145)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_android_gradle_internal_maintenance',
      category: 'unverified_issue',
      summary:
          'Extracts internal Gradle utilities and adds repository-specific '
          'instructions for contributors. Application impact is unverified.',
      source: _minor350,
      section: 'Android (190957, 191486)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_android_detached_view_frame_guards',
      category: 'compatibility_fix',
      summary:
          'Guards platform-view frame completion after a FlutterView '
          'detaches and skips engine frame scheduling on a detached FlutterJNI.',
      source: _minor350,
      section: 'Android (190612, 191204)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_android_embedding_flag_fixes',
      category: 'compatibility_fix',
      summary:
          'Fixes Android embedding handling for --enable-software-rendering '
          'and --merged-platform-ui-thread.',
      source: _minor350,
      section: 'Android (191321, 193901)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_android_platform_view_edge_clipping',
      category: 'compatibility_fix',
      summary:
          'Fixes one-pixel Android platform-view edge clipping by retaining '
          'floating-point precision where possible and rounding otherwise.',
      source: _minor350,
      section: 'Android (190311)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_android_gradle_public_dsl',
      category: 'toolchain',
      summary:
          'Moves Flutter dependency wiring, plugin build-type initialization, '
          'and NDK fallback handling to public Android Gradle Plugin DSL APIs.',
      source: _minor350,
      section: 'Android (191218, 191606, 192116)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_android_app_links_application_id',
      category: 'native_configuration',
      summary:
          'The Gradle app link settings task uses the resolved variant '
          'application ID. This affects generated settings when the ID differs '
          'from the namespace.',
      source: _minor350,
      section: 'Android (189488)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_android_builtin_kotlin_validation',
      category: 'toolchain',
      summary: 'Flutter skips standalone Kotlin Gradle Plugin minimum-version validation when the project uses AGP built-in Kotlin.',
      source: _minor350,
      section: 'Android (192206)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_android_external_texture_registration',
      category: 'compatibility_fix',
      summary: 'Removes an Android external texture registration race.',
      source: _minor350,
      section: 'Android (192951)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_android_template_gradle_version',
      category: 'toolchain',
      summary: 'Updates the Android project templates to AGP 9.3.1 for Android 17 support.',
      source: _minor350,
      section: 'Android (193262)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_android_gradle_assets_and_apk_outputs',
      category: 'toolchain',
      summary:
          'Moves Flutter assets to a generated Android app assets directory '
          'and migrates APK copying and per-ABI version codes to the AGP variant API.',
      source: _minor350,
      section: 'Android (192488, 193693)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_android_sdk37_defaults_scope',
      category: 'unverified_issue',
      summary:
          'The engine defaults update targets SDK 37. A separate broader '
          'Flutter repository SDK 37 defaults change was reverted. App defaults '
          'remain unverified by these release-note entries.',
      source: _minor350,
      section: 'Android (190429, 193307, 193891)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_android_vulkan_driver_guard',
      category: 'compatibility_fix',
      summary: 'Skips most Vulkan initialization for drivers already known to have issues.',
      source: _minor350,
      section: 'Android (193875)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_android_gradle_add_to_app_variant_api',
      category: 'toolchain',
      summary:
          'Uses the AGP variant API for add-to-app Android modules and moves '
          'the AAR initialization script to public AGP APIs.',
      source: _minor350,
      section: 'Android (193717, 195640)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_android_display_list_antialias',
      category: 'compatibility_fix',
      summary:
          'Aligns default antialiasing across the paint implementations used '
          'by display lists so their initial state agrees.',
      source: _minor350,
      section: 'Android (193939)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_windows_embedder_test_maintenance',
      category: 'unverified_issue',
      summary:
          'Disables flaky Windows CI tests, migrates embedder tests to FFI, '
          'and adds ANGLE OpenGL compositor coverage at D3D11 feature level '
          '10_0. Project impact is unverified by these test changes.',
      source: _minor350,
      section: 'Windows (189477, 190615, 191822, 194114)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_windows_clipboard_null_character',
      category: 'compatibility_fix',
      summary:
          'Preserves clipboard text after embedded null characters by '
          'substituting the Unicode replacement character at each null.',
      source: _minor350,
      section: 'Windows (188652)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_windows_pointer_capture',
      category: 'compatibility_fix',
      summary:
          'Captures non-primary mouse buttons and ignores uncaptured mouse '
          'movement during Windows drags.',
      source: _minor350,
      section: 'Windows (188394, 190029)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_windows_multisample_rendering',
      category: 'compatibility_fix',
      summary:
          'Uses offscreen multisampling where implicit MSAA is unavailable '
          'and resolves multisampled content directly to the swapchain in '
          'the optimized ANGLE rendering path.',
      source: _minor350,
      section: 'Windows (190256, 193133)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_windows_accessibility_enabled_state',
      category: 'compatibility_fix',
      summary:
          'Propagates enabled and read-only state changes through Windows '
          'accessibility notifications.',
      source: _minor350,
      section: 'Windows (190507)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_desktop_flutter_gpu_setting',
      category: 'optional_modernization',
      summary:
          'The Linux and Windows embedders expose a project-level opt-in '
          'for Flutter GPU, including in release builds. Flutter GPU requires Impeller.',
      source: _minor350,
      section: 'Windows (190684)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_desktop_doctor_extension_diagnostics',
      category: 'toolchain',
      summary: 'Connects Flutter tool extension diagnostics to flutter doctor.',
      source: _minor350,
      section: 'Windows (191162)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_windows_opengl_es3_context',
      category: 'native_configuration',
      summary:
          'The Windows ANGLE context tries OpenGL ES 3 and falls back to '
          'OpenGL ES 2 where needed.',
      source: _minor350,
      section: 'Windows (191516)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_windows_popup_position_crash',
      category: 'compatibility_fix',
      summary: 'Fixes a null dereference while updating a Windows host popup position.',
      source: _minor350,
      section: 'Windows (191479)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_windows_archive_extraction_revert',
      category: 'unverified_issue',
      summary:
          'The release notes record a change to native tar with PowerShell '
          'fallback and its subsequent revert. Shipped extraction behavior '
          'is unverified by these entries.',
      source: _minor350,
      section: 'Windows (192298, 193161)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_windows_opengl_es2_backing_store',
      category: 'compatibility_fix',
      summary:
          'Uses unsized texture formats for backing stores when ANGLE '
          'provides an OpenGL ES 2 context, preventing black windows on '
          'affected graphics configurations.',
      source: _minor350,
      section: 'Windows (192917)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_windows_platform_timer_and_tasks',
      category: 'compatibility_fix',
      summary:
          'Wakes the Windows timer thread when an earlier timer is queued '
          'and fixes platform-thread tasks being canceled before they run.',
      source: _minor350,
      section: 'Windows (193181, 193412)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_windows_multiwindow_view_lifecycle',
      category: 'compatibility_fix',
      summary:
          'Windows multi-window applications can remove the first view when '
          'its window closes. The legacy single-view controller keeps its '
          'implicit view.',
      source: _minor350,
      section: 'Windows (193174)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_windows_multiwindow_hot_restart',
      category: 'toolchain',
      summary:
          'Adds hot restart support for Windows multi-window applications.',
      source: _minor350,
      section: 'Windows (193225)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_linux_internal_renderer_ownership',
      category: 'unverified_issue',
      summary:
          'Splits the Linux view renderer into OpenGL and software backends '
          'and moves ownership of compositor frames to the renderers. The '
          'effect on applications is unverified by these refactors.',
      source: _minor350,
      section: 'Linux (188824, 189162)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_linux_window_geometry_signal',
      category: 'compatibility_fix',
      summary:
          'Fixes a Linux null dereference in the moved-to-rect signal and '
          'connects the handler after the window is realized.',
      source: _minor350,
      section: 'Linux (189152, 191773)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_linux_optional_opengl_capabilities',
      category: 'compatibility_fix',
      summary:
          'Makes glBlitFramebuffer optional in the Linux OpenGL compositor '
          'and allows a framebuffer without a depth/stencil buffer.',
      source: _minor350,
      section: 'Linux (189476, 192156)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_linux_input_lifecycle',
      category: 'compatibility_fix',
      summary:
          'Fixes a potential touch-manager list leak and cancels active '
          'input when Linux stops delivering events.',
      source: _minor350,
      section: 'Linux (190518, 192277)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_linux_accessibility_heading_text',
      category: 'compatibility_fix',
      summary: 'Exposes Linux accessibility heading text through AtkText.',
      source: _minor350,
      section: 'Linux (188005)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_linux_multisample_rendering',
      category: 'compatibility_fix',
      summary: 'Fixes MSAA in the Linux embedder.',
      source: _minor350,
      section: 'Linux (191379)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_linux_wayland_subsurface_renderer',
      category: 'native_configuration',
      summary:
          'The Linux OpenGL path selects the EGL subsurface renderer on '
          'Wayland and uses the standard OpenGL renderer elsewhere.',
      source: _minor350,
      section: 'Linux (191389)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_linux_subsurface_rendering_fixes',
      category: 'compatibility_fix',
      summary:
          'Fixes black windows in the subsurface renderer and black tooltips '
          'and popups on Wayland. Keeps the frame at the top as a subsurface resizes.',
      source: _minor350,
      section: 'Linux (191850, 192408, 192910)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_linux_opengl_frame_contexts',
      category: 'compatibility_fix',
      summary:
          'Waits for rendered frames before use in another OpenGL context, '
          'introduces synchronization fences, removes the unused EGLImage '
          'sharing path, and keeps a context available during GTK drawing.',
      source: _minor350,
      section: 'Linux (192094, 192150, 192098, 192137)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_linux_view_rendering_lifecycle',
      category: 'compatibility_fix',
      summary:
          'Clears empty frames, requests a frame when a view starts rendering, '
          'and handles view destruction before rendering completes.',
      source: _minor350,
      section: 'Linux (192461, 192911, 193268)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_linux_flutter_tool_global_refactor',
      category: 'unverified_issue',
      summary:
          'Moves build targets, tester devices, application packages and '
          'tool utilities away from global state. Project impact is unverified.',
      source: _minor350,
      section: 'Linux (193647)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_web_canvas_layout',
      category: 'compatibility_fix',
      summary:
          'Keeps the base CanvasKit canvas in normal flow, corrects RenderCanvas '
          'CSS size drift, and fixes sizing inside custom elements.',
      source: _minor350,
      section: 'Web (188337, 188797, 184961)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_web_chrome_test_and_launcher',
      category: 'toolchain',
      summary:
          'Rolls framework tests to Chrome 145 and updates launch options. '
          'Flutter Chrome launchers disable background networking and GCM and '
          'filter nonfatal Chromium D-Bus diagnostics from stderr.',
      source: _minor350,
      section: 'Web (182861, 190841, 190669)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_web_draw_atlas_filter_quality',
      category: 'compatibility_fix',
      summary:
          'CanvasKit and Skwasm honor Paint.filterQuality in Canvas.drawAtlas.',
      source: _minor350,
      section: 'Web (186108)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_web_cjk_font_fallback',
      category: 'compatibility_fix',
      summary: 'Falls back to full CJK fonts when split font slices lack a character.',
      source: _minor350,
      section: 'Web (188890)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_web_wasm_deferred_loading',
      category: 'optional_modernization',
      summary:
          'Adds opt-in deferred module loading for Wasm builds. The loader '
          'passes module bytes or a resolved response to the compiler callback.',
      source: _minor350,
      section: 'Web (189308, 190140)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_web_pointer_and_scroll_input',
      category: 'compatibility_fix',
      summary:
          'Cancels touch pointers abandoned by WebKit mid-gesture, applies '
          'system cursors across views, and fixes macOS web scroll-axis reversal '
          'when using modifier keys.',
      source: _minor350,
      section: 'Web (189608, 185080, 189506)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_web_render_resource_lifetimes',
      category: 'compatibility_fix',
      summary:
          'Awaits image codec creation, guards access to disposed pictures, '
          'retains image sources until picture disposal, and defers disposal of '
          'stale cached paths to the frame arena.',
      source: _minor350,
      section: 'Web (188910, 191224, 192516, 192072)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_web_impeller_shader_filter_quality',
      category: 'optional_modernization',
      summary:
          'Impeller adds an optional filterQuality argument to '
          'ImageFilter.shader for input sampling.',
      source: _minor350,
      section: 'Web (188544)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_web_repository_maintenance',
      category: 'unverified_issue',
      summary:
          'Updates repository documentation, formatting, test labels and '
          'internal declarations, and cleans up DDC build targets and stale '
          'download_jdk references. Project impact is unverified.',
      source: _minor350,
      section: 'Web (190326, 191164, 192669, 191342, 193193, 193562)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_web_shared_rendering_frontend',
      category: 'unverified_issue',
      summary:
          'Consolidates CanvasKit and Skwasm image decoding, vertices, filters '
          'and shaders, and reorganizes path and fragment-shader internals. '
          'Application impact from these refactors is unverified.',
      source: _minor350,
      section: 'Web (188573, 190563, 190314, 189086, 191021, 191232, 191451)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_web_dart2wasm_browser_selection',
      category: 'required_compatibility',
      summary:
          'Flutter uses dart2wasm probes for Wasm selection, including native '
          'js-string built-ins and try_table. An opt-in still requires '
          'capability checks. Firefox before 147 rejects dart2wasm and can '
          'select a compatible JavaScript build when available.',
      source: _minor350,
      section: 'Web (183835, 193090, 193180, 193271)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_web_frame_rendering_lifecycle',
      category: 'compatibility_fix',
      summary:
          'Handles platform views disposed mid-frame, waits for rendering before '
          'sending the first-frame event, and makes shared offscreen surface '
          'resizing and rendering atomic.',
      source: _minor350,
      section: 'Web (190071, 189500, 195839)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_web_wasm_dry_run_package_version',
      category: 'toolchain',
      summary:
          'Anchors the Wasm dry-run regular expression for extracting package '
          'versions.',
      source: _minor350,
      section: 'Web (190691)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_web_wimp_multithreading_history',
      category: 'unverified_issue',
      summary:
          'Records Wimp multithreading enablement, two reverts and later '
          're-enablement, plus a diagnostic for unimplemented wimp_heavy. '
          'Runtime applicability to a selected application is unverified.',
      source: _minor350,
      section: 'Web (189945, 190626, 191424, 191423, 191747)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_web_paragraph_layout_and_rasterization',
      category: 'compatibility_fix',
      summary:
          'Corrects WebParagraph subpixel stretching, glyph clipping, pixel '
          'snapping, range boxes and newline wrapping. TextStyle and '
          'ParagraphStyle honor kTextHeightNone.',
      source: _minor350,
      section: 'Web (191030, 191419, 191736, 189858, 193733)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_web_accessibility_semantics_and_focus',
      category: 'compatibility_fix',
      summary:
          'Corrects the WebKit semantics host offset and scopes mobile semantics '
          'placeholders to their views. Also propagates slider aria-labels to '
          'the inner input and skips non-focusable default route focus '
          'containers.',
      source: _minor350,
      section: 'Web (190486, 190856, 192964, 194138)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_web_felt_local_goldens',
      category: 'toolchain',
      summary:
          'felt test supports local screenshot and golden testing against cached '
          'Skia Gold baselines.',
      source: _minor350,
      section: 'Web (191318)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_web_interim_dart_sdk_roll',
      category: 'unverified_issue',
      summary:
          'Records a two-revision Dart SDK roll during development. The stable '
          'release SDK identity comes from the official archive.',
      source: _minor350,
      section: 'Web (192943)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_web_browser_locale_fallback',
      category: 'compatibility_fix',
      summary:
          'Skips invalid browser locale tags during startup and falls back to '
          'the default locale when none are valid.',
      source: _minor350,
      section: 'Web (190651)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_web_wasm_cross_origin_storage',
      category: 'compatibility_fix',
      summary:
          'Streams Wasm into Cross-Origin Storage when available and updates '
          'file-handle detection and calls to the current getFileHandle API.',
      source: _minor350,
      section: 'Web (188010, 193953)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_web_firefox_ci_coverage',
      category: 'unverified_issue',
      summary:
          'Expands Flutter Web Engine CI with Firefox Skwasm and cross-origin '
          'isolation cases, fail-fast felt loader diagnostics, Xvfb lifecycle '
          'changes and regression coverage for the pre-147 guard. Project test '
          'applicability is unverified.',
      source: _minor350,
      section: 'Web (193187, 193510, 193667)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_web_tool_posix_spawn_paths',
      category: 'toolchain',
      summary:
          'Corrects relative executable paths used by Flutter tools and '
          'repository runners under posix_spawn, including Gradle wrapper paths.',
      source: _minor350,
      section: 'Web (193595)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_web_browser_history_percent_encoding',
      category: 'compatibility_fix',
      summary:
          'routeInformationUpdated preserves percent escapes in the route URI '
          'path, query and fragment written to browser history.',
      source: _minor350,
      section: 'Web (189835)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_web_impeller_render_target_cache',
      category: 'compatibility_fix',
      summary:
          'Impeller clears cached render targets on low-memory notifications and '
          'adds a cache-clearing hook for test isolation.',
      source: _minor350,
      section: 'Web (193497)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_web_ios_toolbar_view_resize',
      category: 'compatibility_fix',
      summary:
          'On iOS the full-page web view can grow into newly available visual '
          'viewport height when the browser toolbar collapses.',
      source: _minor350,
      section: 'Web (193744)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_wasm_web_hot_restart',
      category: 'toolchain',
      summary: 'Fixes hot restart for WebAssembly web development builds.',
      source: _minor350,
      section: 'Tooling (187898)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_windows_native_assets_visual_studio',
      category: 'toolchain',
      summary:
          'Windows native asset compiler discovery now honors mustMatchAppBuild. A '
          'missing Visual Studio toolchain is an error when the configuration must '
          'match an app build.',
      source: _minor350,
      section: 'Tooling (186788)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_adb_device_listing_parser',
      category: 'toolchain',
      summary:
          'Fixes Android device serial parsing when adb devices -l output includes '
          'attributes without keys.',
      source: _minor350,
      section: 'Tooling (189369)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_repository_test_maintenance',
      category: 'unverified_issue',
      summary:
          'Extends widget preview test analysis to Windows, updates a Gradle test '
          'fixture, temporarily skips an emulator test and removes old debug '
          'adapter test logging. Project impact is unverified.',
      source: _minor350,
      section: 'Tooling (189283, 189466, 189879, 189282)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_web_experimental_hot_reload_flag_removal',
      category: 'required_compatibility',
      summary:
          'Removes --web-experimental-hot-reload and its negated form from the '
          'Flutter CLI. Web hot reload is enabled by default where supported.',
      source: _minor350,
      section: 'Tooling (185994)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_plugin_example_template_formatting',
      category: 'toolchain',
      summary:
          'Formats the example Dart code generated by the Flutter plugin template '
          'to match dart format.',
      source: _minor350,
      section: 'Tooling (188382)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_flutter_tool_pub_dependency_rolls',
      category: 'dependency',
      summary:
          'Rolls pinned Flutter tool Pub dependencies and updates the Flutter '
          'repository lockfile.',
      source: _minor350,
      section: 'Tooling (189454, 189515, 189596)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_flutter_test_wasm_caching',
      category: 'toolchain',
      summary:
          'Adds caching for Wasm requests in the Flutter web test server to '
          'mitigate repeat-fetch hangs.',
      source: _minor350,
      section: 'Tooling (189623)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_xcode_generated_settings_validation',
      category: 'native_configuration',
      summary:
          'Flutter Xcode build, prepare and embed operations validate generated '
          'settings such as the Flutter SDK path, build directory, app version and '
          'build number. Missing settings now produce an actionable error.',
      source: _minor350,
      section: 'Tooling (187772)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_startup_vm_service_log_capture',
      category: 'toolchain',
      summary:
          'flutter run and flutter drive subscribe to device logs before connecting '
          'to the VM Service. On connection failure, an internal configurable delay '
          'lets buffered logs flush.',
      source: _minor350,
      section: 'Tooling (187202)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_macos_android_studio_spotlight_timeout',
      category: 'toolchain',
      summary:
          'Bounds Spotlight queries used to find Android Studio on macOS and falls '
          'back to standard locations on failure. Completed queries return without '
          'waiting out the timeout.',
      source: _minor350,
      section: 'Tooling (189461, 189952)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_repository_upgrade_suite_setup',
      category: 'unverified_issue',
      summary:
          'Disables execution-order shuffling and initializes Cache.flutterRoot at '
          'the start of the Flutter repository upgrade test suite. Project test '
          'applicability is unverified.',
      source: _minor350,
      section: 'Tooling (189920, 189937)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_devtools_shared_tool_dependency',
      category: 'dependency',
      summary:
          'Updates Flutter tool pins to devtools_shared 13.1.0 and DDS 5.4.0.',
      source: _minor350,
      section: 'Tooling (189507)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_web_plugin_registrant_invalidation',
      category: 'toolchain',
      summary:
          'Invalidates the web entrypoint target when plugin inputs change so the '
          'generated plugin registrant is refreshed.',
      source: _minor350,
      section: 'Tooling (189460)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_androidx_gradle_property_parsing',
      category: 'native_configuration',
      summary:
          'Reads android.useAndroidX as a Gradle property, honoring valid spacing '
          'and ignoring commented-out values.',
      source: _minor350,
      section: 'Tooling (188372)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_repository_ci_dependencies',
      category: 'unverified_issue',
      summary:
          'Updates Flutter repository infrastructure by removing an obsolete '
          'tools dependency from the Android SDK bundle, redistributing '
          'host-architecture tests, resolving a source merge conflict, and '
          'rolling pub dependencies.',
      source: _minor350,
      section: 'Tooling (189962, 189470, 190544, 190605)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_canvaskit_test_content_length',
      category: 'toolchain',
      summary:
          'The flutter test web server sends Content-Length for CanvasKit files '
          'to avoid chunked responses implicated in Chrome 145 Wasm test hangs.',
      source: _minor350,
      section: 'Tooling (190155)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_adb_device_list_connection_state',
      category: 'toolchain',
      summary:
          'Flutter device discovery uses the ADB connection-state field when '
          'parsing device lists, including rows with long or spaced wireless '
          'serials.',
      source: _minor350,
      section: 'Tooling (189973)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_macos_impeller_option_analytics',
      category: 'unverified_issue',
      summary:
          'Adds Flutter tool analytics for opting in or out of Impeller on '
          'macOS.',
      source: _minor350,
      section: 'Tooling (190220)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_java_gradle_failure_diagnostic',
      category: 'toolchain',
      summary:
          'After a failed Android Gradle invocation, Flutter checks for a Java '
          'and Gradle incompatibility when it can detect Java and read the '
          'wrapper version and dependency validation is enabled. A detected '
          'mismatch produces an actionable diagnostic.',
      source: _minor350,
      section: 'Tooling (189997)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_widget_preview_preferences_filesystem',
      category: 'unverified_issue',
      summary:
          'Uses the DevTools file-system extension for the Flutter widget '
          'preview preferences path.',
      source: _minor350,
      section: 'Tooling (190360)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_azure_metadata_startup_resilience',
      category: 'toolchain',
      summary:
          'Treats unexpected Azure environment-detection errors as a '
          'best-effort failure so the Flutter CLI can start.',
      source: _minor350,
      section: 'Tooling (189457)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_wasm_legacy_js_interop_diagnostics',
      category: 'toolchain',
      summary:
          'Forwards dart2wasm compiler diagnostics, adds migration guidance '
          'when build or dry-run output identifies legacy JavaScript interop '
          'imports, and reports failed Wasm compilation as a tool error.',
      source: _minor350,
      section: 'Tooling (190476)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_web_record_use_flag_reland',
      category: 'toolchain',
      summary:
          'After a test-related revert and reland, Flutter omits the redundant '
          '--enable-experiment=record-use flag from dart2js and dart2wasm '
          'invocations, including Wasm dry runs. Record-use output switches '
          'remain controlled by the feature setting.',
      source: _minor350,
      section: 'Tooling (190475, 190583, 190591)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_windows_locked_files_during_clean',
      category: 'toolchain',
      summary:
          'On Windows, flutter clean can stop Gradle daemons and retry deleting '
          'locked build files when explicitly requested with --stop-gradle or '
          'accepted at the interactive prompt.',
      source: _minor350,
      section: 'Tooling (190095)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_pub_workspace_platform_tooling_scope',
      category: 'toolchain',
      summary:
          'During flutter pub get workspace processing, regenerates platform '
          'tooling only for packages whose resolved dependency graph reaches '
          'Flutter directly or transitively.',
      source: _minor350,
      section: 'Tooling (189705)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_windows_impellerc_policy_diagnostics',
      category: 'toolchain',
      summary:
          'Recognizes Windows error 4551 when application control blocks '
          'impellerc and uses the existing policy-block diagnostic path.',
      source: _minor350,
      section: 'Tooling (190108)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_native_assets_cleanup_disappearing_file',
      category: 'toolchain',
      summary:
          'Handles native asset files that disappear between enumeration and '
          'deletion during cleanup.',
      source: _minor350,
      section: 'Tooling (190102)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_dap_devtools_error_deep_links',
      category: 'toolchain',
      summary:
          'Extracts DevTools deep-link URLs from Flutter error diagnostics and '
          'forwards them to debug adapter clients as a dedicated event when an '
          'error summary is available.',
      source: _minor350,
      section: 'Tooling (190455)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_utf8_literal_replacement_character',
      category: 'toolchain',
      summary:
          'Distinguishes a valid UTF-8 encoding of U+FFFD from malformed UTF-8 '
          'in Flutter tool decoding.',
      source: _minor350,
      section: 'Tooling (188901)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_test_repeated_boolean_tags',
      category: 'toolchain',
      summary:
          'Flutter test preserves every repeated --tags and --exclude-tags '
          'argument and passes boolean expressions to the test runner without '
          'comma splitting.',
      source: _minor350,
      section: 'Tooling (190541)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_desktop_integration_log_lifetime',
      category: 'toolchain',
      summary:
          'Keeps desktop device logs open across integration test processes while '
          'using a separate per-launch log stream for VM Service discovery.',
      source: _minor350,
      section: 'Tooling (189192)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_windows_impellerc_unicode_paths',
      category: 'toolchain',
      summary:
          'Fixes impellerc failures on Windows paths containing Unicode characters '
          'and captures compiler output to improve diagnostics.',
      source: _minor350,
      section: 'Tooling (190112)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_wasm_chrome_test_launch_options',
      category: 'toolchain',
      summary:
          'Removes the --disable-dev-shm-usage launch option from Chrome runs for '
          'Flutter Wasm tests.',
      source: _minor350,
      section: 'Tooling (190470)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_dependency_license_and_plugin_metadata_validation',
      category: 'toolchain',
      summary:
          'Confines dependency-declared license reads to the declaring package and '
          'validates plugin class and package identifiers before generating '
          'registration code.',
      source: _minor350,
      section: 'Tooling (189159, 189156)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_main_wasm_test_content_length',
      category: 'toolchain',
      summary:
          'The Flutter web test server sends Content-Length for main.dart.wasm to '
          'avoid chunked responses that could hang affected Chrome WebAssembly '
          'tests.',
      source: _minor350,
      section: 'Tooling (190584)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_precache_host_arch_selection',
      category: 'optional_modernization',
      summary:
          'flutter precache can select x64 or arm64 host artifacts on supported '
          'operating systems. The explicit --host-arch option takes precedence over '
          'FLUTTER_HOST_ARCH.',
      source: _minor350,
      section: 'Tooling (190480)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_web_define_run_mode_forwarding',
      category: 'toolchain',
      summary:
          'Forwards --web-define values to the web builder across run '
          'configurations, including profile, release and debug Wasm, and through '
          'flutter drive and web hot restart.',
      source: _minor350,
      section: 'Tooling (189622)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_nested_workspace_member_hot_reload',
      category: 'toolchain',
      summary:
          'Hot reload resolves changed files to the most specific package URI when '
          'a workspace member is nested under the root package lib directory.',
      source: _minor350,
      section: 'Tooling (190540)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_parallel_xcode_swift_package_generation',
      category: 'toolchain',
      summary:
          'Serializes Flutter Swift package preparation across parallel Xcode '
          'builds and cleans obsolete package links without recreating the shared '
          'directory.',
      source: _minor350,
      section: 'Tooling (188451)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_cocoapods_dependency_deployment_inheritance',
      category: 'native_configuration',
      summary:
          'CocoaPods dependencies, including transitive dependencies, below the '
          'Xcode 27 iOS or macOS deployment minimum can inherit the higher Runner '
          'deployment target.',
      source: _minor350,
      section: 'Tooling (190677)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_dart_define_file_bom_decoding',
      category: 'toolchain',
      summary:
          'Accepts UTF-16 little- or big-endian files with a byte-order mark and '
          'UTF-8 files with a byte-order mark for --dart-define-from-file. Decoding '
          'failures produce a Flutter tool error.',
      source: _minor350,
      section: 'Tooling (190547)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_debug_multiline_expression_protocol',
      category: 'toolchain',
      summary:
          'Uses structured JSON input to send debug expressions to the frontend '
          'server so multiline expressions are evaluated as a unit.',
      source: _minor350,
      section: 'Tooling (190722)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_windows_native_assets_dart_executable',
      category: 'toolchain',
      summary:
          'Passes the .exe suffix for the Windows Dart executable so the native '
          'assets build runner launches it directly.',
      source: _minor350,
      section: 'Tooling (190761)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_linux_template_window_decoration',
      category: 'native_configuration',
      summary:
          'New Linux application runners omit the GTK header bar by default and use '
          'standard window decorations.',
      source: _minor350,
      section: 'Tooling (190120)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_daemon_platform_fields_history',
      category: 'unverified_issue',
      summary:
          'The release notes record removal of the legacy platforms key. Later tool '
          'changes restore it, and the tagged daemon getSupportedPlatforms '
          'responses contain both platforms and platformTypes.',
      source: _minor350,
      section: 'Tooling (190631)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_desktop_build_version_metadata',
      category: 'toolchain',
      summary:
          'Forwards explicit --build-name and --build-number values through the '
          'desktop build backend to the generated version.json.',
      source: _minor350,
      section: 'Tooling (190130)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_repository_pub_dependency_roll_190838',
      category: 'dependency',
      summary:
          'Rolls Flutter repository and Flutter tool Pub dependency pins and '
          'updates the repository lockfile.',
      source: _minor350,
      section: 'Tooling (190838)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_pub_workspace_resolution_refresh',
      category: 'toolchain',
      summary:
          'Finds the package configuration at the Pub workspace root and delegates '
          'the resolution freshness check to pub check-resolution-up-to-date.',
      source: _minor350,
      section: 'Tooling (186740)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_experimental_faster_testing_package_base_uri',
      category: 'toolchain',
      summary:
          'Resolves relative package roots against the package configuration file '
          'URI when experimental faster testing is enabled.',
      source: _minor350,
      section: 'Tooling (190875)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_repository_tool_workspace_and_containers',
      category: 'unverified_issue',
      summary:
          'Sets up the Flutter Tools repository Pub Workspace and prototype '
          'subpackages, adjusts the repository package updater to exclude local '
          'dependencies from temporary forced-upgrade inputs, and adds internal '
          'dependency injection containers and bootstrap code.',
      source: _minor350,
      section: 'Tooling (190733, 190944, 190724)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_repository_test_and_ci_maintenance',
      category: 'unverified_issue',
      summary:
          'Consolidates Flutter WebDevFS test fixtures, stops building the '
          'repository’s ci/android_debug_x86 artifact, and switches repository '
          'tests to the Gradle binary distribution.',
      source: _minor350,
      section: 'Tooling (190892, 190951, 190738)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_unused_standard_icon_fonts',
      category: 'toolchain',
      summary:
          'With icon tree shaking enabled, built-in Material and Cupertino icon '
          'fonts are reduced even when the build references zero icons from '
          'them.',
      source: _minor350,
      section: 'Tooling (190905)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_widget_preview_discovery_retries',
      category: 'toolchain',
      summary:
          'Times out and retries Widget Preview discovery requests after '
          'transient failures, and stops retrying during disposal or tool '
          'shutdown.',
      source: _minor350,
      section: 'Tooling (190929)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_analyze_workspace_completion',
      category: 'toolchain',
      summary:
          'One-shot flutter analyze uses the analysis server’s '
          'workspace-completion request to wait for server and plugin startup '
          'and in-progress analysis. Watch mode continues to use progress '
          'notifications.',
      source: _minor350,
      section: 'Tooling (190843)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_test_configuration_presets',
      category: 'toolchain',
      summary:
          'flutter test accepts repeatable --preset or -P options and passes '
          'named dart_test.yaml presets through to package:test.',
      source: _minor350,
      section: 'Tooling (190878)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_debug_adapter_library_imports',
      category: 'unverified_issue',
      summary:
          'Migrates Flutter tool Debug Adapter Protocol imports from DDS to the '
          'dap_adapters package.',
      source: _minor350,
      section: 'Tooling (190667)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_web_test_host_play_element',
      category: 'toolchain',
      summary:
          'Adds the play element expected by package:test to Flutter’s browser '
          'test host page and avoids the missing-element warning.',
      source: _minor350,
      section: 'Tooling (190675)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_xcode_preaction_swift_environment',
      category: 'toolchain',
      summary:
          'The Darwin add-to-app Xcode pre-action template isolates Swift tool '
          'builds from the inherited Xcode build environment while passing PATH '
          'and DEVELOPER_DIR.',
      source: _minor350,
      section: 'Tooling (190848)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_debug_adapter_early_process_exit',
      category: 'toolchain',
      summary:
          'Flutter debug adapters fail initialization promptly when the target '
          'exits before debugger startup completes.',
      source: _minor350,
      section: 'Tooling (190931)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_snapshotter_internal_simulator_flag',
      category: 'toolchain',
      summary:
          'Stops passing the obsolete --no-sim-use-hardfp option to the Dart '
          'AOT snapshot generator.',
      source: _minor350,
      section: 'Tooling (190790)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_plugin_registrant_input_validation',
      category: 'toolchain',
      summary:
          'Validates plugin identifiers and applicable Dart entry-file paths '
          'from plugin metadata before generating registrant code. Invalid '
          'values are rejected during metadata parsing.',
      source: _minor350,
      section: 'Tooling (190462)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_create_repository_sample_paths',
      category: 'toolchain',
      summary:
          'Adds packages/flutter/examples to the allowed example destinations '
          'for flutter create inside a Flutter SDK checkout.',
      source: _minor350,
      section: 'Tooling (191025)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_bot_detection_runtime_precedence',
      category: 'toolchain',
      summary:
          'Checks current process environment overrides and CI indicators '
          'before consulting cached bot detection state.',
      source: _minor350,
      section: 'Tooling (190978)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_release_impeller_selection_warning',
      category: 'toolchain',
      summary:
          'Warns when a command sees an explicit --enable-impeller or '
          '--no-enable-impeller in release mode, where the rendering backend is '
          'determined at build time.',
      source: _minor350,
      section: 'Tooling (191083)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_analysis_options_inherited_and_existing_exclusions',
      category: 'toolchain',
      summary:
          'Analysis-options migration resolves inherited exclusions recursively '
          'through relative and package includes. Project migrations and app '
          'templates add platform exclusions for present scaffolds, and the '
          'migration skips Dart-only packages.',
      source: _minor350,
      section: 'Tooling (191082, 191151)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_wasm_dry_run_result_refactor',
      category: 'unverified_issue',
      summary:
          'Refactors how the Flutter tool classifies and reports Dart2Wasm '
          'dry-run results. Application impact from this internal refactor is '
          'unverified.',
      source: _minor350,
      section: 'Tooling (190891)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_obsolete_xcode_version_checks',
      category: 'toolchain',
      summary:
          'Clears obsolete pre-Xcode 15 checks from Flutter tooling, including '
          'Swift package builds, simulator validation and CocoaPods migrations.',
      source: _minor350,
      section: 'Tooling (189103)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_extension_protocol_isolate_infrastructure',
      category: 'unverified_issue',
      summary:
          'Adds JSON-RPC framing, capability negotiation and isolate execution '
          'for the Flutter tool extension prototype. Project applicability is '
          'unverified.',
      source: _minor350,
      section: 'Tooling (190734)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_swift_package_fixture_and_test_preset_coverage',
      category: 'unverified_issue',
      summary:
          'Consolidates Swift package build test fixtures and adds integration '
          'coverage for Flutter test presets. Project testing impact is '
          'unverified.',
      source: _minor350,
      section: 'Tooling (190624, 190858)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_darwin_native_asset_framework_install_names',
      category: 'compatibility_fix',
      summary:
          'Bundled iOS and macOS code assets use the same framework install name '
          'in the binary and native assets manifest, preserving library identity '
          'across rebuilds.',
      source: _minor350,
      section: 'Tooling (190819)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_custom_device_ping_timeout',
      category: 'toolchain',
      summary:
          'Handles custom-device ping timeouts during Flutter discovery by '
          'marking the device unreachable and logging the failure.',
      source: _minor350,
      section: 'Tooling (191181)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_devtools_chrome_launch_failure',
      category: 'toolchain',
      summary:
          'Handles Chrome startup failures while launching DevTools and '
          'reports them as Flutter tool diagnostics.',
      source: _minor350,
      section: 'Tooling (191215)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_doctor_help_global_option_order',
      category: 'toolchain',
      summary:
          'Recognizes doctor and help after global options so the CLI applies '
          'their intended logging behavior.',
      source: _minor350,
      section: 'Tooling (191155)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_debug_service_startup_errors',
      category: 'toolchain',
      summary:
          'Handles Dart Development Service exceptions during resident web '
          'startup and retries VM Service connections after HTTP exceptions.',
      source: _minor350,
      section: 'Tooling (191183, 191182)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_driver_test_host_import_validation',
      category: 'toolchain',
      summary:
          'Checks flutter drive scripts and their transitive project-local '
          'imports before execution and reports Flutter libraries incompatible '
          'with the host VM.',
      source: _minor350,
      section: 'Tooling (191216)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_gen_l10n_regional_script_inheritance',
      category: 'compatibility_fix',
      summary:
          'gen_l10n regional subclasses inherit the matching script locale when '
          'present and use the language locale as fallback. Untranslated-message '
          'reporting follows the generated inheritance chain.',
      source: _minor350,
      section: 'Tooling (190956)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_record_use_recordings_merge_refactor',
      category: 'unverified_issue',
      summary:
          'Moves the Flutter tool record_use merge to the upstream Recordings '
          'addition operator. Application impact from the internal refactor is '
          'unverified.',
      source: _minor350,
      section: 'Tooling (191291)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_windows_hot_reload_timestamp_precision',
      category: 'toolchain',
      summary:
          'Windows hot reload compares modification timestamps at second '
          'precision so edits from the same second as compilation are eligible '
          'for reload.',
      source: _minor350,
      section: 'Tooling (191271)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_darwin_writable_framework_output_copies',
      category: 'toolchain',
      summary:
          'Makes copied frameworks and XCFrameworks owner-writable in build '
          'outputs, addressing read-only SDK copies on macOS 15.4 and later.',
      source: _minor350,
      section: 'Tooling (189658)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_plugin_yaml_runtime_validation',
      category: 'toolchain',
      summary:
          'Validates platform plugin YAML during normal Flutter tool execution '
          'and reports invalid plugin definitions as tool errors.',
      source: _minor350,
      section: 'Tooling (191359)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_lsp_utf8_message_content_length',
      category: 'toolchain',
      summary:
          'Uses UTF-8 byte length for language server message Content-Length '
          'headers, including for messages with non-ASCII project paths.',
      source: _minor350,
      section: 'Tooling (191377)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_package_directory_asset_wildcards',
      category: 'toolchain',
      summary:
          'Application pubspec.yaml files can declare package asset directories '
          'with a trailing slash. Flutter resolves a matching dependency '
          'library directory when no local directory matches, and includes '
          'files at that directory level.',
      source: _minor350,
      section: 'Tooling (191266)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_shared_native_asset_hook_outputs',
      category: 'toolchain',
      summary:
          'Stale-output cleanup preserves the shared native asset hook outputs '
          'used across build configurations.',
      source: _minor350,
      section: 'Tooling (191272)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_symbolize_stream_error_handling',
      category: 'toolchain',
      summary:
          'Cancels the symbolize input subscription on a stream error to '
          'prevent duplicate completion.',
      source: _minor350,
      section: 'Tooling (191273)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_windows_depfile_unc_paths',
      category: 'toolchain',
      summary:
          'Normalizes Windows UNC paths during depfile parsing and reuses the '
          'shared depfile parser for source resolution.',
      source: _minor350,
      section: 'Tooling (191265)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_help_comment_wrap_column',
      category: 'toolchain',
      summary:
          'Applies the requested --wrap-column to command usage and help '
          'formatting.',
      source: _minor350,
      section: 'Tooling (191264)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_ios_add_to_app_swiftpm_cocoapods_artifacts',
      category: 'toolchain',
      summary:
          'For iOS add-to-app modules, flutter build swift-package skips '
          'SwiftPM-compatible plugins in its CocoaPods artifact phase. The '
          'generated plugin registrant is packaged separately as a Swift '
          'package.',
      source: _minor350,
      section: 'Tooling (190736)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_run_build_flag_deprecation',
      category: 'deprecation',
      summary:
          'Flutter 3.50.0 warns on the still-parsed --build and --no-build '
          'flags for flutter run. They had already stopped controlling builds '
          'in 2019. Running a prebuilt app uses --use-application-binary, and '
          'removal of the deprecated flags is planned for a future release.',
      source: _minor350,
      section: 'Tooling (191358)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_widget_preview_scroll_state',
      category: 'compatibility_fix',
      summary:
          'Isolates preview group expansion state from descendant scroll '
          'positions so collapsing and reopening a group does not cause a '
          'storage type error.',
      source: _minor350,
      section: 'Tooling (191378)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_cli_option_descriptors_and_service_discovery',
      category: 'unverified_issue',
      summary:
          'Prototypes typed Flutter CLI option descriptors and refactors '
          'internal device connections to receive a resolved VM service URI.',
      source: _minor350,
      section: 'Tooling (191018, 191221)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_analysis_options_flow_excludes_migration',
      category: 'toolchain',
      summary:
          'Updates flow-style exclude lists as a whole when migrating '
          'analysis_options.yaml to avoid a YAML editing failure.',
      source: _minor350,
      section: 'Tooling (191269)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_web_debug_source_resolution_scope',
      category: 'toolchain',
      summary:
          'Restricts source resolution from project and SDK roots in the '
          'Flutter Web asset server to Dart and source-map file types.',
      source: _minor350,
      section: 'Tooling (191501)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_test_regex_regression_coverage',
      category: 'unverified_issue',
      summary:
          'Adds repository tests for forwarding negative-lookahead test filters '
          'through the test command and Windows batch entry points.',
      source: _minor350,
      section: 'Tooling (191438)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_explicit_sdk_channel_force_switch',
      category: 'toolchain',
      summary:
          'Adds an explicit --force or -f option to flutter channel for '
          'switching channels in the Flutter SDK checkout. This option '
          'authorizes a forced checkout that can discard local SDK changes.',
      source: _minor350,
      section: 'Tooling (191579)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_native_asset_tool_dependencies',
      category: 'dependency',
      summary:
          'Updates the Flutter repository’s native asset tool dependencies, '
          'including code_assets, hooks, hooks_runner, native_toolchain_c and '
          'record_use.',
      source: _minor350,
      section: 'Tooling (191253)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_widget_preview_pub_workspace_root',
      category: 'toolchain',
      summary:
          'Starting Widget Preview from a recognized Pub Workspace member '
          'places the preview scaffold at the workspace root and includes the '
          'member dependency overrides.',
      source: _minor350,
      section: 'Tooling (190952)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_logger_command_name_detection',
      category: 'toolchain',
      summary:
          'Selects daemon and Widget Preview logging from the command name, '
          'preserving ordinary command output when daemon appears as an '
          'argument.',
      source: _minor350,
      section: 'Tooling (191442)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_missing_cached_artifact_version',
      category: 'toolchain',
      summary:
          'Warns and skips cached artifact updates when version metadata is '
          'unavailable, including affected Material font artifacts.',
      source: _minor350,
      section: 'Tooling (191494)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_broken_standard_stream_logging',
      category: 'toolchain',
      summary:
          'Handles failures while writing to closed or broken standard output '
          'and error streams, including failure of fallback logging.',
      source: _minor350,
      section: 'Tooling (191356)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_texture_example_material_ui',
      category: 'unverified_issue',
      summary: 'Migrates Flutter’s repository texture example to material_ui.',
      source: _minor350,
      section: 'Tooling (190673)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_windows_engine_utf8_paths',
      category: 'compatibility_fix',
      summary:
          'Handles UTF-8 paths in Windows engine file reads and absolute path '
          'resolution, fixing hot reload for affected non-ASCII paths.',
      source: _minor350,
      section: 'Tooling (191360)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_retired_const_finder_artifact',
      category: 'unverified_issue',
      summary:
          'Removes the retired const_finder engine tool and its SDK artifact '
          'after Flutter migrated its uses to record_use.',
      source: _minor350,
      section: 'Tooling (191702)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_widget_preview_symlink_resolution',
      category: 'toolchain',
      summary:
          'Widget Preview resolves symlinks for the project root and ephemeral '
          'directories and uses the bundled Dart SDK path for analysis when '
          'available. The change also stabilizes repository watcher tests.',
      source: _minor350,
      section: 'Tooling (191214)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_build_info_option_descriptors',
      category: 'unverified_issue',
      summary:
          'Moves the internal Flutter command build-info parser to typed '
          'option descriptors and BuildInfoOptionsBundle.',
      source: _minor350,
      section: 'Tooling (191510)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_experimental_extension_configuration',
      category: 'toolchain',
      summary:
          'Integrates feature flags and settings from active experimental tool '
          'extensions into flutter config. Tool extensions are available on '
          'the master channel and disabled by default.',
      source: _minor350,
      section: 'Tooling (191445)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_windows_ci_reland_and_workspace_paths',
      category: 'toolchain',
      summary:
          'The reland removes bringup mode from Flutter’s Windows '
          'tool_tests_commands_2_2 CI job after the original change was reverted. '
          'It also normalizes paths for Swift package and Widget Preview '
          'dependencies and skips hidden and build directories when resolving '
          'Pub Workspace patterns.',
      source: _minor350,
      section: 'Tooling (191732, 191793, 191802)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_android_adb_log_filtering',
      category: 'toolchain',
      summary:
          'For Android, flutter run, flutter attach and flutter logs accept '
          '--adb-log-filtering and --no-adb-log-filtering. Filtering defaults '
          'to on. The negative flag bypasses Flutter’s Dart-side filtering '
          'of parsed ADB logcat messages.',
      source: _minor350,
      section: 'Tooling (187252)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_clean_config_symbolize_dependency_injection',
      category: 'unverified_issue',
      summary:
          'Migrates the internal implementations of flutter clean, flutter '
          'config and flutter symbolize to explicit dependency injection.',
      source: _minor350,
      section: 'Tooling (190742, 190743, 190744)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_repository_pub_dependency_roll_191851',
      category: 'dependency',
      summary:
          'Updates the Flutter tool’s dwds and unified_analytics dependencies '
          'and the Flutter repository lockfile.',
      source: _minor350,
      section: 'Tooling (191851)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_native_asset_link_test_coverage',
      category: 'unverified_issue',
      summary:
          'Adds a repository test checking that native code assets omitted by '
          'the link hook are excluded from the installed bundle and native '
          'assets manifest.',
      source: _minor350,
      section: 'Tooling (191637)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_configured_project_build_directory',
      category: 'toolchain',
      summary:
          'Applies the relative path set by flutter config --build-dir to the '
          'project build directory, Android deferred component outputs and '
          'default iOS and macOS framework output paths. The output directory '
          'defaults to build.',
      source: _minor350,
      section: 'Tooling (191592)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_windows_application_control_diagnostic',
      category: 'toolchain',
      summary:
          'Reports a Flutter tool error when Windows Application Control, '
          'Group Policy or system integrity policy blocks process execution.',
      source: _minor350,
      section: 'Tooling (191912)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_overall_experience_test_shuffling',
      category: 'unverified_issue',
      summary:
          'Removes the no-shuffle tag from Flutter’s repository tool '
          'integration test for the overall experience.',
      source: _minor350,
      section: 'Tooling (191861)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_web_server_initial_compilation_readiness',
      category: 'toolchain',
      summary:
          'Queues incoming Flutter web development server requests until '
          'initial compilation finishes and any Dart Web Debug Service '
          'connection listener is ready.',
      source: _minor350,
      section: 'Tooling (191990)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_android_sdk_license_status_fallback',
      category: 'toolchain',
      summary:
          'When sdkmanager reports that --licenses is no longer needed '
          'without giving a license status, flutter doctor checks the Android '
          'SDK licenses directory. It reports all licenses accepted if any '
          'nonhidden file is nonempty, none if there is no such file, and '
          'unknown on a filesystem error.',
      source: _minor350,
      section: 'Tooling (191554)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_desktop_plugin_symlink_repair',
      category: 'toolchain',
      summary:
          'During Linux and Windows desktop plugin setup, recreates stale '
          'plugin symlinks and replaces files or directories that occupy '
          'generated plugin symlink paths.',
      source: _minor350,
      section: 'Tooling (191496)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_extension_project_templates',
      category: 'unverified_issue',
      summary:
          'Integrates extension-provided project templates into flutter create, '
          'including dynamic --template choices and a prototype Linux app '
          'template. The tool-extension feature is available on master and '
          'disabled on the 3.50.0 stable channel.',
      source: _minor350,
      section: 'Tooling (191748)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_widget_preview_lsp_reload_timing',
      category: 'toolchain',
      summary:
          'Restores Widget Preview reload timing analytics for the LSP '
          'detector. The detector processes Dart file changes for preview '
          'reloads and handles pubspec changes separately.',
      source: _minor350,
      section: 'Tooling (192120)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_command_dependency_injection_migrations',
      category: 'unverified_issue',
      summary:
          'Moves SDK maintenance, device, desktop build, assemble, generation, '
          'analysis and tooling commands to the Flutter tool’s modular '
          'dependency injection.',
      source: _minor350,
      section: 'Tooling (190751, 190758, 190770, 190771, 190767, 190768, 190765, 190773, 190781, 190788, 190769)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_analyze_plugin_switch',
      category: 'toolchain',
      summary:
          'Adds --plugins and --no-plugins to flutter analyze, including watch '
          'mode. Analysis enables analyzer plugins by default. Benchmark mode '
          'disables them unless --plugins is explicitly supplied.',
      source: _minor350,
      section: 'Tooling (192129)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_typed_enum_and_defaulted_option_descriptors',
      category: 'unverified_issue',
      summary:
          'Adds internal typed enum and defaulted string and enum option '
          'descriptors, then migrates the existing web PWA strategy and common '
          'target options to them.',
      source: _minor350,
      section: 'Tooling (191760)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_debug_adapter_early_exit_error_handling',
      category: 'toolchain',
      summary:
          'Handles a target process that exits before debugger initialization '
          'in both launch and attach sessions. The Flutter debug adapter '
          'reports the early termination and avoids an unhandled '
          'DebugAdapterException.',
      source: _minor350,
      section: 'Tooling (192294)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_test_stream_invalid_json',
      category: 'toolchain',
      summary:
          'Warns about and skips malformed JSON messages from test runners and '
          'browser WebSockets so JSON decoding errors do not crash the Flutter '
          'tool.',
      source: _minor350,
      section: 'Tooling (192089)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_web_debug_loader_safe_removal',
      category: 'toolchain',
      summary:
          'Fixes a Flutter web debug loader removal error when DWDS reconnects '
          'and readiness events repeat. In the released SDK, the bootstrap '
          'removes the loader and its stylesheet once immediately before '
          'invoking the application entrypoint.',
      source: _minor350,
      section: 'Tooling (192233)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_local_engine_build_artifacts',
      category: 'toolchain',
      summary:
          'Restores build-system use of artifacts selected by --local-engine '
          'and --local-web-sdk. Flutter resolves the local artifacts before '
          'commands run, including flutter assemble and desktop builds that '
          'could previously pick up cached artifacts and fail with a mismatched '
          'Dart SDK hash.',
      source: _minor350,
      section: 'Tooling (192361)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_version_freshness_test_separation',
      category: 'unverified_issue',
      summary:
          'Separates SDK version freshness check tests for remote lookups and '
          'caching from validator tests for warning display and timestamps. '
          'Injects version-check dependencies for hermetic testing.',
      source: _minor350,
      section: 'Tooling (191593)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_debugging_option_descriptors',
      category: 'unverified_issue',
      summary:
          'Refactors Flutter tool debugging option registration and parsing to '
          'use typed option descriptors.',
      source: _minor350,
      section: 'Tooling (192307)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_async_package_config_read',
      category: 'unverified_issue',
      summary:
          'Reads package_config.json asynchronously in the Flutter tool’s package '
          'configuration loader.',
      source: _minor350,
      section: 'Tooling (192443)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_widget_preview_lsp_importable_libraries',
      category: 'toolchain',
      summary:
          'Skips Widget Preview declarations outside importable lib/ libraries '
          'during LSP-driven code generation, preventing a missing package name '
          'from crashing the generator.',
      source: _minor350,
      section: 'Tooling (192326)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_daemon_and_debug_adapter_dependency_injection',
      category: 'toolchain',
      summary:
          'Migrates the daemon and debug adapter to modular dependency injection. '
          'This change also restores the legacy platforms key. The shipped daemon '
          'getSupportedPlatforms response includes both platforms and '
          'platformTypes.',
      source: _minor350,
      section: 'Tooling (190793)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_apple_build_command_dependency_injection',
      category: 'unverified_issue',
      summary:
          'Migrates flutter build ios, flutter build ipa and the iOS and macOS '
          'framework build commands to modular dependency injection.',
      source: _minor350,
      section: 'Tooling (192250, 192252)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_read_only_filesystem_diagnostics',
      category: 'toolchain',
      summary:
          'Reports a Flutter tool error for read-only filesystems on POSIX and '
          'for write protection or missing privileges on Windows.',
      source: _minor350,
      section: 'Tooling (192431)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_precache_download_progress_totals',
      category: 'toolchain',
      summary:
          'Counts only downloading artifacts in flutter precache progress '
          'totals and runs cache maintenance outside that count.',
      source: _minor350,
      section: 'Tooling (192090)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_web_debug_loading_indicator_timing',
      category: 'toolchain',
      summary:
          'Keeps the Flutter web debug loading bar visible until the Dart '
          'entrypoint is about to run and removes the bar and its stylesheet at '
          'that point. The bar animation uses CSS transforms.',
      source: _minor350,
      section: 'Tooling (192483)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_ios_native_asset_framework_minimum',
      category: 'native_configuration',
      summary:
          'Raises the minimum OS version in generated iOS native-asset framework '
          'Info.plist files from 13.0 to 15.0.',
      source: _minor350,
      section: 'Tooling (191964)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_create_platform_migration_metadata',
      category: 'toolchain',
      summary:
          'When flutter create --platforms adds a platform to an existing '
          'project, .metadata retains previously tracked platforms and their '
          'revisions. Regenerated platforms get current revisions.',
      source: _minor350,
      section: 'Tooling (191573)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_integer_port_option_descriptors',
      category: 'toolchain',
      summary:
          'Adds typed integer option descriptors and reports invalid integers '
          'for --dds-port, --web-port and --web-browser-debug-port.',
      source: _minor350,
      section: 'Tooling (192455)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_gen_l10n_placeholder_type_validation',
      category: 'toolchain',
      summary:
          'Validates explicit ARB placeholder type names in flutter gen-l10n '
          'before generating Dart localization method signatures and reports '
          'invalid types.',
      source: _minor350,
      section: 'Tooling (192434)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_web_content_hash_entrypoints_and_assets',
      category: 'toolchain',
      summary:
          'The opt-in flutter build web --web-content-hash flag appears in '
          'release help after being hidden during development. It adds content '
          'hashes to compiled entrypoint and bundled asset filenames and updates '
          'asset manifests. The build rejects combining it with '
          '--enable-wasm-deferred-loading. Locally bundled CanvasKit files '
          'use unhashed names.',
      source: _minor350,
      section: 'Tooling (190153, 192663, 191919)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_analysis_server_rpc_message_routing',
      category: 'toolchain',
      summary:
          'Routes server-initiated analysis messages separately from responses to '
          'Flutter tool requests, avoiding a crash when their request IDs '
          'coincide.',
      source: _minor350,
      section: 'Tooling (192546)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_web_wasm_run_build_cache_and_missing_assets',
      category: 'toolchain',
      summary:
          'Aligns Flutter web run and build Wasm compiler defaults for cache '
          'reuse. The tool’s release asset server responds with HTTP 404 for '
          'missing static resources and serves index.html for navigation '
          'routes.',
      source: _minor350,
      section: 'Tooling (190786)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_sdk_and_pub_command_dependency_injection',
      category: 'unverified_issue',
      summary:
          'Migrates the SDK upgrade, downgrade and package update commands, '
          'flutter packages subcommands and the internal Pub wrapper to modular '
          'dependency injection.',
      source: _minor350,
      section: 'Tooling (190787, 192460)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_android_manifest_launcher_activity_alias',
      category: 'toolchain',
      summary:
          'Recognizes launcher intent filters on Android activity-alias entries '
          'when Flutter resolves the launcher component from the project '
          'manifest.',
      source: _minor350,
      section: 'Tooling (187251)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_web_wasm_legacy_import_removal_warning',
      category: 'deprecation',
      summary:
          'When a WebAssembly dry run or failed compilation identifies '
          'deprecated web imports, Flutter warns that dart:html, dart:js and '
          'legacy JavaScript interop libraries are planned for removal in a '
          'future Dart SDK release. The warning points to package:web and '
          'dart:js_interop.',
      source: _minor350,
      section: 'Tooling (192710)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_android_typed_build_cli_options',
      category: 'unverified_issue',
      summary:
          'Migrates option registration and parsing for flutter build apk, '
          'appbundle and aar to typed descriptors and shared Android Gradle '
          'option bundles.',
      source: _minor350,
      section: 'Tooling (192524)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_fragment_shader_sampler_return_warning',
      category: 'toolchain',
      summary:
          'The shader compiler warns when a fragment shader has texture '
          'samplers and a return statement in main. The warning can appear on '
          'any build host and identifies a potential crash in the Windows ANGLE '
          'Direct3D 11 pipeline.',
      source: _minor350,
      section: 'Tooling (191969)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_interactive_device_selection_flag_hint',
      category: 'toolchain',
      summary:
          'After interactive device selection, Flutter prints a -d example with '
          'the chosen device ID so later commands can skip the prompt. The hint '
          'covers standard and extended wireless device selection.',
      source: _minor350,
      section: 'Tooling (188941)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_daemon_restart_waits_for_initial_compile',
      category: 'toolchain',
      summary:
          'The flutter run --machine daemon defers early app.restart requests '
          'until app startup completes and the initial compilation is accepted. '
          'If startup fails, the waiting request receives the failure.',
      source: _minor350,
      section: 'Tooling (192650)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_repository_record_use_and_data_asset_test_sdk_constraints',
      category: 'unverified_issue',
      summary:
          'Updates the Flutter repository’s record_use and data_asset '
          'integration-test packages to a Dart SDK constraint of ^3.13.0-0 and '
          'preserves the SDK constraint when rewriting fixture dependency '
          'versions.',
      source: _minor350,
      section: 'Tooling (192728)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_bundle_and_create_dependency_injection',
      category: 'unverified_issue',
      summary:
          'Migrates flutter build bundle and flutter create to modular '
          'dependency injection for tool services.',
      source: _minor350,
      section: 'Tooling (192462, 190785)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_repository_dap_adapters_stack_frame_uri_roll',
      category: 'dependency',
      summary:
          'Both roll entries record the same Flutter tool dependency update '
          'from dap_adapters 1.0.0 to 1.0.1 for improved stack-frame URI '
          'parsing. The stable SDK includes the later dap_adapters 1.1.0 pin.',
      source: _minor350,
      section: 'Tooling (192819, 192815)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_android_build_command_dependency_injection',
      category: 'unverified_issue',
      summary:
          'Migrates flutter build apk, appbundle and aar and their Android '
          'build toolchain to modular dependency injection.',
      source: _minor350,
      section: 'Tooling (190776, 192246, 192247)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_native_assets_manifest_target_paths',
      category: 'toolchain',
      summary:
          'Flutter’s own NativeAssetsManifest model reads and writes '
          'NativeAssetsManifest.json. It preserves target-device paths such as '
          'Darwin framework install names across hosts and restores '
          'system-library path parsing for Darwin add-to-app builds.',
      source: _minor350,
      section: 'Tooling (192800)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_debug_adapter_launch_mode_flag_placement',
      category: 'toolchain',
      summary:
          'The Flutter Debug Adapter Protocol launch configuration recognizes '
          '--release, --profile and --wasm in either args or toolArgs. For '
          'those launches it skips debugger initialization so '
          'flutter.appStarted can be reported.',
      source: _minor350,
      section: 'Tooling (192926)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_test_compiler_dependency_injection',
      category: 'unverified_issue',
      summary:
          'Moves the native and web test compilers to modular dependency '
          'injection for tool services.',
      source: _minor350,
      section: 'Tooling (192923)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_devfs_dependency_injection',
      category: 'unverified_issue',
      summary:
          'Supplies the development file system with its dependencies through '
          'ToolContext, including the services it uses to create and destroy '
          'the file system.',
      source: _minor350,
      section: 'Tooling (192836)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_clean_deletion_progress_completion',
      category: 'toolchain',
      summary:
          'flutter clean finishes each deletion progress message on both '
          'success and failure, allowing subsequent messages to appear and the '
          'output to end with a newline.',
      source: _minor350,
      section: 'Tooling (192996)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_web_content_hash_precache_manifest',
      category: 'toolchain',
      summary:
          'With --web-content-hash enabled, flutter build web writes '
          'precache_manifest.json. Its entries list relative URLs, content '
          'hashes, file sizes and whether each URL contains its hash. A build '
          'with content hashing disabled removes any stale manifest.',
      source: _minor350,
      section: 'Tooling (192953)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_module_and_widget_preview_design_packages',
      category: 'dependency',
      summary:
          'Generated add-to-app modules and Widget Preview scaffolds use '
          'material_ui. The Flutter repository’s Widget Preview tests also use '
          'cupertino_ui.',
      source: _minor350,
      section: 'Tooling (193099)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_web_devfs_repository_module_tests',
      category: 'unverified_issue',
      summary:
          'Removes Flutter repository Web DevFS tests for AMD and consolidates '
          'DDC library bundle test coverage.',
      source: _minor350,
      section: 'Tooling (193028)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_doctor_symlinked_sdk_path_validation',
      category: 'toolchain',
      summary:
          'flutter doctor resolves symlinks in the SDK root before comparing it '
          'with resolved flutter and dart binaries on PATH, avoiding incorrect '
          'warnings for symlinked SDK installations.',
      source: _minor350,
      section: 'Tooling (193006)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_repository_tool_super_parameters',
      category: 'unverified_issue',
      summary:
          'Uses super parameters in Flutter tool constructors as part of '
          'repository lint maintenance.',
      source: _minor350,
      section: 'Tooling (192484)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_native_plugin_template_pigeon',
      category: 'toolchain',
      summary:
          'The native plugin scaffold generated by flutter create -t plugin '
          'includes a Pigeon host API definition and pre-generated bindings. '
          'Flutter’s iOS repository test now checks the generated '
          'getPlatformVersion symbol.',
      source: _minor350,
      section: 'Tooling (192886, 193302)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_repository_plutil_diagnostic_stream_tests',
      category: 'unverified_issue',
      summary:
          'Updates Flutter’s repository plist parser tests to accept plutil '
          'diagnostics on stderr, as emitted on macOS 26.',
      source: _minor350,
      section: 'Tooling (193292)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_analyze_latest_diagnostics_per_file',
      category: 'toolchain',
      summary:
          'One-shot flutter analyze reports the latest diagnostics for each '
          'file, preventing duplicate reports when the analysis server '
          'republishes that file’s diagnostics.',
      source: _minor350,
      section: 'Tooling (193279)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_apple_typed_build_cli_options',
      category: 'unverified_issue',
      summary:
          'Moves iOS, IPA, macOS, iOS and macOS framework, and Swift package '
          'build commands to internal typed option descriptors and bundles.',
      source: _minor350,
      section: 'Tooling (192818)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_repository_null_aware_elements_lint',
      category: 'unverified_issue',
      summary:
          'Enables use_null_aware_elements in the Flutter tool repository '
          'analyzer configuration and fixes the resulting lint warnings.',
      source: _minor350,
      section: 'Tooling (193215)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_dynamic_library_code_asset_resolution',
      category: 'compatibility_fix',
      summary:
          'Registers Flutter engine callbacks so Dart FFI '
          'DynamicLibrary.codeAsset can resolve and open native libraries by '
          'their code asset IDs.',
      source: _minor350,
      section: 'Tooling (188947)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_test_invalid_windows_target_path_diagnostic',
      category: 'toolchain',
      summary:
          'Reports invalid flutter test target paths as command errors, '
          'including paths with Windows reserved characters.',
      source: _minor350,
      section: 'Tooling (191900)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_test_runner_and_coverage_dependency_injection',
      category: 'unverified_issue',
      summary:
          'Migrates the test command, native and web test runners, golden '
          'comparator and coverage collector to modular dependency injection.',
      source: _minor350,
      section: 'Tooling (192924, 190789)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_repository_petitparser_and_built_collection_rolls',
      category: 'dependency',
      summary:
          'Updates petitparser and built_collection pins in the Flutter tool '
          'and repository lockfile.',
      source: _minor350,
      section: 'Tooling (193438, 193442)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_hook_data_assets_with_empty_flutter_manifest',
      category: 'toolchain',
      summary:
          'Includes data assets produced by build and link hooks in the Flutter '
          'asset bundle even when pubspec.yaml has no flutter section.',
      source: _minor350,
      section: 'Tooling (193434)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_flutter_device_dependency_injection',
      category: 'unverified_issue',
      summary:
          'Requires explicit ToolContext injection when constructing '
          'FlutterDevice instances or using FlutterDevice.create.',
      source: _minor350,
      section: 'Tooling (192830)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_socket_reset_error_handling',
      category: 'toolchain',
      summary:
          'Handles socket reset errors from background streams and futures in '
          'the Flutter tool, including daemon connections, VM service channels '
          'and forwarded ports.',
      source: _minor350,
      section: 'Tooling (192941)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_web_loader_source_map_output',
      category: 'toolchain',
      summary:
          'Copies the SDK loader’s flutter.js.map alongside flutter.js in web '
          'build output, independently of the source-map flag for application '
          'compilation.',
      source: _minor350,
      section: 'Tooling (192257)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_web_build_dependency_injection',
      category: 'unverified_issue',
      summary:
          'Supplies the web build command and toolchain with explicit '
          'dependencies through Flutter’s modular tool context.',
      source: _minor350,
      section: 'Tooling (190783)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_lazy_android_sdk_version_discovery',
      category: 'toolchain',
      summary:
          'Defers scanning installed Android SDK platforms and build tools '
          'until Flutter first queries their version information.',
      source: _minor350,
      section: 'Tooling (191972)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_ddc_library_bundle_default_compilation',
      category: 'toolchain',
      summary:
          'Passes --no-js-strongly-connected-components by default when '
          'compiling DDC library bundles, allowing each library to emit its own '
          'JavaScript artifact.',
      source: _minor350,
      section: 'Tooling (193485)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_widget_preview_dtd_analysis_readiness',
      category: 'toolchain',
      summary:
          'The relanded Widget Preview fix shares concurrent Dart Tooling '
          'Daemon readiness requests, handles an already subscribed event '
          'stream and waits for the required language-server methods. Widget '
          'Preview waits for analysis to finish with either a tool-managed '
          'server or an existing server connected through --dtd-url. '
          'Analysis-server shutdown also handles late progress events safely.',
      source: _minor350,
      section: 'Tooling (192930, 193637, 193658)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_flutter_test_hook_data_asset_bundling',
      category: 'toolchain',
      summary:
          'flutter test adds hook-generated data assets to its host test asset '
          'bundle when building test assets. Bundling also checks for missing '
          'outputs and changes to hook dependencies before reusing a bundle.',
      source: _minor350,
      section: 'Tooling (193435)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_chromium_devtools_port_startup_retries',
      category: 'toolchain',
      summary:
          'Chromium launches for commands such as flutter run -d chrome and '
          'flutter test --platform chrome detect DevTools port binding failures '
          'and apply a 30-second startup timeout. Retries clean up the failed '
          'browser and choose a fresh port when Flutter selects the port '
          'automatically.',
      source: _minor350,
      section: 'Tooling (193461)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_web_drive_webdriver_browser_connection',
      category: 'toolchain',
      summary:
          'When WebDriver launches Chromium for flutter drive -d chrome, the '
          'web runner uses the DWDS WebSocket connection and skips the wait for '
          'a Flutter-launched browser, allowing the test session to start.',
      source: _minor350,
      section: 'Tooling (193459)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_device_manager_bootstrap_dependency',
      category: 'unverified_issue',
      summary:
          'Moves FlutterDeviceManager initialization into ToolDependencies and '
          'supplies the shared device manager to the daemon and devices '
          'commands.',
      source: _minor350,
      section: 'Tooling (193524)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_optional_web_content_hash_source_map_order',
      category: 'toolchain',
      summary:
          'With both --web-content-hash and --source-maps, flutter build web '
          'hashes and renames the source map, rewrites the code file’s '
          'sourceMappingURL, then hashes the resulting code. The output '
          'filename and precache manifest reflect the final file bytes.',
      source: _minor350,
      section: 'Tooling (193614)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_plugin_registrant_dependency_order',
      category: 'toolchain',
      summary:
          'Orders plugins by their dependency graph for generated registrants '
          'and .flutter-plugins-dependencies so plugin dependencies are '
          'registered before their dependents. Eligible plugins are ordered '
          'alphabetically and dependency cycles are handled deterministically.',
      source: _minor350,
      section: 'Tooling (191591)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_daemon_domains_constructor_dependencies',
      category: 'unverified_issue',
      summary:
          'Moves the daemon command and protocol domains to explicit '
          'constructor dependencies and updates their callers in run and '
          'attach.',
      source: _minor350,
      section: 'Tooling (193542)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_repository_golden_comparator_const_lint',
      category: 'unverified_issue',
      summary:
          'Adds const to the tool context constructor in the repository’s '
          'golden comparator integration test to resolve a lint failure.',
      source: _minor350,
      section: 'Tooling (193685)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_web_hot_reload_base_href_paths',
      category: 'toolchain',
      summary:
          'Includes the configured base path in reloaded_sources.json script '
          'URLs so Flutter web hot reload and hot restart can load updated '
          'modules when the app is served under a URL prefix.',
      source: _minor350,
      section: 'Tooling (193678)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_command_analytics_host_os_architecture',
      category: 'unverified_issue',
      summary:
          'Records the host operating system and CPU architecture in Flutter '
          'command-result analytics using platform identifiers such as '
          'darwin-arm64. Updates the tool’s unified_analytics dependency to '
          '8.0.18.',
      source: _minor350,
      section: 'Tooling (191836)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_widget_preview_unbounded_layout_error',
      category: 'toolchain',
      summary:
          'Widget Preview shows a local error card when a previewed widget '
          'requires finite layout constraints. It suggests setting '
          '@Preview(size: Size(width, height)) or providing explicit wrapper '
          'dimensions and keeps other previews interactive.',
      source: _minor350,
      section: 'Tooling (193005)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_extension_device_discovery_service',
      category: 'unverified_issue',
      summary:
          'Adds a Device Service for discovering extension-provided devices and '
          'checking their project support through flutter devices, with a Linux '
          'prototype implementation. The tool-extension feature is available on '
          'master and disabled on the 3.50.0 stable channel.',
      source: _minor350,
      section: 'Tooling (192126)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_repository_chrome_hot_restart_amd_test_cleanup',
      category: 'unverified_issue',
      summary:
          'Consolidates Chrome hot-restart tests around the supported DDC '
          'module format and removes obsolete AMD test cases and their shared '
          'fixture.',
      source: _minor350,
      section: 'Tooling (193598)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_widget_preview_serialized_reload_requests',
      category: 'toolchain',
      summary:
          'Widget Preview waits for the browser debug connection before '
          'processing hot reloads or restarts, runs them one at a time and '
          'combines queued changes into a follow-up operation. A queued full '
          'restart takes precedence over a hot reload.',
      source: _minor350,
      section: 'Tooling (192325)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_drive_webdriver_constructor_dependencies',
      category: 'unverified_issue',
      summary:
          'Migrates the drive command, driver factory and WebDriver service to '
          'explicit constructor dependencies for the tool context, analytics '
          'and build services.',
      source: _minor350,
      section: 'Tooling (193543)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_repository_update_packages_offline_revert',
      category: 'unverified_issue',
      summary:
          'The change forwarding --offline from Flutter’s repository '
          'update-packages command to pub.get was reverted. In 3.50.0, the '
          'command still uses the flag to validate argument combinations and '
          'invokes pub.get without passing it through.',
      source: _minor350,
      section: 'Tooling (193619, 193808)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_gradle_jvm_native_access',
      category: 'toolchain',
      summary:
          'Flutter adds --enable-native-access=ALL-UNNAMED to GRADLE_OPTS for '
          'its Gradle subprocesses when no native-access setting is present. '
          'This addresses JDK 24 and later warnings when Gradle loads its '
          'native platform library.',
      source: _minor350,
      section: 'Tooling (193814)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_web_javascript_legacy_interop_compiler_switch',
      category: 'toolchain',
      summary:
          'The relanded --[no-]deprecated-js-interop option controls legacy '
          'interop imports when flutter build web, flutter run, flutter drive '
          'or flutter test compile to JavaScript. The negative form makes '
          'deprecated imports such as dart:html and dart:js compile-time '
          'errors. Omitting the option uses the Dart compiler default. '
          'WebAssembly compilation is unaffected.',
      source: _minor350,
      section: 'Tooling (193712, 193873, 193877)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_daemon_tcp_listener_lifetime',
      category: 'toolchain',
      summary:
          'flutter daemon --listen-on-tcp-port keeps accepting connections '
          'until its server socket closes and then cancels the listener during '
          'cleanup.',
      source: _minor350,
      section: 'Tooling (193714)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_repository_package_scan_skips_build_outputs',
      category: 'unverified_issue',
      summary:
          'The Flutter SDK repository’s package discovery skips directories '
          'named build and .dart_tool. The change prevents flutter '
          'update-packages from treating generated build output and third-party '
          'iOS source packages as SDK repository packages.',
      source: _minor350,
      section: 'Tooling (191580)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_widget_preview_narrow_pane_layout',
      category: 'toolchain',
      summary:
          'Widget Preview switches its toolbar to a compact two-row layout '
          'below 480 logical pixels of available control width. Preview card '
          'controls can wrap, preventing overflow and overlapping search and '
          'filter controls in narrow panes.',
      source: _minor350,
      section: 'Tooling (193445)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_widget_preview_rejected_reload_fallback_reverted',
      category: 'unverified_issue',
      summary:
          'Flutter reverted the proposed automatic hot restart after a rejected '
          'Widget Preview hot reload after it conflicted with the '
          'resident-runner dependency injection changes. The fallback was '
          'absent from the 3.50.0 tag.',
      source: _minor350,
      section: 'Tooling (193447, 193968)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_agp_new_dsl_fix_message_matcher',
      category: 'toolchain',
      summary:
          'The Android Gradle failure handler narrows the android.newDsl '
          'Flutter Fix message to the null-pointer error associated with the '
          'new DSL. The prior generic Flutter Gradle plugin failure match also '
          'caught unrelated Gradle, Java, AGP and KGP version failures.',
      source: _minor350,
      section: 'Tooling (193610)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_resident_runner_dependency_injection',
      category: 'unverified_issue',
      summary:
          'Migrates the Flutter tool’s resident, hot, cold and web runners to '
          'constructor dependency injection for services such as build targets, '
          'the build system and Xcode.',
      source: _minor350,
      section: 'Tooling (192831)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_integration_test_listener_build_cache',
      category: 'toolchain',
      summary:
          'For integration tests with a resolved Flutter project, flutter test '
          'writes its generated listener to a deterministic path under the '
          'project’s build directory so repeated runs can reuse the build '
          'cache. Regular unit and widget tests use isolated temporary listener '
          'paths.',
      source: _minor350,
      section: 'Tooling (191594)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_ios_native_assets_sdk_root_diagnostic',
      category: 'toolchain',
      summary:
          'An unsupported SDK root in an iOS native assets build now produces a '
          'Flutter tool error that names the expected iPhoneOS or '
          'iPhoneSimulator SDK and points to the Xcode Base SDK and Supported '
          'Destinations settings.',
      source: _minor350,
      section: 'Tooling (192442)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_dap_adapters_1_1_0',
      category: 'dependency',
      summary:
          'The Flutter tool pins dap_adapters 1.1.0, up from 1.0.1. The tool’s '
          'test debug adapter expectations account for the updated test output '
          'timestamps and summary format.',
      source: _minor350,
      section: 'Tooling (193921)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_local_engine_option_propagation_coverage',
      category: 'unverified_issue',
      summary:
          'Adds Flutter repository tests for local engine CLI option and '
          'artifact propagation across tool commands and dependency injection. '
          'Local engine artifact construction also takes its tool services as '
          'explicit arguments.',
      source: _minor350,
      section: 'Tooling (192510)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_chrome_test_suite_load_timeout',
      category: 'toolchain',
      summary:
          'When a Chrome web test suite stalls while loading, Flutter logs '
          'browser and network diagnostics after 45 seconds and fails the suite '
          'with a Flutter tool error after three minutes. Pause-after-load '
          'sessions skip the watchdog.',
      source: _minor350,
      section: 'Tooling (191004)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_web_compiler_manifest_offset_validation',
      category: 'toolchain',
      summary:
          'The Flutter web tool replaces dynamic types with more specific '
          'types. Its in-memory file system skips a compiled module when its '
          'manifest offsets lack the expected integer pairs.',
      source: _minor350,
      section: 'Tooling (193926)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_experimental_extension_build_service',
      category: 'unverified_issue',
      summary:
          'The experimental BuildService lets active Flutter tool extensions '
          'register custom flutter build targets and execute builds over RPC. '
          'The standard channel settings in the 3.50.0 tag expose tool '
          'extensions only on the master channel.',
      source: _minor350,
      section: 'Tooling (193748)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_web_dev_proxy_wasm_and_release_modes',
      category: 'toolchain',
      summary:
          'The local Flutter web server applies web_dev_config.yaml proxy rules '
          'when flutter run serves WebAssembly, profile or release builds. '
          'Matching requests use the configured proxy, while unmatched app '
          'routes retain their normal fallback.',
      source: _minor350,
      section: 'Tooling (193981)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_linux_windows_typed_build_options',
      category: 'unverified_issue',
      summary:
          'Migrates flutter build linux and flutter build windows to shared '
          'typed desktop build options. Linux target-platform and '
          'target-sysroot also use typed descriptors.',
      source: _minor350,
      section: 'Tooling (193323)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_linux_native_assets_dependency_injection',
      category: 'unverified_issue',
      summary:
          'Migrates the Flutter tool’s Linux native assets host utilities to '
          'explicit dependency injection.',
      source: _minor350,
      section: 'Tooling (193648)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_target_operating_system_model',
      category: 'unverified_issue',
      summary:
          'Adds TargetOperatingSystem and TargetPlatform.os inside the Flutter '
          'tool so build and runtime tooling can make operating-system '
          'decisions independently of CPU architecture.',
      source: _minor350,
      section: 'Tooling (193938)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_doctor_logs_device_dependency_injection',
      category: 'unverified_issue',
      summary:
          'Supplies the Flutter tool’s doctor and logs commands, doctor '
          'validators and target device selection with explicit service '
          'dependencies via ToolContext.',
      source: _minor350,
      section: 'Tooling (193642)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_plugin_platform_invalid_value_diagnostic',
      category: 'toolchain',
      summary:
          'Flutter reports an invalid plugin platform declaration when a '
          'present default_package, dartPluginClass or dartFileName value is '
          'null or otherwise fails string validation.',
      source: _minor350,
      section: 'Tooling (193151)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_repository_unused_js_package_removal',
      category: 'unverified_issue',
      summary:
          'Removes the unused, discontinued js package from the Flutter SDK '
          'repository’s dependency pin, Flutter tool and Android '
          'integration-test development dependencies, and the repository '
          'lockfile.',
      source: _minor350,
      section: 'Tooling (193395)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_release_test_native_asset_development_hooks',
      category: 'toolchain',
      summary:
          'The native assets build runner includes dev_dependencies hooks for '
          'release targets under the project’s integration_test, test_driver or '
          'test directories. Regular release app entrypoints still exclude '
          'development hooks.',
      source: _minor350,
      section: 'Tooling (193436)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_debug_tree_dump_missing_isolate',
      category: 'toolchain',
      summary:
          'Focus and layer tree dumps in flutter run skip devices without a VM '
          'service and views without a UI isolate ID, avoiding crashes during '
          'isolate startup or teardown.',
      source: _minor350,
      section: 'Tooling (194741)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_native_asset_test_workspace_package_resolution',
      category: 'toolchain',
      summary:
          'Flutter test native asset compilation can resolve the project '
          'package using the canonical directory path or its manifest name when '
          'the package root URI differs. This avoids a StateError in '
          'workspaces, monorepos and symlinked directories. If no package '
          'matches, Flutter logs a warning and skips the native asset build.',
      source: _minor350,
      section: 'Tooling (194958)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_web_asset_server_search_root_containment',
      category: 'toolchain',
      summary:
          'The Flutter web development asset server restricts local file '
          'resolution to its configured search roots.',
      source: _minor350,
      section: 'Tooling (195201)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_windows_path_length_error_206',
      category: 'toolchain',
      summary:
          'Flutter handles Windows file and subprocess error 206 as a clean '
          'tool exit with guidance to shorten the SDK or project path or enable '
          'Windows long paths.',
      source: _minor350,
      section: 'Tooling (195072)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_tooling_web_deprecated_js_interop_build_analytics',
      category: 'toolchain',
      summary:
          'Flutter web compilation analytics record explicitly selected '
          '--[no-]deprecated-js-interop settings and report dart2js build '
          'failures and DDC run or test compilation failures.',
      source: _minor350,
      section: 'Tooling (195630)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_docs_multiple_windows_example_exit',
      category: 'optional_modernization',
      summary:
          'The multiple_windows example calls ServicesBinding.exitApplication '
          'with AppExitType.required when its main window is destroyed.',
      source: _minor350,
      section: 'Documentation (189364)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_docs_material_ui_example_migrations',
      category: 'optional_modernization',
      summary:
          'Migrates the platform_channel, multiple_windows, '
          'platform_channel_swift, platform_view, splash and image_list '
          'Flutter examples to the standalone material_ui package.',
      source: _minor350,
      section: 'Documentation (190253, 190313, 190308, 190309, 190248, 190363)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_docs_flutter_view_example_refactor',
      category: 'optional_modernization',
      summary:
          'Removes Material use in the flutter_view example and migrates '
          'its iOS host to the UIScene lifecycle.',
      source: _minor350,
      section: 'Documentation (190377)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_docs_multiple_windows_example_settings',
      category: 'unverified_issue',
      summary:
          'Renames the settings header for tooltip and popup properties '
          'in the multiple_windows example. Application impact is unverified.',
      source: _minor350,
      section: 'Documentation (190053)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_docs_repository_analyzer_syntax_rules',
      category: 'toolchain',
      summary:
          'Moves Flutter repository checks for deprecation syntax and '
          'explanation comments on sync* or async* generators to the '
          'analyzer plugin rules deprecation_syntax and no_sync_async_star.',
      source: _minor350,
      section: 'Documentation (191037)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_docs_devicelab_ios_simulator_tasks',
      category: 'unverified_issue',
      summary:
          'Moves selected Flutter Devicelab iOS driver jobs to simulator '
          'hosts and updates related fixtures and samples. Project test '
          'applicability is unverified.',
      source: _minor350,
      section: 'Documentation (191333)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_pub_package_rolls',
      category: 'dependency',
      summary:
          'Rolls googleapis_auth, video_player, video_player_android and '
          'video_player_avfoundation in Flutter repository dependency '
          'files. Later rolls superseded these pins before the stable tag.',
      source: _minor350,
      section: 'Other changes (189149, 189409)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_android_hardware_smoke_tests',
      category: 'unverified_issue',
      summary:
          'Promotes Flutter repository OpenGL ES and Vulkan Android hardware '
          'smoke jobs to presubmit. The instrumented Vulkan tests reuse an '
          'engine across activities to avoid driver teardown races, and '
          'the OpenGL ES tests create a fresh engine for each activity.',
      source: _minor350,
      section: 'Other changes (189081, 189026)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_ubersdf_shapes_and_lines',
      category: 'compatibility_fix',
      summary:
          'With Impeller UberSDF enabled, eligible filled rectangles and '
          'rounded rectangles can expand to a one-pixel minimum with '
          'adjusted alpha. The shader applies gamma correction to edge '
          'coverage, and eligible antialiased lines use rotated rectangles '
          'or rounded rectangles. The stable engine defaults UberSDF off.',
      source: _minor350,
      section: 'Other changes (188821, 189224, 188514)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_stable_changelog_sync',
      category: 'unverified_issue',
      summary:
          'Copies the Flutter 3.44.6 changelog entry from stable into the '
          'repository changelog.',
      source: _minor350,
      section: 'Other changes (189203)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_engine_group_benchmark_dependencies',
      category: 'dependency',
      summary:
          'Updates the Kotlin, Android Gradle Plugin and Gradle versions '
          'used by the Flutter engine group performance benchmark fixture.',
      source: _minor350,
      section: 'Other changes (189229)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_host_buffer_gpu_completion',
      category: 'compatibility_fix',
      summary:
          'Impeller tracks GPU submissions and retires in-flight HostBuffer '
          'allocations until completion. This prevents later frames from '
          'overwriting uniform and vertex data still in use, which could '
          'corrupt rendering under heavy GPU load.',
      source: _minor350,
      section: 'Other changes (188965)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_mac_tool_integration_shards',
      category: 'unverified_issue',
      summary:
          'Expands Flutter repository macOS tool integration CI from five '
          'to ten shards. Builder names omit the shard total, and the '
          'renamed jobs graduate from bringup.',
      source: _minor350,
      section: 'Other changes (189040, 189368)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_engine_ios_swift_target_triple_cleanup',
      category: 'unverified_issue',
      summary:
          'The engine source build wrapper for Swift reads the target '
          'triple from its parsed arguments throughout compilation.',
      source: _minor350,
      section: 'Other changes (189240)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_strict_analysis_lint',
      category: 'unverified_issue',
      summary:
          'The Flutter repository analyzer configuration replaces '
          'strict-raw-types with the no_raw_types lint and removes '
          'deprecated lint entries.',
      source: _minor350,
      section: 'Other changes (187692)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_android_hcpp_impeller_requirement',
      category: 'toolchain',
      summary:
          'The Android platform views documentation clarifies that Hybrid '
          'Composition++ requires enabled Impeller, Vulkan support and '
          'Android API 34 or newer. Ineligible devices use the existing '
          'platform view strategy configured for the app.',
      source: _minor350,
      section: 'Other changes (189382)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_mac_arm_benchmark_migration',
      category: 'unverified_issue',
      summary:
          'Moves three Flutter repository macOS benchmark jobs from Intel '
          'to Arm hosts and graduates the renamed jobs from bringup. '
          'Selected Intel builders with Arm equivalents stop running on '
          'master while retaining release branch coverage at that stage.',
      source: _minor350,
      section: 'Other changes (189377, 189301, 189400)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_github_action_dependency_rolls',
      category: 'dependency',
      summary:
          'Rolls the Flutter repository labeling action to actions/labeler '
          '6.2.0 and the thread-locking action to dessant/lock-threads '
          '6.0.2.',
      source: _minor350,
      section: 'Other changes (189396, 189053)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_cherry_pick_labels',
      category: 'unverified_issue',
      summary:
          'Flutter repository cherry-pick tooling uses the existing stable '
          'and beta labels with their expected spacing and validates the '
          'channel argument.',
      source: _minor350,
      section: 'Other changes (189463)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_mirroring_workflow_name',
      category: 'unverified_issue',
      summary:
          'Names the GitHub Actions workflow that mirrors the Flutter '
          'repository master branch to main.',
      source: _minor350,
      section: 'Other changes (189439)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_pr_shepherd_runbook',
      category: 'unverified_issue',
      summary:
          'Replaces the Flutter repository shepherd-prs Dart script with '
          'a Markdown runbook that uses GitHub CLI commands.',
      source: _minor350,
      section: 'Other changes (189095)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_unified_check_run_manual',
      category: 'unverified_issue',
      summary:
          'Adds a Flutter infrastructure manual for viewing unified '
          'presubmit check results and retrying failed jobs.',
      source: _minor350,
      section: 'Other changes (189453)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_engine_vulkan_dependencies',
      category: 'dependency',
      summary:
          'Rolls the engine build to vulkan-deps revision 0582f446e54a and '
          'pins its subpackages independently. The tagged build uses '
          'Flutter glslang and Shaderc branches and enables Shaderc HLSL '
          'support.',
      source: _minor350,
      section: 'Other changes (188524)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_playground_glfw_test_teardown',
      category: 'unverified_issue',
      summary:
          'Impeller playground test teardown calls glfwTerminate if a test '
          'initialized GLFW. This shuts down ANGLE through EGL before the test '
          'process exits.',
      source: _minor350,
      section: 'Other changes (189523)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_glyph_atlas_growth_test',
      category: 'unverified_issue',
      summary:
          'Updates the Impeller glyph atlas test to detect atlas recreation '
          'after overflow and check the remaining glyphs. This accommodates '
          'different maximum texture sizes, including macOS Vulkan through '
          'MoltenVK.',
      source: _minor350,
      section: 'Other changes (189533)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_fuchsia_mouse_test_unused_input_report_header',
      category: 'unverified_issue',
      summary:
          'Removes the unused fuchsia.input.report FIDL include from the '
          'Fuchsia mouse-input integration test, clearing a test dependency for '
          'the Fuchsia input protocol migration.',
      source: _minor350,
      section: 'Other changes (188891)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_packages_custom_analysis_flag',
      category: 'unverified_issue',
      summary:
          'Removes the obsolete --custom-analysis argument from Flutter '
          'repository CI and package gardener documentation. The '
          'flutter/packages repository now configures custom analysis per '
          'package.',
      source: _minor350,
      section: 'Other changes (189525)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_composite_action_zizmor_findings',
      category: 'unverified_issue',
      summary:
          'Updates Flutter repository GitHub Actions for checkout, SDK setup '
          'and engine-build polling to address zizmor findings about '
          'environment and path handling.',
      source: _minor350,
      section: 'Other changes (189602)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_android_hardware_smoke_test_readme',
      category: 'unverified_issue',
      summary:
          'Applies semantic line breaks to the Android hardware smoke test '
          'README.',
      source: _minor350,
      section: 'Other changes (189613)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_macos_plugin_registrar_published_value_lookup',
      category: 'optional_modernization',
      summary:
          'macOS FlutterPluginRegistrar adds valuePublishedByPlugin: (Swift '
          'valuePublished(byPlugin:)), matching iOS. It forwards to the engine '
          'registry for the published value and returns NSNull for a registered '
          'plugin with no published value or nil for an unregistered plugin.',
      source: _minor350,
      section: 'Other changes (189614)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_android_instrumented_hardware_smoke_shards',
      category: 'unverified_issue',
      summary:
          'Adds Vulkan and OpenGLES Android hardware smoke test shards that run '
          'Flutter driver tests to generate golden screenshots and then native '
          'instrumentation tests to compare against them. The 3.50.0 CI '
          'configuration runs those shards post-submit.',
      source: _minor350,
      section: 'Other changes (189390)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_dart_skills_lint_validation',
      category: 'unverified_issue',
      summary:
          'Updates the Flutter repository dev/tools validation tests to use '
          'dart_skills_lint resolvedRuleConfigs, which supports rule '
          'parameters.',
      source: _minor350,
      section: 'Other changes (189626)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_angle_engine_dependency_roll',
      category: 'dependency',
      summary:
          'Rolls the engine ANGLE dependency to cc08479fbcc1 at this point in '
          'the release history. The 3.50.0 tag pins the later revision '
          'a8d74ca3e5e9.',
      source: _minor350,
      section: 'Other changes (189595)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_bot_branch_cleanup_workflow',
      category: 'unverified_issue',
      summary:
          'Adds a Flutter repository workflow to clean up Flutter bot branches '
          'when their pull requests merge or close.',
      source: _minor350,
      section: 'Other changes (189668)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_android_hardware_buffer_vulkan_device_teardown',
      category: 'compatibility_fix',
      summary:
          'Android Impeller skips Vulkan image, image view and device memory '
          'destruction for a hardware-buffer texture if its VkDevice has '
          'already been destroyed. This covers SurfaceControl transaction '
          'callbacks that outlive the device.',
      source: _minor350,
      section: 'Other changes (189666)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_stable_changelog_sync_189735',
      category: 'unverified_issue',
      summary:
          'Syncs the existing Flutter 3.44.7 external-texture resource leak fix '
          'entry from stable into the repository changelog.',
      source: _minor350,
      section: 'Other changes (189735)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_darwin_plugin_test_ci_promotion',
      category: 'unverified_issue',
      summary:
          'Removes the bringup flag from the Flutter repository Mac '
          'plugin_test_darwin CI builder after successful post-submit runs.',
      source: _minor350,
      section: 'Other changes (189594)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_engine_tool_clang_compilation_database_wrappers',
      category: 'toolchain',
      summary:
          'The engine development tool corrects wrapper stripping in '
          'compile_commands.json so clang and clang++ commands stay intact when '
          'later flags or file names contain clang.',
      source: _minor350,
      section: 'Other changes (189685)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_video_player_android_pub_roll',
      category: 'dependency',
      summary:
          'Raises the Flutter repository workspace pin and lockfile for '
          'video_player_android from 2.11.0 to 2.12.0. The 3.50.0 tag pins '
          '2.12.2.',
      source: _minor350,
      section: 'Other changes (189760)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_image_encoding_texture_size',
      category: 'compatibility_fix',
      summary:
          'Impeller sizes the SkImage used for encoding from the allocated '
          'texture dimensions. This keeps the encoded image dimensions '
          'consistent with pixel data when the rendering backend allocates a '
          'smaller texture for an oversized image.',
      source: _minor350,
      section: 'Other changes (189739)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_batch_release_pending_changelogs_directory',
      category: 'unverified_issue',
      summary:
          'Corrects the Flutter ecosystem package release instructions to use '
          'the pending_changelogs directory.',
      source: _minor350,
      section: 'Other changes (189738)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_bot_branch_cleanup_workflow_event',
      category: 'unverified_issue',
      summary:
          'Switches the Flutter bot branch cleanup workflow to '
          'pull_request_target so it can use the bot credential on closed pull '
          'requests.',
      source: _minor350,
      section: 'Other changes (189793)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_quarterly_localization_task',
      category: 'unverified_issue',
      summary:
          'Schedules a quarterly Flutter repository issue for maintainers to '
          'sync and test localization updates.',
      source: _minor350,
      section: 'Other changes (189750)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_readme_codecov_badge_removal',
      category: 'unverified_issue',
      summary:
          'Removes the stale Codecov badge from the Flutter repository README.',
      source: _minor350,
      section: 'Other changes (189728)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_pub_cache_root_pubspec_hash',
      category: 'unverified_issue',
      summary:
          'Includes the root workspace pubspec.yaml in the Flutter repository '
          'CI Pub cache key so a dependency roll can invalidate an incompatible '
          'cached lockfile.',
      source: _minor350,
      section: 'Other changes (189826)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_sdf_round_rect_geometry_and_color',
      category: 'compatibility_fix',
      summary:
          'Impeller preserves the exact input bounds when a rectangle already '
          'meets the transformed minimum size. Its SDF path keeps thin rounded '
          'rectangles rounded, avoiding changes to corners and color at their '
          'tips.',
      source: _minor350,
      section: 'Other changes (189808)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_engine_apple_embedder_sourcekit_lsp',
      category: 'toolchain',
      summary:
          'Adds SourceKit LSP support for Swift in the iOS and macOS engine '
          'embedders. The engine development tool writes a separate LSP '
          'compilation database with a swiftc entry per Swift source file for '
          'editor indexing.',
      source: _minor350,
      section: 'Other changes (189761)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_engine_release_diff_skill',
      category: 'unverified_issue',
      summary:
          'Adds a Flutter repository contributor skill and Dart script that '
          'generate an engine-source diff and a categorized change summary '
          'between two release refs.',
      source: _minor350,
      section: 'Other changes (189869)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_macos_dart_snapshot_signing',
      category: 'toolchain',
      summary:
          'Includes dart_runtime_service_vm_aot.dart.snapshot in macOS '
          'SDK archive signing and verification. The signing list places '
          'this snapshot among files signed without entitlements.',
      source: _minor350,
      section: 'Other changes (189981)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_mac_impeller_worker_revert',
      category: 'unverified_issue',
      summary:
          'Flutter repository CI temporarily reduced parallel Impeller '
          'test workers on M1 Mac minis to address OpenGL ES SDF test '
          'flakes. The reduction was reverted after the affected tests '
          'were disabled.',
      source: _minor350,
      section: 'Other changes (189813, 190560)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_accessibility_assessments_uiscene',
      category: 'unverified_issue',
      summary:
          'Migrated the repository accessibility assessment fixture to '
          'UIScene and moved its plugin registration to the implicit '
          'Flutter engine callback.',
      source: _minor350,
      section: 'Other changes (189960)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_commit_message_code_formatting',
      category: 'unverified_issue',
      summary:
          'Updates Flutter ecosystem contributor guidance to enclose code '
          'references in commit messages in backticks.',
      source: _minor350,
      section: 'Other changes (189922)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_localization_workflow_label_quoting',
      category: 'unverified_issue',
      summary:
          'Quoted the scheduled localization workflow label list so YAML '
          'would parse it as a single environment string.',
      source: _minor350,
      section: 'Other changes (190002)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_mac_binary_verification_workflow',
      category: 'unverified_issue',
      summary:
          'Adds a Flutter repository workflow for macOS binary verification '
          'before signing, with a runner-local Pub cache. It waits for the '
          'Linux host engine stamp and macOS and iOS build artifacts so '
          'verification does not race their availability.',
      source: _minor350,
      section: 'Other changes (190010, 190078, 190239, 190295)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_2d_texture_arrays',
      category: 'optional_modernization',
      summary:
          'Impeller adds a layered kTexture2DArray texture type with an '
          'explicit layer count on Metal and Vulkan. The OpenGL ES backend '
          'supports it when the context exposes the required 3D texture '
          'entry points.',
      source: _minor350,
      section: 'Other changes (188778)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_android_smoke_golden_output',
      category: 'unverified_issue',
      summary:
          'Flutter repository Android hardware smoke tests set Skia Gold '
          'to download baselines directly to the test asset directory used '
          'for the instrumentation APK.',
      source: _minor350,
      section: 'Other changes (189948)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_engine_abseil_dependency_roll',
      category: 'dependency',
      summary:
          'Rolls the engine Abseil dependency to ff6e8ce3e932. The Flutter '
          '3.50.0 tag retains this revision.',
      source: _minor350,
      section: 'Other changes (189998)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_uiscene_test_generated_subdirectory',
      category: 'unverified_issue',
      summary:
          'The iOS UIScene integration test was changed to create and '
          'clean up its generated project in a dedicated subdirectory '
          'within the caller-provided destination.',
      source: _minor350,
      section: 'Other changes (186436)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_github_labeler_v7',
      category: 'dependency',
      summary:
          'Updates the Flutter repository pull request labeling workflow '
          'from actions/labeler 6.2.0 to 7.0.0.',
      source: _minor350,
      section: 'Other changes (190099)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_wimp_uniform_buffer_range',
      category: 'compatibility_fix',
      summary:
          'Impeller binds a uniform buffer range at least as large as the '
          'shader block size reported by OpenGL ES, and rejects ranges '
          'that exceed the allocation. This fixes undersized bindings on '
          'the opt-in Wimp WebGL 2 path observed in Firefox.',
      source: _minor350,
      section: 'Other changes (189958)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_authors_ishaq_hassan',
      category: 'unverified_issue',
      summary: 'Adds Ishaq Hassan to the Flutter repository AUTHORS file.',
      source: _minor350,
      section: 'Other changes (190064)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_engine_clang_tidy_malformed_output',
      category: 'toolchain',
      summary:
          'The engine clang-tidy runner decodes malformed UTF-8 in '
          'subprocess output with replacement characters so decoding can '
          'continue.',
      source: _minor350,
      section: 'Other changes (190012)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_engine_dart_roll_analysis_excludes',
      category: 'dependency',
      summary:
          'Rolls Dart to 49c637261348 during development and splits shared '
          'repository analyzer options from the root excludes to adapt '
          'to updated exclude handling. The 3.50.0 tag pins Dart revision '
          'fa8c1270c374.',
      source: _minor350,
      section: 'Other changes (190158)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_dev_gradle_binary_distributions',
      category: 'dependency',
      summary:
          'Switches Gradle wrappers for Flutter repository dev apps, '
          'benchmarks and integration tests to binary-only distributions.',
      source: _minor350,
      section: 'Other changes (190226)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_example_library_import_checks',
      category: 'unverified_issue',
      summary:
          'Adds a Flutter repository check for Material and Cupertino '
          'cross-imports under examples and shares import-checking '
          'logic with the framework test checker.',
      source: _minor350,
      section: 'Other changes (187662)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_tiled_texture_null_handling',
      category: 'compatibility_fix',
      summary:
          'Impeller treats tiled content with no texture as nonopaque '
          'and skips snapshot generation, avoiding null dereferences.',
      source: _minor350,
      section: 'Other changes (189796)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_flutter_gpu_cached_binding_indices',
      category: 'compatibility_fix',
      summary:
          'Flutter GPU caches shader reflection indices for uniform '
          'and texture bindings to avoid repeated native name lookups. '
          'Shader library hot reload invalidates cached indices so slots '
          'can resolve against the updated reflection data.',
      source: _minor350,
      section: 'Other changes (189820)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_macos_read_only_accessibility_text_role',
      category: 'compatibility_fix',
      summary:
          'The macOS embedder exposes read-only and disabled text fields '
          'as static text in the accessibility tree. Only editable fields '
          'use the specialized text field accessibility element.',
      source: _minor350,
      section: 'Other changes (190330)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_engine_serial_gc_flag_removal',
      category: 'required_compatibility',
      summary:
          'Removes the experimental --enable-serial-gc engine switch and '
          'the Dart VM argument overrides it selected.',
      source: _minor350,
      section: 'Other changes (190310)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_vulkan_swapchain_resize_image_acquisition',
      category: 'compatibility_fix',
      summary:
          'Impeller checks Vulkan swapchain dimensions before acquiring '
          'the next image. When the size changes, it rebuilds the swapchain '
          'without acquiring an old image that would go unpresented and '
          'could leak resources.',
      source: _minor350,
      section: 'Other changes (190116)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_pipeline_compile_queue_insertion_order',
      category: 'compatibility_fix',
      summary:
          'Impeller schedules queued background shader pipeline compilation in '
          'insertion order, prioritizing common pipelines queued first. The '
          'tagged OpenGLES and Vulkan backend queues retain that order after a '
          'later refactor.',
      source: _minor350,
      section: 'Other changes (190262)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_swiftshader_mirror_llvm16_roll',
      category: 'dependency',
      summary:
          'Switches the engine SwiftShader dependency to the Flutter mirror '
          'with LLVM 16 build patches. The tag pins the mirror at 1be9f83618f8.',
      source: _minor350,
      section: 'Other changes (181225)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_windows_uber_sdf_antialiasing',
      category: 'compatibility_fix',
      summary:
          'Restructures shape and stroke shader control flow around derivative '
          'calculations to fix Impeller UberSDF antialiasing on Windows.',
      source: _minor350,
      section: 'Other changes (190260)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_primitive_shape_rendering_golden_test',
      category: 'unverified_issue',
      summary:
          'Adds integration screenshot coverage for primitive shape rendering '
          'and a Windows CI task. The tag retains the coverage under '
          'engine_integration_golden_test.',
      source: _minor350,
      section: 'Other changes (190368)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_flutter_gpu_pipeline_validation_and_draw_memoization',
      category: 'compatibility_fix',
      summary:
          'Flutter GPU rejects mismatched vertex and fragment shader stages '
          'with Dart exceptions. Failed pipeline lookups or builds also surface '
          'as Dart draw exceptions, and consecutive draws reuse the pipeline '
          'while its state stays stable.',
      source: _minor350,
      section: 'Other changes (189899)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_metal_optimized_out_resource_bindings',
      category: 'compatibility_fix',
      summary:
          'Flutter GPU skips Metal uniform and sampler bindings removed by '
          'shader optimization. The Metal bind cache also ignores the '
          'optimized-out binding index, preventing invalid encoder calls.',
      source: _minor350,
      section: 'Other changes (190040)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_macos_lifecycle_resume_after_occlusion',
      category: 'compatibility_fix',
      summary:
          'When the macOS app becomes active, the engine checks for a visible '
          'window and resumes Flutter even if a visibility notification was '
          'missed after occlusion. This restores frame updates on return to the '
          'app.',
      source: _minor350,
      section: 'Other changes (188772)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_webassembly_issue_form',
      category: 'unverified_issue',
      summary:
          'Adds a WebAssembly issue form to the Flutter repository with '
          'browser, compile log and dependency blocker fields, plus automatic '
          'Web and Wasm labels.',
      source: _minor350,
      section: 'Other changes (190471)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_engine_accessibility_disabled_and_readonly_restrictions',
      category: 'compatibility_fix',
      summary:
          'The shared engine accessibility bridge sets platform node '
          'restrictions to disabled when semantics explicitly report disabled, '
          'or read-only when semantics report read-only. macOS regression '
          'coverage checks that a disabled text field is exposed as static '
          'text.',
      source: _minor350,
      section: 'Other changes (190353)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_dart_sdk_download_host_arch_override',
      category: 'toolchain',
      summary:
          'The shell and PowerShell Dart SDK update scripts honor '
          'FLUTTER_HOST_ARCH to download the selected host architecture. This '
          'supports cross-packaging SDK archives, such as x64 artifacts on '
          'arm64 macOS.',
      source: _minor350,
      section: 'Other changes (190421)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_ios_embedder_test_runtime_selection',
      category: 'unverified_issue',
      summary:
          'The Objective-C engine test runner accepts --ios-runtime to select '
          'an installed simulator runtime and supplies the created device ID to '
          'xcodebuild. With the option omitted, the runner uses the default '
          'runtime selection.',
      source: _minor350,
      section: 'Other changes (190414)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_primitive_shape_windows_test_project',
      category: 'unverified_issue',
      summary:
          'Adds a Windows desktop project to the primitive shape golden test so '
          'the Windows CI task can launch it.',
      source: _minor350,
      section: 'Other changes (190464)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_display_list_path_rendering_benchmarks',
      category: 'unverified_issue',
      summary:
          'Adds display-list benchmarks for paths built from lines, quadratic '
          'curves, conics and cubic curves.',
      source: _minor350,
      section: 'Other changes (188654)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_impeller_opengles_golden_test_coverage',
      category: 'unverified_issue',
      summary:
          'Filters OpenGLES and OpenGLESSDF cases out of the Impeller unit-test '
          'runner. Impeller golden tests cover those configurations.',
      source: _minor350,
      section: 'Other changes (190469)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_vulkan_texture_compression_features',
      category: 'compatibility_fix',
      summary:
          'Impeller requests ETC2, ASTC LDR and BC texture compression when '
          'creating a Vulkan device that reports support, so its enabled-device '
          'capabilities report the supported formats.',
      source: _minor350,
      section: 'Other changes (189303)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_android_smoke_test_graphics_retries',
      category: 'unverified_issue',
      summary:
          'Android hardware smoke tests retry blank platform-view captures. The '
          'host driver runner checks logcat and restarts a failed run when it '
          'detects a transient EGL initialization warning.',
      source: _minor350,
      section: 'Other changes (190110)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_engine_apple_swift_thread_sanitizer',
      category: 'toolchain',
      summary:
          'Adds ThreadSanitizer instrumentation for Swift in iOS and macOS '
          'engine builds. The tagged compiler configuration applies '
          'UndefinedBehaviorSanitizer flags to C, C++ and Objective-C '
          'compilation.',
      source: _minor350,
      section: 'Other changes (190497)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_shell_unit_test_dart_ffi',
      category: 'unverified_issue',
      summary:
          'Ports engine shell unit-test native callbacks from '
          'Dart_NativeArguments to Dart FFI signatures and adds a test macro '
          'for registering native lambdas.',
      source: _minor350,
      section: 'Other changes (190473)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_embedder_frozen_struct_abi_documentation',
      category: 'unverified_issue',
      summary:
          'Documents C embedder API structs whose ABI layouts are covered by '
          'the EmbedderFrozen test, including structs used by semantics and '
          'compositor APIs. The header tells contributors to use new versioned '
          'structs for extensions.',
      source: _minor350,
      section: 'Other changes (186842)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_engine_vsync_callback_reset',
      category: 'compatibility_fix',
      summary:
          'The engine clears its pending primary vsync callback when '
          'dispatching it so a subsequent request can register a new one. The '
          'shell test now schedules primary and secondary work within the same '
          'vsync interval.',
      source: _minor350,
      section: 'Other changes (190490)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_dart_engine_dependency_roll_bb17f25',
      category: 'dependency',
      summary:
          'Updates the engine DEPS Dart pin to bb17f25f176f and updates its '
          'transitive BoringSSL pin at this point in release history. The '
          '3.50.0 tag pins Dart at fa8c1270c374.',
      source: _minor350,
      section: 'Other changes (190600)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_engine_unused_gpu_surface_noop_cleanup',
      category: 'unverified_issue',
      summary:
          'Deletes the unused GPUSurfaceNoop class after removal of its only '
          'caller, the iOS IOSSurfaceNoop software-renderer fallback.',
      source: _minor350,
      section: 'Other changes (190610)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_linux_arm64_desktop_engine_fontconfig',
      category: 'compatibility_fix',
      summary:
          'ARM64 Linux GTK desktop engine builds use Fontconfig for fallback '
          'system fonts, fixing missing glyphs in CJK and other non-ASCII text. '
          'Embedded ARM64 builds use a separate configuration.',
      source: _minor350,
      section: 'Other changes (180235)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_windows_tool_test_gradle_distribution_cache',
      category: 'unverified_issue',
      summary:
          'Adds a Gradle distribution cache dependency to the Windows '
          'tool_tests_commands_2_2 CI shard. The tag includes the cache for '
          'that shard after a revert and reland.',
      source: _minor350,
      section: 'Other changes (190474)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_snippets_test_ci',
      category: 'unverified_issue',
      summary:
          'Adds the Flutter repository snippets test to CI after removing '
          'its test case for the retired --no-format-output option.',
      source: _minor350,
      section: 'Other changes (190327)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_engine_integration_golden_test_rename',
      category: 'unverified_issue',
      summary:
          'Moves primitive shape coverage into the engine_integration_golden_test '
          'fixture, which can run multiple scenarios, and updates the Windows '
          'CI target and test ownership.',
      source: _minor350,
      section: 'Other changes (190581)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_flutter_gpu_redundant_render_pass_state',
      category: 'compatibility_fix',
      summary:
          'Flutter GPU reuses its cached render pipeline when a draw repeats '
          'the same pipeline, face culling, winding order, primitive type '
          'or polygon mode.',
      source: _minor350,
      section: 'Other changes (190379)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_gradle_ci_cache_revert_reland',
      category: 'unverified_issue',
      summary:
          'Reverts the Windows tool-test Gradle distribution cache after '
          'spaces in its version list caused CI validation failures. The '
          'reland uses a colon-separated list, and the 3.50.0 tag retains '
          'that format for the tool_tests_commands_2_2 shard.',
      source: _minor350,
      section: 'Other changes (190629, 190635)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_tree_analysis_android_engine_wait',
      category: 'unverified_issue',
      summary:
          'Flutter repository tree-analysis CI also waits for the '
          'linux_android_debug_engine build before starting analysis.',
      source: _minor350,
      section: 'Other changes (190628)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_gles_combined_texture_unit_limit',
      category: 'compatibility_fix',
      summary:
          'Impeller OpenGL ES checks texture unit indices against the '
          'combined limit and sampler counts against each shader stage limit. '
          'This allows draws that use vertex textures alongside the full '
          'fragment sampler allotment, including on Windows ANGLE.',
      source: _minor350,
      section: 'Other changes (189332)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_engine_ios_swift_symbol_verification',
      category: 'unverified_issue',
      summary:
          'The engine export verification test rejects Swift symbols in '
          'iOS Flutter.framework non-debug binaries by removing the former '
          'internal Swift module exceptions.',
      source: _minor350,
      section: 'Other changes (190645)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_ci_all_example_paths',
      category: 'unverified_issue',
      summary:
          'Expands the path filters for affected Flutter framework CI '
          'targets on Linux, macOS and Windows to include all example projects.',
      source: _minor350,
      section: 'Other changes (190687)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_ios_scenarios_uiscene',
      category: 'unverified_issue',
      summary:
          'Migrates the iOS engine Scenarios test app to UIScene. Its '
          'FlutterSceneDelegate creates the window from the connected scene, '
          'and tests use that delegate to access the window.',
      source: _minor350,
      section: 'Other changes (190649)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_availability_documentation',
      category: 'unverified_issue',
      summary:
          'Adds a platform and release availability matrix to the Impeller '
          'README and documents desktop renderer opt-out settings.',
      source: _minor350,
      section: 'Other changes (190671)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_c_api_vulkan_validation_setting',
      category: 'compatibility_fix',
      summary:
          'The standalone Impeller Vulkan C API passes '
          'ImpellerContextVulkanSettings.enable_vulkan_validation through '
          'to context creation so callers can turn validation off.',
      source: _minor350,
      section: 'Other changes (186767)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_ios_flavors_simulator_uiscene_cocoapods',
      category: 'unverified_issue',
      summary:
          'Moves the repository flavors_test_ios job from physical devices '
          'to iOS simulators, migrates the fixture to UIScene, and adds a '
          'Ruby and CocoaPods dependency to the macOS CI job.',
      source: _minor350,
      section: 'Other changes (189442, 190775)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_gemini_syntax_review_guidance',
      category: 'unverified_issue',
      summary:
          'Updates Flutter repository Gemini review guidance to skip '
          'syntax-error comments.',
      source: _minor350,
      section: 'Other changes (189930)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_ios_scenarios_launch_argument_names',
      category: 'unverified_issue',
      summary:
          'Derives iOS Scenarios test names and golden identifiers from '
          'launch arguments and aligns the platform-view gesture flags '
          'with those names.',
      source: _minor350,
      section: 'Other changes (190818)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_ios_scenarios_multiple_preferred_locales',
      category: 'unverified_issue',
      summary:
          'The iOS Scenarios localization test builds its expectation from '
          'the full host preferred-language list, which allows it to run '
          'on multilingual hosts.',
      source: _minor350,
      section: 'Other changes (190821)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_package_gardener_release_instructions',
      category: 'unverified_issue',
      summary:
          'Updates the Flutter package gardener and stable-release instructions '
          'for the core-packages repository and assigns stable-release updates '
          'to the gardener rotation.',
      source: _minor350,
      section: 'Other changes (190463)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_archive_creator_test_expectations',
      category: 'unverified_issue',
      summary:
          'Shares subprocess expectations across Flutter ArchiveCreator '
          'tests and verifies the PUB_CACHE environment passed to them.',
      source: _minor350,
      section: 'Other changes (190817)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_ios_rounded_superellipse_goldens',
      category: 'unverified_issue',
      summary:
          'Adds iOS Scenarios goldens for rounded superellipse clipping of '
          'platform views, including a multiple-clip case, and corrects '
          'comments for the multiple-clip scenarios.',
      source: _minor350,
      section: 'Other changes (190826, 190830)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_engine_ios_scenarios_test_runner_paths',
      category: 'toolchain',
      summary:
          'The iOS engine test runner locates its Dart entrypoint and engine '
          'checkout relative to the runner scripts, allowing invocation '
          'from outside the engine directory.',
      source: _minor350,
      section: 'Other changes (190822)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_ios_scenarios_app_extension_import',
      category: 'unverified_issue',
      summary:
          'Removes an unused GoldenTestManager import from the iOS Scenarios '
          'app extension tests.',
      source: _minor350,
      section: 'Other changes (190837)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_ios_scenarios_skia_golden_cleanup',
      category: 'unverified_issue',
      summary:
          'Removes the iOS Scenarios test app Skia golden selection code '
          'and obsolete Info_Skia.plist files. Golden lookup uses the '
          'Impeller names.',
      source: _minor350,
      section: 'Other changes (190827)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_platform_view_backdrop_clip_path_optimization',
      category: 'compatibility_fix',
      summary:
          'When a backdrop ClipPath covers a native platform view, the '
          'engine uses a rectangle or rounded rectangle clip for paths it '
          'recognizes as rectangles, ovals or rounded rectangles. Other '
          'shapes use the general path clip.',
      source: _minor350,
      section: 'Other changes (189118)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_dart_sdk_roll_c86be870_reverted',
      category: 'dependency',
      summary:
          'Reverts the engine Dart SDK roll to c86be8702638 after internal '
          'tests failed, restoring 558fb298e458 at that point in the release '
          'history. The 3.50.0 tag pins Dart at fa8c1270c374.',
      source: _minor350,
      section: 'Other changes (190934)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_skwasm_test_shard_reduction',
      category: 'unverified_issue',
      summary:
          'Reduces the Flutter repository Linux Skwasm test matrix from eight '
          'subshards to two.',
      source: _minor350,
      section: 'Other changes (190728)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_linux_arm64_desktop_engine_builder_promotion',
      category: 'unverified_issue',
      summary:
          'Removes the bringup flag from the ARM64 Linux desktop engine builder '
          'so the Flutter merge queue can schedule it.',
      source: _minor350,
      section: 'Other changes (190935)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_orphaned_devicelab_screenshot_tests',
      category: 'unverified_issue',
      summary:
          'Removes orphaned DeviceLab screenshot tasks, their shared helper and '
          'example screenshot file after the dependency on package:image was '
          'removed.',
      source: _minor350,
      section: 'Other changes (190879)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_analyze_examples_cross_imports',
      category: 'unverified_issue',
      summary:
          'Runs the examples cross-import checker as part of Flutter repository '
          'analysis, with explicit exceptions for existing cross imports.',
      source: _minor350,
      section: 'Other changes (190674)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_metal_image_upload_scheduling_lifecycle',
      category: 'compatibility_fix',
      summary:
          'Impeller submits Metal image uploads without waiting for each '
          'command buffer to be scheduled. Before disabling GPU access, it '
          'waits for pending upload buffers to be scheduled or reach a terminal '
          'state, preserving the iOS backgrounding barrier.',
      source: _minor350,
      section: 'Other changes (190445)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_video_player_2140_pub_roll',
      category: 'dependency',
      summary:
          'Updates the Flutter workspace video_player pin and lockfile from '
          '2.13.0 to 2.14.0. The 3.50.0 tag retains 2.14.0.',
      source: _minor350,
      section: 'Other changes (190958)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_agp_public_api_migration_documentation',
      category: 'unverified_issue',
      summary:
          'Adds contributor migration notes and a website draft for moving the '
          'Flutter Gradle Plugin from legacy Android Gradle Plugin internals '
          'and DSL to public APIs.',
      source: _minor350,
      section: 'Other changes (190842)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_linux_windowing_test_build_dependencies',
      category: 'unverified_issue',
      summary:
          'Adds Clang, CMake and Ninja to the Linux windowing test CI '
          'dependencies so the build can find its compiler and generator.',
      source: _minor350,
      section: 'Other changes (190119)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_sdk_archive_target_architecture',
      category: 'toolchain',
      summary:
          'Adds --target_arch to Flutter SDK release packaging for x64 or arm64 '
          'archives. The packaging script passes FLUTTER_HOST_ARCH to select '
          'the Dart SDK and host engine artifacts, then verifies the '
          'architecture of the downloaded Dart SDK.',
      source: _minor350,
      section: 'Other changes (190960)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_webview_flutter_android_4140_pub_roll',
      category: 'dependency',
      summary:
          'Updates the Flutter workspace webview_flutter_android pin and '
          'lockfile from 4.13.0 to 4.14.0. The 3.50.0 tag pins 4.14.1.',
      source: _minor350,
      section: 'Other changes (190977)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_ios_flavors_test_ci_promotion',
      category: 'unverified_issue',
      summary:
          'Promotes the Mac flavors_test_ios DeviceLab task out of bringup for '
          'post-submit CI.',
      source: _minor350,
      section: 'Other changes (190940)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_devicelab_led_contributor_skill',
      category: 'unverified_issue',
      summary:
          'Adds a contributor skill for running Flutter framework and engine '
          'pull request builds on DeviceLab with the LUCI led tool.',
      source: _minor350,
      section: 'Other changes (190937)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_luci_individual_framework_test_results',
      category: 'unverified_issue',
      summary:
          'Reports individual framework test case results to the active LUCI '
          'ResultDB invocation so the build Test Results tab can show per-test '
          'outcomes.',
      source: _minor350,
      section: 'Other changes (190254)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_android_sdk_test_gradle_distribution_cache',
      category: 'unverified_issue',
      summary:
          'Extends the Gradle distribution cache from the initial Windows CI '
          'shard to Flutter test targets that declare an Android SDK '
          'dependency, including targets that inherit it from platform '
          'defaults.',
      source: _minor350,
      section: 'Other changes (190723)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_ios_dynamic_module_engine_builder_xcode_26',
      category: 'unverified_issue',
      summary:
          'Moves the iOS dynamic module engine CI builder to macOS 15.7 and '
          'Xcode 26 build 17c52. The tagged builder also accepts macOS 26.6 '
          'hosts.',
      source: _minor350,
      section: 'Other changes (191012)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_material_cupertino_freeze_pr_guidance',
      category: 'unverified_issue',
      summary:
          'Posts guidance on Flutter pull requests that touch frozen Material '
          'or Cupertino paths, directing contributors to material_ui or '
          'cupertino_ui in the flutter/packages repository.',
      source: _minor350,
      section: 'Other changes (191033)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_analyzer_plugins_in_inner_options_diagnostic',
      category: 'unverified_issue',
      summary:
          'Adds a temporary suppression for the unrecognized_error_code warning '
          'on plugins_in_inner_options in Flutter repository analysis during a '
          'Dart analyzer roll.',
      source: _minor350,
      section: 'Other changes (191071)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_analyzer_plugin_relative_path_documentation',
      category: 'unverified_issue',
      summary:
          'Clarifies that Flutter repository analyzer plugin paths are relative '
          'to each subpackage evaluating the options and should be configured '
          'in that subpackage.',
      source: _minor350,
      section: 'Other changes (191077)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_framework_analyzer_plugin_rule_migrations',
      category: 'unverified_issue',
      summary:
          'Moves the framework checks for runtimeType in toString and expensive '
          'debug field initialization from repository scripts into AST-based '
          'analyzer rules. The tagged framework enables '
          'lazy_initialized_debug_expensive_fields and disables '
          'no_runtimetype_in_tostring because there are existing violations.',
      source: _minor350,
      section: 'Other changes (191035)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_wasm_issue_campaign_label',
      category: 'unverified_issue',
      summary:
          'Adds the c: tfw4 label to the Flutter WebAssembly issue form for the '
          'Try Flutter Web with WebAssembly campaign.',
      source: _minor350,
      section: 'Other changes (191084)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_analyzer_plugin_no_test_imports',
      category: 'unverified_issue',
      summary:
          'Moves verifyNoTestImports from the Flutter repository analysis '
          'script into the analyzer plugin. The AST rule flags direct imports '
          'of _test.dart files in its configured scope, with specific '
          'exemptions.',
      source: _minor350,
      section: 'Other changes (191124)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_analyzer_plugin_rule_reference',
      category: 'unverified_issue',
      summary:
          'Documents the Flutter repository analyzer plugin, including each '
          'rule’s severity, default state and scope, and how contributors can '
          'configure and test rules.',
      source: _minor350,
      section: 'Other changes (191076)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_web_tracing_timing_mac_arm64',
      category: 'unverified_issue',
      summary:
          'Updates the Flutter web benchmark trace capture to request Chrome '
          'thread timing and fall back to wall-clock event duration when thread '
          'timing is missing, addressing flakes on ARM64 macOS.',
      source: _minor350,
      section: 'Other changes (190759)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_engine_formatter_custom_git_diff_prefixes',
      category: 'toolchain',
      summary:
          'The Flutter engine development formatter sets explicit Git diff '
          'prefixes and checks that patches target the repository file. This '
          'prevents custom Git settings from writing formatted output to a file '
          'named -.',
      source: _minor350,
      section: 'Other changes (191108)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_taboo_documentation_analyzer_rule',
      category: 'toolchain',
      summary:
          'Moves the Flutter repository documentation check for the word '
          'simply from dev/bots/analyze.dart into the analyzer plugin rule '
          'taboo_documentation.',
      source: _minor350,
      section: 'Other changes (191125)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_thick_circle_arc_tessellation',
      category: 'compatibility_fix',
      summary:
          'When a circle\'s stroke half-width meets or exceeds its radius, '
          'Impeller tessellates it as a filled circle out to the stroke '
          'edge. It scales subdivisions using the outer radius and clamps '
          'stroked arc inner radii to avoid self-intersections.',
      source: _minor350,
      section: 'Other changes (191102)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_analyzer_visitor_target_paths',
      category: 'toolchain',
      summary:
          'Flutter repository analyzer plugin rules for issue links, '
          'integration test timeouts and framework imports check the target '
          'path before registering AST visitors.',
      source: _minor350,
      section: 'Other changes (191159)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_external_texture_layer_tree_snapshots',
      category: 'compatibility_fix',
      summary:
          'The engine passes the Impeller AiksContext through LayerTree '
          'flattening for image snapshots, allowing that rendering path '
          'to resolve external textures with the correct context.',
      source: _minor350,
      section: 'Other changes (191017)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_android_aar_owner_permissions_test',
      category: 'unverified_issue',
      summary:
          'The Android host-app AAR integration test checks owner read '
          'and write bits and tolerates other permission bits that vary '
          'with the test environment.',
      source: _minor350,
      section: 'Other changes (191019)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_windows_gradient_benchmarks',
      category: 'unverified_issue',
      summary:
          'Adds Windows Devicelab end-to-end gradient benchmarks for '
          'consistent, dynamic and static gradients.',
      source: _minor350,
      section: 'Other changes (191024)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_metal_wide_gamut_golden_filter',
      category: 'unverified_issue',
      summary:
          'Metal and Metal SDF golden tests skip for unavailable wide '
          'gamut only when the test requests it, so sRGB coverage runs '
          'on affected macOS test hosts.',
      source: _minor350,
      section: 'Other changes (191210)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_framework_test_ownership',
      category: 'unverified_issue',
      summary:
          'Updates TESTOWNERS for selected framework CI and Devicelab jobs '
          'and adjusts the ownership validator test.',
      source: _minor350,
      section: 'Other changes (191233)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_android_meminfo_parse_diagnostics',
      category: 'unverified_issue',
      summary:
          'When Android Devicelab cannot parse dumpsys meminfo, it throws '
          'a DeviceException that includes the package name and command output.',
      source: _minor350,
      section: 'Other changes (187254)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_windows_engine_goldens_presubmit',
      category: 'unverified_issue',
      summary:
          'Promotes the Flutter repository Windows engine integration '
          'golden test from bringup to presubmit.',
      source: _minor350,
      section: 'Other changes (191284)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_engine_macos_vsync_signpost_sdk_compilation',
      category: 'toolchain',
      summary:
          'The macOS engine scopes the ignored-attributes suppression to '
          'the vsync signpost call to allow source builds with the macOS '
          '27 SDK. The signpost uses a static logger.',
      source: _minor350,
      section: 'Other changes (191238)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_windows_text_shadow_benchmark_bringup',
      category: 'unverified_issue',
      summary:
          'Graduates the Flutter repository Windows text-shadow timeline '
          'benchmark from bringup to regular post-submit runs.',
      source: _minor350,
      section: 'Other changes (191010)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_skwasm_thread_local_skia_strike_cache',
      category: 'compatibility_fix',
      summary:
          'Skwasm builds enable thread-local Skia glyph strike caches '
          'at compile time using SK_ENABLE_THREADLOCAL_STRIKECACHE.',
      source: _minor350,
      section: 'Other changes (191014)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_ios_simulator_driver_bringup',
      category: 'unverified_issue',
      summary:
          'Graduates the migrated Flutter Devicelab iOS driver, frame '
          'number, keyboard resize and text field jobs from bringup.',
      source: _minor350,
      section: 'Other changes (191334)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_stable_changelog_sync_191383',
      category: 'unverified_issue',
      summary:
          'Copies the Flutter 3.47.0 and 3.47.1 sections from the stable '
          'changelog into the repository changelog.',
      source: _minor350,
      section: 'Other changes (191383)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_ios_team_agent_configuration',
      category: 'unverified_issue',
      summary:
          'Adds Flutter repository agent configuration for hosting iOS '
          'team contributor skills.',
      source: _minor350,
      section: 'Other changes (188286)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_engine_libpng_1_6_58',
      category: 'dependency',
      summary:
          'Updates the engine libpng dependency to 1.6.58. The 3.50.0 tag '
          'retains its pinned revision ced6b6c0c1e2.',
      source: _minor350,
      section: 'Other changes (191320)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_engine_windows_utf8_conversion_apis',
      category: 'compatibility_fix',
      summary:
          'The Windows engine FML string helpers convert between UTF-8 '
          'and UTF-16 using Win32 MultiByteToWideChar and WideCharToMultiByte.',
      source: _minor350,
      section: 'Other changes (191394)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_android_smoke_retry_engine_cache',
      category: 'unverified_issue',
      summary:
          'The Android hardware smoke fixture evicts cached engines on '
          'graphics failures and requests RGBA_8888. The CI driver runner '
          'allows two attempts and reports persistent EGL collapse as '
          'an infrastructure failure.',
      source: _minor350,
      section: 'Other changes (191374)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_windows_gallery_transition_benchmarks',
      category: 'unverified_issue',
      summary:
          'Adds Windows Gallery transition benchmarks for Skia and Impeller. '
          'The Gallery benchmark fixture uses the mobile layout in test mode '
          'to match the driver expectations.',
      source: _minor350,
      section: 'Other changes (191454, 191507)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_tooling_dart_sdk_staged_extraction',
      category: 'toolchain',
      summary:
          'The shell and PowerShell updaters extract the Dart SDK to a '
          'staging directory before moving it into bin/cache/dart-sdk. '
          'An interrupted extraction cannot leave partly extracted files '
          'at the final SDK path.',
      source: _minor350,
      section: 'Other changes (191263)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_complex_rounded_superellipse_fallback',
      category: 'compatibility_fix',
      summary:
          'With the Impeller SDF path enabled, eligible rounded '
          'superellipses with asymmetric or noncircular corners use the '
          'complex rounded superellipse shader. UberSDF handles matching '
          'circular corners.',
      source: _minor350,
      section: 'Other changes (191235)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_widget_test_layer_import_guidance',
      category: 'unverified_issue',
      summary:
          'Flutter repository agent guidance confines Material and '
          'Cupertino imports to their respective framework code and tests.',
      source: _minor350,
      section: 'Other changes (191588)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_tooling_windows_revision_stamp',
      category: 'toolchain',
      summary:
          'The Windows Flutter launcher reads the Git revision from the '
          'SDK checkout, including paths with spaces, so a revision change '
          'invalidates the cached Flutter tool snapshot.',
      source: _minor350,
      section: 'Other changes (191217)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_uber_sdf_octant_uniform_reduction',
      category: 'compatibility_fix',
      summary:
          'Impeller UberSDF computes the rounded superellipse octant offset '
          'from its shape dimensions, removing the octant_offset_c uniform and '
          'reducing shader register pressure.',
      source: _minor350,
      section: 'Other changes (191597)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_discoveryapis_commons_108_pub_roll',
      category: 'dependency',
      summary:
          'Updates the Flutter repository workspace pin and lockfile for '
          '_discoveryapis_commons from 1.0.7 to 1.0.8. The 3.50.0 tag retains '
          '1.0.8.',
      source: _minor350,
      section: 'Other changes (191726)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_ios_stocks_benchmark_uiscene',
      category: 'unverified_issue',
      summary:
          'Migrates the repository Stocks benchmark iOS host to UIScene and '
          'registers plugins when Flutter initializes the implicit engine.',
      source: _minor350,
      section: 'Other changes (191651)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_ios_microbenchmarks_uiscene',
      category: 'unverified_issue',
      summary:
          'Migrates the repository microbenchmarks iOS host to UIScene, with '
          'plugin registration in the implicit-engine callback.',
      source: _minor350,
      section: 'Other changes (191650)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_engine_darwin_swift_optimized_builds',
      category: 'toolchain',
      summary:
          'Optimized Flutter engine builds compile Swift with -Osize on iOS and '
          '-O on macOS by default. Shipping builds omit debug-only Swift '
          'assertions, and the macOS run loop uses a precondition for '
          'main-thread initialization.',
      source: _minor350,
      section: 'Other changes (191622)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_translated_bounded_backdrop_blur',
      category: 'compatibility_fix',
      summary:
          'Fixes translated bounded backdrop blurs by applying the full '
          'local-to-pass transform when mapping the blur bounds into backdrop '
          'texture space, including for scrolled content and translated '
          'transforms with scale and rotation.',
      source: _minor350,
      section: 'Other changes (191615)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_ios_channel_platform_view_benchmarks_uiscene',
      category: 'unverified_issue',
      summary:
          'Migrates the iOS hosts for the repository platform channel and both '
          'platform view layout benchmarks to UIScene, moving their Flutter '
          'engine setup to the implicit-engine callback.',
      source: _minor350,
      section: 'Other changes (191817)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_ios_devicelab_third_batch_promotion',
      category: 'unverified_issue',
      summary:
          'Removes the bringup flag from six post-submit iOS DeviceLab tasks '
          'covering integration tests, build defines, platform views, platform '
          'channels and keyboard hot restart.',
      source: _minor350,
      section: 'Other changes (191750)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_material_prompt_suggestion_icon_rtl_generation',
      category: 'unverified_issue',
      summary:
          'Adds prompt_suggestion to the Material icon generator’s RTL '
          'mirroring list so generated definitions request mirroring in '
          'right-to-left layouts.',
      source: _minor350,
      section: 'Other changes (191741)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_ios_complex_layout_benchmark_uiscene',
      category: 'unverified_issue',
      summary:
          'Migrates the repository complex layout benchmark iOS host to UIScene '
          'and moves its Flutter engine setup to the implicit-engine callback.',
      source: _minor350,
      section: 'Other changes (191619)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_ecosystem_codelab_triage_docs',
      category: 'unverified_issue',
      summary:
          'Updates Flutter repository issue triage for Framework-to-Ecosystem '
          'handoffs and routes codelab reports to the Flutter website '
          'repository.',
      source: _minor350,
      section: 'Other changes (191809)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_uber_sdf_gradient_addition_and_revert',
      category: 'compatibility_fix',
      summary:
          'The initial single-pass UberSDF linear and radial gradient '
          'implementation was reverted after a macOS wide-gamut test failure. '
          'PR 192124 restores it for supported shapes in the 3.50.0 tag after '
          'fixes for texture-backed gradients and wide-gamut colors.',
      source: _minor350,
      section: 'Other changes (190874, 191913)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_android_powervr_b_series_vulkan_fallback',
      category: 'compatibility_fix',
      summary:
          'Marks PowerVR B-series GPUs as unsuitable for the Android Impeller '
          'Vulkan backend, restoring the OpenGLES fallback on these devices.',
      source: _minor350,
      section: 'Other changes (191808)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_android_legacy_hybrid_composition_tests',
      category: 'unverified_issue',
      summary:
          'The hybrid Android views and Android engine test manifests disable '
          'Hybrid Composition++ explicitly so the legacy hybrid composition '
          'suite can still check its FlutterImageView hierarchy.',
      source: _minor350,
      section: 'Other changes (191894)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_stable_3472_changelog_sync',
      category: 'unverified_issue',
      summary:
          'Copies the existing Flutter 3.47.2 stable hotfix entries into the '
          'repository changelog.',
      source: _minor350,
      section: 'Other changes (191895)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_legacy_material_gen_defaults_deprecation',
      category: 'deprecation',
      summary:
          'Deprecates the Flutter repository’s legacy dev/tools/gen_defaults '
          'generator for the frozen SDK Material library. Active Material '
          'defaults generation uses packages/material_ui/tool/gen_defaults in '
          'flutter/packages, and the framework CI shard drops the legacy '
          'generator tests.',
      source: _minor350,
      section: 'Other changes (191911)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_macos_accessibility_test_notification_dictionary',
      category: 'unverified_issue',
      summary:
          'Records native macOS accessibility notification names and objects in '
          'an NSMutableDictionary in the engine test spy, preserving NSString '
          'keys directly.',
      source: _minor350,
      section: 'Other changes (191854)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_macos_accessibility_test_nsstring_assertions',
      category: 'unverified_issue',
      summary:
          'Compares NSString accessibility values directly in macOS engine '
          'tests, preserving embedded null characters that conversion to C '
          'strings would truncate.',
      source: _minor350,
      section: 'Other changes (191853)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_customer_tests_forui_suite_pin',
      category: 'dependency',
      summary:
          'Advances the external Flutter customer test suite pin to '
          '9853d386f609 to include forui widget and unit tests. The tagged pin '
          '6fd13ac5a4e3 descends from that revision.',
      source: _minor350,
      section: 'Other changes (191931)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_ios_integration_and_manual_hosts_uiscene',
      category: 'unverified_issue',
      summary:
          'Migrates six repository iOS hosts to UIScene, covering Flutter '
          'Gallery, app extensions, platform interaction, release smoke, '
          'wide-gamut and manual tests.',
      source: _minor350,
      section: 'Other changes (191652)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_ios_macrobenchmarks_uiscene',
      category: 'unverified_issue',
      summary:
          'Migrates the repository macrobenchmarks iOS host to UIScene, '
          'registering its plugins through the implicit-engine callback.',
      source: _minor350,
      section: 'Other changes (191648)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_main_target_pull_request_guidance',
      category: 'unverified_issue',
      summary:
          'Adds a Flutter repository workflow comment asking contributors who '
          'target main to retarget their pull request to master.',
      source: _minor350,
      section: 'Other changes (191973)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_quarterly_goldctl_update_workflow',
      category: 'unverified_issue',
      summary:
          'Extends the quarterly Flutter repository workflow to file goldctl '
          'update issues alongside its existing localization tasks.',
      source: _minor350,
      section: 'Other changes (191991)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_mac_binary_verification_android_aot_dependency',
      category: 'unverified_issue',
      summary:
          'Makes the Flutter Mac Verify Binaries workflow wait for the Linux '
          'mac_android_aot_engine build before verifying artifacts.',
      source: _minor350,
      section: 'Other changes (191999)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_texture_backed_gradient_stop_and_decal_fixes',
      category: 'compatibility_fix',
      summary:
          'Impeller fixes texture-backed gradient sampling at the decal endpoint '
          'and handles overlapping or closely spaced stops in gradient ramps capped '
          'at 1024 texels.',
      source: _minor350,
      section: 'Other changes (191925)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_hosted_skills_lint_dependency',
      category: 'dependency',
      summary:
          'Flutter repository dev/tools switches from a Git-pinned dart_skills_lint '
          'to the hosted skills_lint 0.5.1 package and updates its validation '
          'configuration.',
      source: _minor350,
      section: 'Other changes (191997)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_gradle_distribution_cipd_cache_publication',
      category: 'unverified_issue',
      summary:
          'Adds Flutter CI contributor documentation and a script with a dry-run '
          'option for packaging Gradle distributions into the CIPD cache.',
      source: _minor350,
      section: 'Other changes (190323)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_android_platform_view_fixtures_disable_hcpp',
      category: 'unverified_issue',
      summary:
          'Two Flutter platform-view benchmarks and two Android integration '
          'fixtures explicitly disable Hybrid Composition++ in their manifests to '
          'preserve the composition modes they exercise.',
      source: _minor350,
      section: 'Other changes (191908)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_website_documentation_pull_request_checklist',
      category: 'unverified_issue',
      summary:
          'Adds a Flutter repository pull request checklist item asking '
          'contributors to link a website documentation issue or pull request for a '
          'new feature when needed.',
      source: _minor350,
      section: 'Other changes (192080)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_wide_gamut_gradient_textures',
      category: 'compatibility_fix',
      summary:
          'Impeller preserves out-of-range RGB components in texture-backed '
          'gradient ramps with 32-bit floating-point RGBA channels. In-range ramps '
          'continue using 8-bit RGBA.',
      source: _minor350,
      section: 'Other changes (191980)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_ios_add_to_app_hosts_uiscene_windows',
      category: 'unverified_issue',
      summary:
          'Migrates the repository iOS add-to-app lifecycle and host app fixtures '
          'to UIScene. Scene delegates create their windows while application '
          'delegates initialize the Flutter engines.',
      source: _minor350,
      section: 'Other changes (191847)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_hybrid_android_views_driver_synchronization',
      category: 'unverified_issue',
      summary:
          'Stabilizes the hybrid Android views driver test by waiting for lazy '
          'handlers and transient callbacks and removing route transition durations '
          'in the test fixture.',
      source: _minor350,
      section: 'Other changes (191830)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_android_hardware_smoke_instrumented_ci_promotion',
      category: 'unverified_issue',
      summary:
          'Promotes the Flutter Vulkan and OpenGLES Android hardware smoke '
          'instrumentation shards from bringup to regular post-submit runs.',
      source: _minor350,
      section: 'Other changes (192197)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_ios_driver_second_batch_ci_promotion',
      category: 'unverified_issue',
      summary:
          'Removes bringup status from the post-submit iOS channels, routes and '
          'platform interaction driver jobs in Flutter Devicelab.',
      source: _minor350,
      section: 'Other changes (192174)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_uber_sdf_full_coverage_gamma_bypass',
      category: 'compatibility_fix',
      summary:
          'The Impeller UberSDF fragment shader skips edge gamma correction for '
          'fully covered pixels once coverage alpha reaches 1.0.',
      source: _minor350,
      section: 'Other changes (192193)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_gles_buffer_bindings_is_program_mock',
      category: 'unverified_issue',
      summary:
          'Adds a mock glIsProgram entry point and explicitly reports a valid '
          'program in the Impeller OpenGLES buffer bindings unit test.',
      source: _minor350,
      section: 'Other changes (192196)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_superseded_ai_rule_files_removal',
      category: 'deprecation',
      summary:
          'Removes the repository static docs/rules files for AI coding assistants. '
          'The remaining README directs readers to Flutter agent plugins and skills '
          'setup.',
      source: _minor350,
      section: 'Other changes (192185)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_backdrop_group_coverage_union',
      category: 'compatibility_fix',
      summary:
          'Impeller limits the shared snapshot for a backdrop group with equal '
          'filters to the union of its layer bounds, including explicit backdrop '
          'save-layer bounds.',
      source: _minor350,
      section: 'Other changes (191838)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_rotated_gradient_blur_snapshot_clipping',
      category: 'compatibility_fix',
      summary:
          'Impeller fixes clipping of rotated blurred gradient shapes by building '
          'the unrotated blur-input snapshot with only its own local transform, '
          'avoiding an incorrect screen-space clip.',
      source: _minor350,
      section: 'Other changes (192136)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_android_hcpp_surface_control_boolean_switch',
      category: 'compatibility_fix',
      summary:
          'The Android engine’s --enable-hcpp-and-surface-control switch treats '
          'a bare flag and true as enabled and honors false. Integration tests '
          'check that --no-enable-hcpp overrides an enabled manifest.',
      source: _minor350,
      section: 'Other changes (192202)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_uber_sdf_linear_and_radial_gradient_reland',
      category: 'compatibility_fix',
      summary:
          'Restores single-pass UberSDF rendering for eligible shapes with affine '
          'linear gradients and uniformly scaled radial gradients after the texture '
          'and wide-gamut fixes. The mask-and-blend path handles other color sources.',
      source: _minor350,
      section: 'Other changes (192124)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_ios_universal_link_simulator_fixture',
      category: 'unverified_issue',
      summary:
          'Adds a Flutter Devicelab iOS simulator fixture for cold and warm '
          'universal links and custom URL schemes, checking navigation events '
          'delivered to Flutter.',
      source: _minor350,
      section: 'Other changes (191443)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_ios_uiscene_plugin_deep_link_lifecycle_tests',
      category: 'unverified_issue',
      summary:
          'Adds native iOS add-to-app UI tests for cold and warm deep links through '
          'application and scene lifecycle callbacks in SwiftUI and UIKit plugin '
          'fixtures.',
      source: _minor350,
      section: 'Other changes (192173)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_ios_universal_link_ci_scheme_and_build_fix',
      category: 'unverified_issue',
      summary:
          'Fixes the iOS universal-link Devicelab job by configuring the simulator '
          'project with flutter build ios --simulator --config-only and enabling '
          'RunnerUITests in its shared Xcode scheme.',
      source: _minor350,
      section: 'Other changes (192321)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_macos_ios_engine_ci_device_dimension',
      category: 'unverified_issue',
      summary:
          'Updates the macOS iOS engine builders to select '
          'device_os=ignore_phone|none so the jobs can run on the new Mac CI '
          'workers.',
      source: _minor350,
      section: 'Other changes (192317)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_dartdoc_ci_doc_import_fix',
      category: 'dependency',
      summary:
          'The Flutter documentation job moves from dartdoc 9.0.6 to 9.0.8 to fix a '
          'doc import RangeError. The release-note title lists 9.0.9. The 3.50.0 '
          'tag uses 9.0.11.',
      source: _minor350,
      section: 'Other changes (192405)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_github_release_workflow_shell_lint_cleanup',
      category: 'unverified_issue',
      summary:
          'Fixes shell lint findings in six Flutter repository workflows by quoting '
          'arguments and GitHub output paths, grouping summary writes and checking '
          'the Dart DEPS download inline.',
      source: _minor350,
      section: 'Other changes (191987)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_engine_tool_editor_compilation_database',
      category: 'toolchain',
      summary:
          'The engine tool writes a separate LSP compilation database after Ninja '
          'runs. It combines GN compile commands with expanded Swift commands from '
          'Ninja and preserves GN’s database.',
      source: _minor350,
      section: 'Other changes (192395)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_dart_sdk_roll_4be1b711',
      category: 'dependency',
      summary:
          'Rolls the engine Dart SDK pin from 77094991d1c1 to 4be1b711b4ba across '
          'five revisions. The 3.50.0 tag pins descendant fa8c1270c374 for stable '
          'Dart 3.14.0.',
      source: _minor350,
      section: 'Other changes (192453)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_macos_wasm_local_engine_build_dependencies',
      category: 'unverified_issue',
      summary:
          'Restores Xcode for host utilities and adds OpenJDK for Emscripten’s '
          'Closure Compiler fallback in the macOS WebAssembly local-engine CI '
          'builders. The 3.50.0 tag retains Xcode build 17c52 and uses OpenJDK '
          '25.0.2 after the initial OpenJDK 21 pin.',
      source: _minor350,
      section: 'Other changes (192238)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_dart_engine_dependency_roll_2383823',
      category: 'dependency',
      summary:
          'Rolls the repository DEPS pin for Dart to 2383823382d9. The Flutter '
          '3.50.0 tag supersedes that revision with fa8c1270c374, which '
          'identifies Dart 3.14.0 stable.',
      source: _minor350,
      section: 'Other changes (192477)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_uber_sdf_rect_transform_pixel_size',
      category: 'compatibility_fix',
      summary:
          'Impeller UberSDF rectangles use device pixel size computed from the '
          'draw transform, including scale, rotation and skew. Draws with '
          'perspective transforms bypass the UberSDF path.',
      source: _minor350,
      section: 'Other changes (192267)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_linux_local_engine_builds_ci_promotion',
      category: 'unverified_issue',
      summary:
          'Removes the bringup flag from the master-branch Linux '
          'local_engine_builds CI target.',
      source: _minor350,
      section: 'Other changes (192511)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_luci_resultdb_test_pattern_types',
      category: 'unverified_issue',
      summary:
          'Adds explicit String types to destructured field variables in the '
          'repository LUCI ResultDB tests to satisfy '
          'specify_nonobvious_local_variable_types.',
      source: _minor350,
      section: 'Other changes (192543)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_windows_gradient_benchmark_promotion',
      category: 'unverified_issue',
      summary:
          'Promotes the Windows DeviceLab consistent, dynamic and static '
          'gradient performance benchmarks out of bringup. They run '
          'post-submit.',
      source: _minor350,
      section: 'Other changes (192581)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_web_benchmark_chrome_cleanup_reland',
      category: 'unverified_issue',
      summary:
          'Restores DeviceLab web benchmark cleanup after a Chrome lifecycle '
          'regression prompted a revert. The tagged harness closes the Shelf '
          'server, stops or disconnects Chrome, shuts down flutter run and '
          'retries temporary profile deletion. It handles SIGINT and, outside '
          'Windows, SIGTERM. A clean Chrome exit no longer triggers its error '
          'callback.',
      source: _minor350,
      section: 'Other changes (192584, 192615, 192655)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_mac_binary_verification_android_debug_dependency',
      category: 'unverified_issue',
      summary:
          'Makes the repository Mac Verify Binaries workflow also wait for the '
          'Linux Android debug engine builder, which produces the '
          'sky_engine.zip artifact used during Flutter tool setup.',
      source: _minor350,
      section: 'Other changes (192634)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_windows_gallery_transition_benchmark_promotion',
      category: 'unverified_issue',
      summary:
          'Promotes the Windows Gallery transition benchmarks for Impeller and '
          'Skia out of bringup. Both DeviceLab targets run post-submit.',
      source: _minor350,
      section: 'Other changes (192633, 192635)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_snippets_android_startup_windows_flavors_ci_promotion',
      category: 'unverified_issue',
      summary:
          'Removes bringup from the Linux snippets shard, the Linux Mokey '
          'Android Impeller OpenGLES startup benchmark and the Windows flavors '
          'test.',
      source: _minor350,
      section: 'Other changes (192637)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_macos_windowing_test_ruby_dependency',
      category: 'unverified_issue',
      summary:
          'Adds the ruby_3.1-pod_1.13 tool bundle to the repository macOS '
          'windowing test CI job.',
      source: _minor350,
      section: 'Other changes (192656)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_android_external_textures_test_gradle_lockfiles',
      category: 'unverified_issue',
      summary:
          'Regenerates the Android external textures integration test’s '
          'buildscript and app dependency lockfiles and updates its Gradle '
          'build configuration. The tagged test fixture later uses Gradle '
          '9.5.0, AGP 9.3.1 and Kotlin Gradle plugin 2.4.20.',
      source: _minor350,
      section: 'Other changes (192657)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_stable_3473_changelog_sync',
      category: 'unverified_issue',
      summary:
          'Copies the Flutter 3.47.3 hotfix entries from the stable branch into '
          'the repository changelog.',
      source: _minor350,
      section: 'Other changes (192499)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_external_textures_macos_windowing_windows_engine_ci_promotion',
      category: 'unverified_issue',
      summary:
          'Removes bringup from the Linux Android external textures integration '
          'test, macOS windowing test and unoptimized Windows engine builder. '
          'The Linux Android AOT engine size experiment replaces bringup with '
          'an explicit post-submit-only setting.',
      source: _minor350,
      section: 'Other changes (192752)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_macos_wasm_local_engine_arm64_builders',
      category: 'unverified_issue',
      summary:
          'Schedules Flutter’s non-RBE wasm_release and wasm_debug_unopt '
          'local-engine CI builds on arm64 Macs to reduce timeouts.',
      source: _minor350,
      section: 'Other changes (192817)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_android_engine_tests_first_native_frame',
      category: 'unverified_issue',
      summary:
          'Android engine integration tests wait for FlutterUiDisplayListener '
          'to report that the first Flutter frame is visible before capturing '
          'screenshots. The wait belongs to the repository native test driver.',
      source: _minor350,
      section: 'Other changes (191823)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_uber_sdf_stroke_base_shape_pixel_size',
      category: 'compatibility_fix',
      summary:
          'Uses the filled shape’s pixel size to antialias its UberSDF stroke, '
          'fixing artifacts on hairlines and other strokes near one device '
          'pixel or thinner.',
      source: _minor350,
      section: 'Other changes (192659)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_ios_external_ui_and_impeller_sdf_ci_promotion',
      category: 'unverified_issue',
      summary:
          'Promotes the repository external UI integration test and the Hello '
          'World Impeller SDF test out of bringup on the iOS CI host. Both run '
          'post-submit.',
      source: _minor350,
      section: 'Other changes (192872)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_android_engine_hcpp_ci_shard',
      category: 'unverified_issue',
      summary:
          'Moves Hybrid Composition++ integration tests out of the general '
          'Android Vulkan engine test shard into the dedicated '
          'android_engine_hcpp_tests Vulkan CI target.',
      source: _minor350,
      section: 'Other changes (192512)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_rounded_clip_backdrop_square_corner_fix_reverted',
      category: 'unverified_issue',
      summary:
          'Attempts to preserve rounded parent clips and their depth budget '
          'across Impeller backdrop render-pass splits, including for Cupertino '
          'sheets with ink effects. PR 193189 reverted this patch over a '
          'test-order dependency before Flutter 3.50.0.',
      source: _minor350,
      section: 'Other changes (191096)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_engine_freetype_2_14_2',
      category: 'dependency',
      summary:
          'Pins the engine’s vendored FreeType to a revision based on 2.14.2, '
          'which addresses CVE-2026-23865 in variable-font parsing.',
      source: _minor350,
      section: 'Other changes (192883)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_shared_darwin_plugin_test_deduplication',
      category: 'unverified_issue',
      summary:
          'Removes DeviceLab tests that manually converted separate iOS and '
          'macOS plugins to shared Darwin sources. The suite still exercises '
          'plugins generated directly with --platforms=darwin.',
      source: _minor350,
      section: 'Other changes (192890)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_circle_and_uber_sdf_draw_callback_allocations',
      category: 'compatibility_fix',
      summary:
          'Impeller uses DrawGeometry’s position-buffer path for circle and UberSDF '
          'draws and borrows the sampler binding during the synchronous callback, '
          'eliminating heap allocations from those per-draw captures.',
      source: _minor350,
      section: 'Other changes (192679)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_android_engine_hcpp_vulkan_ci_promotion',
      category: 'unverified_issue',
      summary:
          'Promotes the dedicated Android engine Hybrid Composition++ Vulkan '
          'emulator test shard from bringup to regular Flutter CI.',
      source: _minor350,
      section: 'Other changes (192932)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_first_party_package_issue_picker_update',
      category: 'unverified_issue',
      summary:
          'Updates the first-party package issue template choices, including adding '
          'cupertino_ui and material_ui and removing process.',
      source: _minor350,
      section: 'Other changes (192905)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_material_3_expressive_component_migration_checklist',
      category: 'unverified_issue',
      summary:
          'Documents how contributors implement Material 3 Expressive in '
          'material_ui one component at a time. The checklist keeps Material 3 as '
          'the default and uses component themes for explicit opt-in.',
      source: _minor350,
      section: 'Other changes (192519)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_dart_sdk_constraint_bump_workflow',
      category: 'toolchain',
      summary:
          'Adds a contributor script for replacing matching Dart SDK constraints '
          'across Flutter repository pubspecs, plus a documented quarterly bump '
          'policy and tracking issues.',
      source: _minor350,
      section: 'Other changes (192644)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_linux_ffi_readme_link',
      category: 'unverified_issue',
      summary:
          'Links the Flutter repository README’s FFI overview to the Linux native '
          'integration documentation alongside the existing platform references.',
      source: _minor350,
      section: 'Other changes (192981)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_engine_vendored_cli_util_dependency_override',
      category: 'dependency',
      summary:
          'Adds an engine workspace cli_util dependency override that resolves to '
          'the copy in Dart’s vendored tools package checkout.',
      source: _minor350,
      section: 'Other changes (192972)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_engine_tool_dotted_gn_target_labels',
      category: 'toolchain',
      summary:
          'The engine tool accepts dots inside GN target names and package path '
          'components. Identifiers still begin with a letter or underscore.',
      source: _minor350,
      section: 'Other changes (192423)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_mac_unopt_x64_ios_simulator_subbuild_removal',
      category: 'unverified_issue',
      summary:
          'Removes the x64 debug iOS simulator sub-build from the Mac mac_unopt CI '
          'builder, including its engine unit and scenario app test steps.',
      source: _minor350,
      section: 'Other changes (192960)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_first_party_android_plugin_kotlin_guidance',
      category: 'unverified_issue',
      summary:
          'Updates first-party Android plugin contributor guidance to favor Kotlin '
          'for new plugins, files and tests when practical, and to use Java when '
          'editing existing Java code.',
      source: _minor350,
      section: 'Other changes (192906)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_analyzer_plugin_standard_dart_test_runner',
      category: 'unverified_issue',
      summary:
          'Migrates the Flutter repository analyzer plugin’s unit tests to '
          'package:test and removes their test_reflective_loader dependency.',
      source: _minor350,
      section: 'Other changes (193017)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_impeller_display_list_text_benchmark_dispatch',
      category: 'unverified_issue',
      summary:
          'Fixes the engine display-list text benchmark to draw with DlTextImpeller '
          'on Impeller surfaces and DlTextSkia on Skia surfaces.',
      source: _minor350,
      section: 'Other changes (192677)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_stable_3448_3449_changelog_sync',
      category: 'unverified_issue',
      summary:
          'Copies Flutter 3.44.8 and 3.44.9 stable hotfix notes for Xcode 27 lipo '
          'verification, Android accessibility and iOS debug hangs into the '
          'repository changelog.',
      source: _minor350,
      section: 'Other changes (190685)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_linux_flavors_test_xvfb',
      category: 'unverified_issue',
      summary:
          'Enables Xvfb for the Linux flavors Devicelab test to supply an X display '
          'in CI.',
      source: _minor350,
      section: 'Other changes (193122)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_cupertino_ui_111_material_ui_140_pub_roll',
      category: 'dependency',
      summary:
          'Rolls the Flutter repository workspace to cupertino_ui 1.1.1 and '
          'material_ui 1.4.0. The 3.50.0 tag resolves cupertino_ui 1.1.1 and '
          'material_ui 1.5.0.',
      source: _minor350,
      section: 'Other changes (193138)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_web_triage_notes_reference',
      category: 'unverified_issue',
      summary:
          'Links the Flutter Web issue triage guide to supplementary notes on '
          'routing, prioritization and labeling.',
      source: _minor350,
      section: 'Other changes (192494)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_linux_flavors_test_ci_promotion',
      category: 'unverified_issue',
      summary:
          'Promotes the Linux flavors Devicelab test with Xvfb from bringup to '
          'regular post-submit CI.',
      source: _minor350,
      section: 'Other changes (193153)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_engine_fragment_and_canvas_test_expectations',
      category: 'unverified_issue',
      summary:
          'Awaits asynchronous fragment shader assertions and extends the canvas '
          'toImage versus toImageSync content test’s existing Linux exclusion to '
          'Impeller Vulkan.',
      source: _minor350,
      section: 'Other changes (193030)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_gles_arm_texture_buffer_upload_rebind',
      category: 'compatibility_fix',
      summary:
          'Impeller unbinds and rebinds the destination texture before buffer '
          'uploads on affected native OpenGLES Mali-G and Immortalis-G drivers, '
          'including devices whose driver release cannot be parsed.',
      source: _minor350,
      section: 'Other changes (192158)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_vulkan_generated_mipmap_workaround_scope',
      category: 'compatibility_fix',
      summary:
          'On affected Vulkan drivers, Impeller restricts sampled textures with '
          'generated mipmaps to a base-level view. Textures with app-uploaded mip '
          'levels keep their requested filtering.',
      source: _minor350,
      section: 'Other changes (190186)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_rounded_clip_backdrop_square_corner_revert',
      category: 'unverified_issue',
      summary:
          'Reverts the rounded-clip and depth-budget patch from PR 191096 over a '
          'test-order dependency. The 3.50.0 tag restores the earlier clip replay '
          'and depth behavior.',
      source: _minor350,
      section: 'Other changes (193189)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_platform_and_plugin_test_ownership_reassignment',
      category: 'unverified_issue',
      summary:
          'Reassigns Flutter repository test ownership for platform, plugin and '
          'Devicelab jobs previously assigned to stuartmorgan-g.',
      source: _minor350,
      section: 'Other changes (192904)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_web_macrobenchmark_server_port_entrypoint',
      category: 'unverified_issue',
      summary:
          'Uses one Web macrobenchmark entry point and passes the local server port '
          'to the DDC run with BENCHMARK_SERVER_PORT.',
      source: _minor350,
      section: 'Other changes (192765)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_raster_snapshot_base_mip_only',
      category: 'compatibility_fix',
      summary:
          'Impeller raster snapshots allocate only the base texture mip level, '
          'matching the snapshot data that gets propagated.',
      source: _minor350,
      section: 'Other changes (192074)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_ios_compile_benchmark_ci_promotion',
      category: 'unverified_issue',
      summary:
          'Promotes four Flutter Devicelab compile benchmarks from bringup to '
          'regular post-submit runs, covering basic Material, Gallery, hello world '
          'and Imitation Game.',
      source: _minor350,
      section: 'Other changes (193249)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_devicelab_test_bringup_documentation',
      category: 'unverified_issue',
      summary:
          'Corrects the DeviceLab test-flakiness guide to say that promoting a '
          'test from staging removes bringup: true or sets it to false.',
      source: _minor350,
      section: 'Other changes (192983)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_flutter_gpu_2d_texture_array_api',
      category: 'optional_modernization',
      summary:
          'Flutter GPU adds TextureType.texture2DArray and layerCount on '
          'GpuContext.createTexture. Texture.overwrite and '
          'ColorAttachment.slice address individual layers. '
          'GpuContext.doesSupportTextureArrays reports availability and returns '
          'false on OpenGLES because user shader bundles lack an OpenGL ES 3.0 '
          'variant.',
      source: _minor350,
      section: 'Other changes (190036)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_grouped_backdrop_content_depth_reservation',
      category: 'compatibility_fix',
      summary:
          'Impeller reserves depth for draws inside grouped backdrop layers '
          'that reuse a shared filtered snapshot. This prevents a debug-engine '
          'assertion when those layers draw their own content.',
      source: _minor350,
      section: 'Other changes (193176)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_android_unstable_emulator_api_37',
      category: 'unverified_issue',
      summary:
          'Updates the repository’s unstable Linux Android emulator pool to the '
          'API 37 x64 Google APIs image with 16 KB pages for staging test '
          'coverage.',
      source: _minor350,
      section: 'Other changes (193240)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_engine_git_hooks_worktree_path',
      category: 'toolchain',
      summary:
          'The engine Git hooks setup uses a repository-relative core.hooksPath '
          'and configures that setting per linked worktree, keeping hooks tied '
          'to the checkout where setup ran.',
      source: _minor350,
      section: 'Other changes (193170)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_web_tests_dynamic_ci_subshards',
      category: 'unverified_issue',
      summary:
          'Derives CanvasKit and Skwasm test subshard counts from the '
          'index_total values in repository CI. The final subshard also runs '
          'the flutter_web_plugins and Flutter Driver Web extension tests.',
      source: _minor350,
      section: 'Other changes (191003)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_android_add_to_app_test_agp_931',
      category: 'unverified_issue',
      summary:
          'Updates Flutter’s Android add-to-app test apps and fixtures for '
          'Android 17 coverage using AGP 9.3.1, Kotlin Gradle plugin 2.4.20 and '
          'Gradle 9.5.0.',
      source: _minor350,
      section: 'Other changes (193264)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_macos_triage_excludes_ios_prs',
      category: 'unverified_issue',
      summary:
          'Excludes pull requests labeled team-ios from the macOS framework '
          'pull request triage link to remove duplicate entries.',
      source: _minor350,
      section: 'Other changes (193315)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_uber_sdf_storage_buffer_gradients',
      category: 'compatibility_fix',
      summary:
          'UberSDF uses shader storage buffers for supported gradients when the '
          'Impeller backend supports them. The tagged OpenGLES backend '
          'continues to use texture-backed gradients.',
      source: _minor350,
      section: 'Other changes (192962)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_advanced_blend_backdrop_feedback_loop',
      category: 'compatibility_fix',
      summary:
          'Impeller skips restoring the backdrop when it is already in the '
          'active color attachment. This avoids a texture read/write feedback '
          'loop during advanced blends when offscreen MSAA and framebuffer '
          'fetch are unavailable, including on some ANGLE Direct3D 11 devices.',
      source: _minor350,
      section: 'Other changes (193306)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_web_benchmark_scene_build_and_render_timings',
      category: 'unverified_issue',
      summary:
          'Measures SceneBuilder.build() separately from the awaited render '
          'call in the repository web benchmark, so rendering time no longer '
          'affects the sceneBuildDuration metric.',
      source: _minor350,
      section: 'Other changes (193260)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_material_ui_150_pub_roll',
      category: 'dependency',
      summary:
          'Updates the Flutter repository workspace’s material_ui constraint to '
          '^1.5.0 and its lockfile to 1.5.0. The tag retains that resolution.',
      source: _minor350,
      section: 'Other changes (193460)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_stable_3474_3475_changelog_sync',
      category: 'unverified_issue',
      summary:
          'Copies the Flutter 3.47.4 and 3.47.5 hotfix entries from stable into '
          'the repository changelog.',
      source: _minor350,
      section: 'Other changes (193020)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_android_intent_security_test_ci_promotion',
      category: 'unverified_issue',
      summary:
          'Promotes the android_intent_security_test DeviceLab target out of '
          'bringup in the Linux Android emulator pool.',
      source: _minor350,
      section: 'Other changes (193469)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_macos_ci_15_and_26_hosts',
      category: 'unverified_issue',
      summary:
          'Allows macOS 15.7 and 26.6 hosts for many Flutter framework and '
          'engine CI targets. The 3.50.0 tag still permits both for several '
          'builders and pins some test shards, including the Safari engine '
          'suites, to macOS 26.6.',
      source: _minor350,
      section: 'Other changes (193317)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_engine_animated_image_alpha_after_opaque_frame',
      category: 'compatibility_fix',
      summary:
          'The native image decoder checks later frames for transparency when '
          'the first frame is opaque and chooses premultiplied alpha if needed. '
          'This fixes frame decode failures in affected animated GIF and WebP '
          'images.',
      source: _minor350,
      section: 'Other changes (193113)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_engine_shell_first_frame_callback_test_names',
      category: 'unverified_issue',
      summary:
          'Renames engine shell tests to match AddFirstFrameCallback, including '
          'the test that verifies the callback is deferred when no frame is '
          'rendered.',
      source: _minor350,
      section: 'Other changes (193418)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_engine_unawaited_futures_lint_cleanup',
      category: 'unverified_issue',
      summary:
          'Resolves unawaited_futures findings in engine test fixtures and '
          'repository tools by awaiting completion where needed and marking '
          'intentionally unawaited work.',
      source: _minor350,
      section: 'Other changes (193508)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_firebase_test_lab_android_17_device',
      category: 'unverified_issue',
      summary:
          'Adds physical device model cubs running Android 17 API 37 to the '
          'repository’s Firebase Test Lab release smoke-test matrix.',
      source: _minor350,
      section: 'Other changes (193251)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_devtools_customer_testing_revision_roll',
      category: 'dependency',
      summary:
          'Updates the Flutter customer-test checkout to 51bbf1a5e9d4 for a '
          'DevTools test update. The Flutter 3.50.0 tag uses the later '
          'customer-test pin 6fd13ac5a4e3.',
      source: _minor350,
      section: 'Other changes (193511)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_webview_flutter_wkwebview_3262_pub_roll',
      category: 'dependency',
      summary:
          'Updates the Flutter repository workspace’s webview_flutter_wkwebview '
          'dependency and lockfile from 3.26.1 to 3.26.2. The tag retains '
          '3.26.2.',
      source: _minor350,
      section: 'Other changes (193522)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_engine_gclient_unused_download_jdk_variable',
      category: 'unverified_issue',
      summary:
          'Removes the unused download_jdk gclient variable and its builder '
          'settings. The tagged engine dependency rules fetch OpenJDK 25.0.2 '
          'for hosts other than Linux arm64.',
      source: _minor350,
      section: 'Other changes (188571)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_dart_sdk_bump_release_alignment',
      category: 'unverified_issue',
      summary:
          'Updates the repository Dart SDK bump guide and recurring task to '
          'coordinate large changes such as reformatting or lint migrations '
          'with the release team and its release branches.',
      source: _minor350,
      section: 'Other changes (193131)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_android_module_aar_legacy_agp_java17_test',
      category: 'unverified_issue',
      summary:
          'Splits the repository’s legacy module AAR host-app test using Gradle '
          '8.4 and AGP 8.2.1 into a CI target pinned to Java 17. The modern '
          'test uses Gradle 9.5.0 and AGP 9.3.1 on the default CI JDK.',
      source: _minor350,
      section: 'Other changes (193467)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_vulkan_embedder_test_context_extensions',
      category: 'unverified_issue',
      summary:
          'The Vulkan embedder test fixture enables and reports supported '
          'surface, window-system and swapchain extensions so Impeller can '
          'initialize for offscreen tests. It also initializes '
          'FlutterVulkanImage.struct_size for the test backing store.',
      source: _minor350,
      section: 'Other changes (193002)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_engine_android_17_emulator_image',
      category: 'unverified_issue',
      summary:
          'Updates the Linux engine emulator test builder to use the x64 Android 17 '
          'Google APIs image with 16 KB pages.',
      source: _minor350,
      section: 'Other changes (193239)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_vulkan_embedder_test_exact_proc_names',
      category: 'unverified_issue',
      summary:
          'Uses exact string comparisons when the Vulkan embedder test intercepts '
          'procedure lookup calls so function names sharing a prefix stay distinct.',
      source: _minor350,
      section: 'Other changes (192999)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_dev_tooling_doc_comment_references',
      category: 'unverified_issue',
      summary:
          'Fixes unresolved documentation comment references in Flutter repository '
          'tooling, Devicelab helpers, snippets and analyzer test fixtures.',
      source: _minor350,
      section: 'Other changes (193501)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_customer_testing_ci_script_absolute_path',
      category: 'unverified_issue',
      summary:
          'The Flutter repository customer test suite runner invokes ci.sh or '
          'ci.bat from an absolute checkout path on each host.',
      source: _minor350,
      section: 'Other changes (193582)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_offscreen_advanced_blend_render_target_sampling',
      category: 'compatibility_fix',
      summary:
          'Impeller samples both offscreen advanced-blend inputs using the same '
          'integral rectangle as the render target, preserving partial edge pixels '
          'and avoiding drift in stacked blends.',
      source: _minor350,
      section: 'Other changes (192988)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_engine_wasm_gn_runtime_mode_argument',
      category: 'toolchain',
      summary:
          'Passes the selected debug, profile or release runtime mode to GN as '
          'flutter_runtime_mode for WebAssembly engine builds.',
      source: _minor350,
      section: 'Other changes (193407)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_android_module_aar_java17_ci_promotion',
      category: 'unverified_issue',
      summary:
          'Promotes the Linux Devicelab module AAR host-app test pinned to Java 17 '
          'from bringup to regular CI.',
      source: _minor350,
      section: 'Other changes (193580)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_customer_testing_posix_command_shell',
      category: 'unverified_issue',
      summary:
          'The customer test runner uses /usr/bin/env to start Bash on non-Windows '
          'hosts, so relative commands and quoting resolve within the test working '
          'directory.',
      source: _minor350,
      section: 'Other changes (193664)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_stable_3476_changelog_sync',
      category: 'unverified_issue',
      summary:
          'Copies the existing Flutter 3.47.6 stable hotfix note about a Windows '
          'production app hang into the repository changelog.',
      source: _minor350,
      section: 'Other changes (193666)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_linux_windowing_test_xvfb_and_openbox',
      category: 'unverified_issue',
      summary:
          'Supplies an Xvfb display for the Linux windowing Devicelab job and '
          'starts Openbox around the test so it can exercise window placement.',
      source: _minor350,
      section: 'Other changes (193529)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_gles_render_pass_state_deduplication',
      category: 'compatibility_fix',
      summary:
          'Impeller caches OpenGLES state within each render pass to skip redundant '
          'program, blending, depth, stencil, viewport and scissor calls across '
          'draws.',
      source: _minor350,
      section: 'Other changes (193427)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_vulkan_embedder_external_texture_frame_callback',
      category: 'optional_modernization',
      summary:
          'Vulkan embedders can supply synchronized, embedder-owned VkImages '
          'through the external texture frame callback. Skia and Impeller can '
          'sample supported RGBA, BGRA and multi-planar YUV formats.',
      source: _minor350,
      section: 'Other changes (188855)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_apple_devicelab_test_ownership_redistribution',
      category: 'unverified_issue',
      summary:
          'Reassigns ownership of iOS and macOS Flutter Devicelab tasks, including '
          'build, integration and performance tests.',
      source: _minor350,
      section: 'Other changes (193589)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_record_use_test_link_hook_pattern_type',
      category: 'unverified_issue',
      summary:
          'Adds an explicit String type to the string constant pattern in the '
          'record-use integration test package’s link hook to satisfy the analyzer '
          'lint.',
      source: _minor350,
      section: 'Other changes (193720)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_flutter_gpu_reusable_binding_set_api',
      category: 'optional_modernization',
      summary:
          'Flutter GPU adds GpuContext.createBindingSet and RenderPass.bindSet to '
          'reuse reflected uniforms and textures across draws. A pass has four set '
          'slots, and direct bindings can override set members.',
      source: _minor350,
      section: 'Other changes (190400)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_web_benchmark_gc_before_reload',
      category: 'unverified_issue',
      summary:
          'Devicelab Web benchmarks request Chrome garbage collection before the '
          'next page reload to reclaim detached documents and limit shared-memory '
          'use on CI.',
      source: _minor350,
      section: 'Other changes (193822)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_engine_platform_message_dead_dart_port_response',
      category: 'compatibility_fix',
      summary:
          'The engine warns and drops a platform message response when posting to '
          'the Dart port fails, avoiding a crash when the port has closed.',
      source: _minor350,
      section: 'Other changes (193827)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_android_intent_test_adb_discovery',
      category: 'unverified_issue',
      summary:
          'Uses Devicelab’s AndroidDevice ADB and shell helpers in the intent '
          'parsing test so the test uses the SDK-resolved ADB executable.',
      source: _minor350,
      section: 'Other changes (193828)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_metal_pipeline_library_concurrent_access',
      category: 'compatibility_fix',
      summary:
          'Guards Impeller’s Metal render and compute pipeline maps with a mutex, '
          'preventing concurrent Flutter GPU and raster lookups and inserts from '
          'racing.',
      source: _minor350,
      section: 'Other changes (193722)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_android_17_ci_gradle_950_cache',
      category: 'unverified_issue',
      summary:
          'Updates Flutter CI and its CIPD packaging script to include Gradle 9.5.0 '
          'bin and all distributions alongside the retained Gradle 8.4, 8.14 and '
          '9.3.1 bin distributions.',
      source: _minor350,
      section: 'Other changes (193874)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_vulkan_external_texture_skia_include_paths',
      category: 'unverified_issue',
      summary:
          'Uses the engine’s third_party/skia include paths for SkCanvas and '
          'SkPaint in the Vulkan external texture implementation.',
      source: _minor350,
      section: 'Other changes (193853)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_ios_ci_macos_15_temporary_host_limit',
      category: 'unverified_issue',
      summary:
          'Temporarily limits the iOS CI host pools to Mac-15.7. The Flutter 3.50.0 '
          'tag allows Mac-15.7 and Mac-26.6 again for the affected pools.',
      source: _minor350,
      section: 'Other changes (193915)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_dart_sdk_roll_b646f112_reverted',
      category: 'dependency',
      summary:
          'Reverts PR 193908 after it blocked the tree, returning the engine’s Dart '
          'SDK pin from b646f11238c8 to 16edd71d74e3 at that point. Flutter 3.50.0 '
          'pins fa8c1270c374 for stable Dart 3.14.0.',
      source: _minor350,
      section: 'Other changes (193934)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_android_intent_parsing_ci_promotion',
      category: 'unverified_issue',
      summary:
          'Promotes the Flutter Devicelab Android intent parsing emulator test from '
          'bringup to regular CI.',
      source: _minor350,
      section: 'Other changes (193952)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_impeller_golden_test_shader_coverage_flags',
      category: 'unverified_issue',
      summary:
          'Debug Impeller golden tests can report warmed pipeline variants they '
          'never draw with using --shader-report and fail on unused shaders using '
          '--fail-on-unused-shaders.',
      source: _minor350,
      section: 'Other changes (193319)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_vulkan_impeller_external_view_embedder_root_surface_ownership',
      category: 'compatibility_fix',
      summary:
          'Impeller’s Vulkan surface skips root-surface acquisition and '
          'presentation when the external view embedder owns composition. '
          'Per-frame thread-local resource cleanup still runs.',
      source: _minor350,
      section: 'Other changes (193000)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_discontinued_isolate_dependency_removal',
      category: 'dependency',
      summary:
          'Removes the discontinued isolate 2.1.1 package from the Flutter '
          'repository workspace dependencies and lockfile.',
      source: _minor350,
      section: 'Other changes (193394)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_gallery_adaptive_breakpoints_package_removal',
      category: 'dependency',
      summary:
          'Removes the discontinued adaptive_breakpoints dependency from the '
          'Flutter repository and its Gallery integration test app. The Gallery '
          'computes the same 1024 and 1440 logical-pixel breakpoints from '
          'MediaQuery width.',
      source: _minor350,
      section: 'Other changes (193393)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_android_hcpp_platform_view_filter_limitations',
      category: 'unverified_issue',
      summary:
          'Documents that Android Hybrid Composition++ composites native views '
          'on separate surfaces. BackdropFilter and ImageFilter effects applied '
          'to or over those platform views, including overscroll stretch, are '
          'unsupported.',
      source: _minor350,
      section: 'Other changes (194026)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_comment_references_lint_blocker',
      category: 'unverified_issue',
      summary:
          'Updates the issue cited for the disabled comment_references lint in '
          'the Flutter repository’s shared analyzer configuration to Dart SDK '
          'issue 64540.',
      source: _minor350,
      section: 'Other changes (193958)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_stable_3477_changelog_sync',
      category: 'unverified_issue',
      summary:
          'Copies the Flutter 3.47.7 hotfix changelog from stable, including '
          'two iOS accessibility fixes.',
      source: _minor350,
      section: 'Other changes (194033)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_dartdoc_9011_prefixed_doc_imports',
      category: 'dependency',
      summary:
          'Pins the Flutter documentation builder to dartdoc 9.0.11, fixing a '
          'crash when resolving comment references through prefixed '
          'documentation imports with analyzer 14.5.0.',
      source: _minor350,
      section: 'Other changes (194076)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_vulkan_wrapped_texture_helper_extraction',
      category: 'unverified_issue',
      summary:
          'Extracts WrapTextureSourceVK from the Vulkan GPU surface into the '
          'Impeller Vulkan backend. The shared helper creates an image view for '
          'a caller-owned Vulkan image.',
      source: _minor350,
      section: 'Other changes (193001)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_luci_bb_and_led_documentation',
      category: 'unverified_issue',
      summary:
          'Adds Flutter CI documentation for LUCI authentication and access, '
          'using bb to inspect or schedule configured builders and led to '
          'change build execution settings.',
      source: _minor350,
      section: 'Other changes (193859)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_gles_pipeline_library_program_cache_refactor',
      category: 'unverified_issue',
      summary:
          'Separates the Impeller OpenGLES program cache from pipeline creation '
          'and introduces PendingProgram for programs being linked. Compile '
          'queues become backend implementation details.',
      source: _minor350,
      section: 'Other changes (193985)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_sampler_cache_thread_safety',
      category: 'compatibility_fix',
      summary:
          'Protects the Metal, Vulkan and OpenGLES sampler caches with locks '
          'when Flutter GPU’s UI thread and Impeller’s raster thread request '
          'samplers concurrently. Metal and Vulkan recheck the cache before '
          'inserting a newly created sampler.',
      source: _minor350,
      section: 'Other changes (193738)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_macos_26_remaining_ci_suites',
      category: 'unverified_issue',
      summary:
          'Moves the remaining affected Flutter test suites toward macOS 26.6 '
          'runners for CI and golden consistency. The tag pins the framework '
          'libraries, widgets and Impeller suites and Safari engine suites to '
          'macOS 26.6. The iOS Gallery transition benchmark uses a macOS 26.6 '
          'arm64 host.',
      source: _minor350,
      section: 'Other changes (193825)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_customer_tests_material_and_cupertino_ui_pin',
      category: 'dependency',
      summary:
          'Pins Flutter’s customer test suite to 6fd13ac5a4e3 to pick up its '
          'adoption of the standalone material_ui and cupertino_ui packages. '
          'The stable tag retains that pin.',
      source: _minor350,
      section: 'Other changes (194236)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_impeller_ios_hdr_image_packing_precision',
      category: 'compatibility_fix',
      summary:
          'Uses 16-bit floating-point RGBA for HDR image decoding on the iOS '
          'Impeller wide-gamut path to avoid out-of-range color artifacts. '
          'Opaque SDR wide-gamut images can still use 10-bit XR packing.',
      source: _minor350,
      section: 'Other changes (192526)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_dart_sdk_candidate_rolls_and_stable_314_pin',
      category: 'dependency',
      summary:
          'Rolls Flutter DEPS through Dart revisions 5933cb486b4a and '
          'f6300bc9c8d2 before pinning the Flutter 3.50.0 tag to '
          'fa8c1270c374c1346931583a17c3b7f278d3822d, Dart 3.14.0 stable.',
      source: _minor350,
      section: 'Other changes (193982, 195124, 196051)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_3500_prerelease_branch_stamp_and_engine_pin',
      category: 'dependency',
      summary:
          'Stamps flutter-3.50-candidate.0 for 3.50.0-0.1.pre and advances the '
          'beta engine pin from 0e4dea427d51 to b890cddcf838. These are '
          'prerelease build revisions.',
      source: _minor350,
      section: 'Other changes (194323, 194327)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_3500_candidate_engine_revision_syncs',
      category: 'dependency',
      summary:
          'Advances the candidate engine.version pin through c59629b7015c, '
          '8ec493d4d9cd, 1b9ee1a58581 and d7ec6a162d83 before the final Flutter '
          '3.50.0 engine sync.',
      source: _minor350,
      section: 'Other changes (195135, 195497, 195935, 196062)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_web_engine_brotli_121_woff2_security_update',
      category: 'dependency',
      summary:
          'Updates bundled Brotli to 1.2.1 in the Flutter Web engine to address '
          'CVE-2026-111497 in WOFF2 font decoding used by CanvasKit and Skwasm.',
      source: _minor350,
      section: 'Other changes (195615)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_ios_impeller_benchmark_suite_consolidation',
      category: 'unverified_issue',
      summary:
          'Combines ten iOS Impeller benchmarks under the '
          'impeller_primitives_perf_suite_ios__timeline_summary DeviceLab task '
          'on the release branch. The suite includes primitive draws, blur and '
          'path tessellation.',
      source: _minor350,
      section: 'Other changes (196009)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_mac_unopt_standalone_engine_ci_builders',
      category: 'unverified_issue',
      summary:
          'Replaces the mac_unopt CI orchestrator with eight standalone ARM64 '
          'Mac engine builders, including host test, license and unoptimized '
          'build jobs and iOS simulator jobs.',
      source: _minor350,
      section: 'Other changes (196058)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_3500_stable_changelog_links',
      category: 'unverified_issue',
      summary:
          'Adds the Flutter 3.50.0 changelog entry linking to the stable tag, '
          'the release announcement and the detailed publisher notes.',
      source: _minor350,
      section: 'Other changes (195915)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_native_plugin_binding_and_registrar_engine_id',
      category: 'compatibility_fix',
      summary:
          'Native plugins can identify their Flutter engine with '
          'FlutterPluginBinding.getEngineId() on Android and engineIdentifier '
          'on FlutterBaseRegistrar on iOS or FlutterPluginRegistrar on macOS. '
          'The value matches PlatformDispatcher.instance.engineId for '
          'per-engine JNI or FFI registration. Handwritten Apple registrar '
          'fakes must implement the required property.',
      source: _minor350,
      section: 'Other changes (196145)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_other_repository_3500_final_engine_release_revision',
      category: 'dependency',
      summary:
          'Sets the Flutter 3.50.0 tag’s engine.version to '
          '371f77202a73e8dff57a8b3bff75bca55c090aee, the engine commit that '
          'includes the native plugin engine identity APIs.',
      source: _minor350,
      section: 'Other changes (196215)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_soft_hyphen_rendering',
      category: 'required_compatibility',
      summary:
          'Native text can render soft hyphens at line breaks and change text '
          'width or golden images. TextStyle.getParagraphStyle overrides must '
          'accept the new hyphens parameter. Web rendering follows a later release.',
      source: _softHyphens,
      section: 'Background, Migration guide, and Timeline',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_web_safe_area',
      category: 'required_compatibility',
      summary:
          'Web apps that already declare viewport-fit=cover render edge to '
          'edge and receive browser safe-area insets. Review obscured controls '
          'or restore the default contained viewport.',
      source: _webSafeArea,
      section: 'Summary and Migration guide',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3500_widgetspan_rtl',
      category: 'required_compatibility',
      summary:
          'WidgetSpan placeholders follow visual bidirectional order in RTL '
          'and mixed-direction text. Review workarounds for the prior order '
          'and update affected golden tests.',
      source: _widgetSpanRtl,
      section: 'Summary and Migration guide',
    ),
  ],
  '3.50.1': [
    SdkGuidanceFinding(
      id: 'flutter_3501_android_gradle',
      category: 'toolchain',
      summary:
          'Fixes Gradle configuration failures with plugins and custom or '
          'app-only Android build types, and restores reuse of the Gradle '
          'configuration cache.',
      source: _patch350,
      section: 'Flutter 3.50 Changes / 3.50.1 (196412, 195006)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3501_android_artifacts',
      category: 'compatibility_fix',
      summary:
          'Restores packaging of affected hidden assets and assets under '
          'underscore-prefixed directories. Fixes split APK version codes '
          'when the version code is declared only in AndroidManifest.xml.',
      source: _patch350,
      section: 'Flutter 3.50 Changes / 3.50.1 (196444, 196559)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3501_web_runtime_and_assets',
      category: 'compatibility_fix',
      summary:
          'Fixes dynamic text hangs or crashes on cross-origin isolated Web '
          'Wasm builds and preserves Web index.html when switching from a '
          'content-hash build to an ordinary build.',
      source: _patch350,
      section: 'Flutter 3.50 Changes / 3.50.1 (193695, 196452)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3501_desktop_rendering',
      category: 'compatibility_fix',
      summary:
          'Corrects shifted Linux app content on display drivers that lack '
          'glBlitFramebuffer.',
      source: _patch350,
      section: 'Flutter 3.50 Changes / 3.50.1 (195885)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3501_debug_tool_diagnostics',
      category: 'toolchain',
      summary:
          'Fixes Chrome debugging timeouts for large web apps and crashes '
          'when requesting Skia screenshots with Impeller or starting a debug '
          'session with unavailable temporary storage.',
      source: _patch350,
      section: 'Flutter 3.50 Changes / 3.50.1 (webdev 2883, 196119, 196118)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3501_macos_test_external_volume',
      category: 'toolchain',
      summary:
          'Fixes cross-device cleanup failures when flutter test uses a '
          'project or build directory on an external macOS volume.',
      source: _patch350,
      section: 'Flutter 3.50 Changes / 3.50.1 (196121)',
    ),
  ],
  '3.50.2': [
    SdkGuidanceFinding(
      id: 'flutter_3502_windows_gpu_race',
      category: 'compatibility_fix',
      summary: 'Fixes a Windows crash during concurrent GPU work on the IO and raster threads.',
      source: flutter3502Changelog,
      section: 'Flutter 3.50 Changes / 3.50.2 (196618)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3502_web_test_assets',
      category: 'toolchain',
      summary: 'Reuses test assets across Chrome test suites instead of downloading them for each suite.',
      source: flutter3502Changelog,
      section: 'Flutter 3.50 Changes / 3.50.2 (195700)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3502_standalone_ui_localizations',
      category: 'toolchain',
      summary: 'Fixes generated localization delegate imports for apps using standalone Material or Cupertino packages.',
      source: flutter3502Changelog,
      section: 'Flutter 3.50 Changes / 3.50.2 (191072)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3502_linux_rendering',
      category: 'compatibility_fix',
      summary: 'Addresses performance regressions and lockups in the new Linux renderer.',
      source: flutter3502Changelog,
      section: 'Flutter 3.50 Changes / 3.50.2 (101591, 196529)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3502_ios_shutdown_messages',
      category: 'compatibility_fix',
      summary: 'Fixes iOS crashes when a plugin sends a platform message or registers a channel after engine shutdown.',
      source: flutter3502Changelog,
      section: 'Flutter 3.50 Changes / 3.50.2 (195495)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3502_repository_url_redaction',
      category: 'toolchain',
      summary: 'Redacts embedded credentials when Flutter tooling resolves the SDK repository URL, including FLUTTER_GIT_URL.',
      source: flutter3502Changelog,
      section: 'Flutter 3.50 Changes / 3.50.2 (197400)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3502_xcode_temporary_directory',
      category: 'toolchain',
      summary: 'Handles a missing temporary Xcode build directory during iOS builds on macOS.',
      source: flutter3502Changelog,
      section: 'Flutter 3.50 Changes / 3.50.2 (195906)',
    ),
    SdkGuidanceFinding(
      id: 'flutter_3502_bundled_dart',
      category: 'dependency',
      summary: 'Updates the bundled Dart SDK to stable 3.14.2.',
      source: flutter3502Changelog,
      section: 'Flutter 3.50 Changes / 3.50.2 (197799)',
    ),
  ],
};

/// Exact source lines reviewed for the pinned Flutter patch changelogs.
const flutterPatchLineReviews = <String, SdkSourceLineReview>{
  '3.47.7': (
    source: _patch3477,
    headingLine: 35,
    findings: {
      'flutter_3477_ios_accessibility': [36, 37],
    },
    structuralLines: [],
  ),
  '3.47.8': (
    source: flutter347HotfixChangelog,
    headingLine: 40,
    findings: {
      'flutter_3478_dart_certificate_security': [42, 43, 44],
      'flutter_3478_flutter_tool_crashes': [46, 47],
    },
    structuralLines: [45],
  ),
  '3.47.9': (
    source: flutter347HotfixChangelog,
    headingLine: 35,
    findings: {
      'flutter_3479_windows_path_diagnostics': [36],
      'flutter_3479_native_assets_workspaces': [37],
      'flutter_3479_extensible_context_menu': [38],
    },
    structuralLines: [],
  ),
  '3.50.1': (
    source: _patch350,
    headingLine: 35,
    findings: {
      'flutter_3501_android_gradle': [36, 46],
      'flutter_3501_android_artifacts': [37, 45],
      'flutter_3501_web_runtime_and_assets': [38, 41],
      'flutter_3501_desktop_rendering': [40],
      'flutter_3501_debug_tool_diagnostics': [39, 42, 43],
      'flutter_3501_macos_test_external_volume': [44],
    },
    structuralLines: [],
  ),
  '3.50.2': (
    source: flutter3502Changelog,
    headingLine: 35,
    findings: {
      'flutter_3502_windows_gpu_race': [36],
      'flutter_3502_web_test_assets': [37],
      'flutter_3502_standalone_ui_localizations': [38],
      'flutter_3502_linux_rendering': [39],
      'flutter_3502_ios_shutdown_messages': [40],
      'flutter_3502_repository_url_redaction': [41],
      'flutter_3502_xcode_temporary_directory': [42],
      'flutter_3502_bundled_dart': [43],
    },
    structuralLines: [],
  ),
};

/// Release-note lines that directly support findings reviewed for Flutter 3.50.0.
const flutterMinorLineReviews = <String, SdkSourceLineReview>{
  '3.50.0': (
    source: _minor350,
    headingLine: 1,
    findings: {
      'flutter_3500_design_libraries_deprecation': [303],
      'flutter_3500_standalone_create_templates': [772],
      'flutter_3500_android_release_engine_flags': [416, 422, 439, 800],
      'flutter_3500_android_entrypoint_verification': [435],
      'flutter_3500_android_gradle_plugin_minimum': [442],
      'flutter_3500_framework_experimental_linux_window_registration_and_popup_controllers':
          [13, 19],
      'flutter_3500_framework_web_font_change_notification_await': [14],
      'flutter_3500_framework_text_style_nan_height_assertions': [15],
      'flutter_3500_framework_web_text_field_focus_across_tab_switches': [16],
      'flutter_3500_framework_experimental_window_scope_updates_and_destruction':
          [17, 35],
      'flutter_3500_framework_repository_android_platform_view_golden_synchronization':
          [18],
      'flutter_3500_framework_hook_record_use_dependency_roll': [20],
      'flutter_3500_framework_repository_zero_size_widget_tests': [21],
      'flutter_3500_framework_repository_impeller_playground_render_coverage': [
        22,
      ],
      'flutter_3500_framework_repository_scroll_semantics_test_imports': [23],
      'flutter_3500_framework_gesture_arena_rejected_eager_winner': [24],
      'flutter_3500_framework_render_object_attachment_and_widget_tester_animation_contracts':
          [25],
      'flutter_3500_framework_repository_cupertino_magnifier_sample_paths': [
        26,
      ],
      'flutter_3500_framework_overlapping_drag_targets': [27],
      'flutter_3500_framework_value_key_type_literal_simplification': [28],
      'flutter_3500_framework_raw_image_blend_mode': [29],
      'flutter_3500_framework_ios_semantics_bridge_lifetime': [30],
      'flutter_3500_framework_android_email_otp_autofill_hint': [31],
      'flutter_3500_framework_widgets_scroll_cache_extent_export': [32],
      'flutter_3500_framework_repository_drag_test_independence': [33],
      'flutter_3500_framework_stack_trace_package_async_gap_parsing': [34],
      'flutter_3500_framework_stretching_overscroll_controller_cleanup': [36],
      'flutter_3500_framework_flutter_test_widgets_app_export': [37],
      'flutter_3500_framework_box_decoration_custom_border_interpolation': [38],
      'flutter_3500_framework_ios_embedder_unused_parameters_cleanup': [39],
      'flutter_3500_framework_overlay_portal_layout_builder_sample': [40],
      'flutter_3500_framework_general_dialog_route_barrier_builder': [41],
      'flutter_3500_framework_android_engine_embedding_test_assertions': [42],
      'flutter_3500_framework_directional_focus_history_reset': [43],
      'flutter_3500_framework_selectable_region_sample_super_parameters': [44],
      'flutter_3500_framework_experimental_window_manager_and_controller_names':
          [45, 47],
      'flutter_3500_framework_impeller_gles_io_context_program_setup': [46],
      'flutter_3500_framework_repository_git_worktree_rebase_guide': [48],
      'flutter_3500_framework_vector_math_dependency_rolls': [49, 61],
      'flutter_3500_framework_repository_macos_arm_golden_shards': [50],
      'flutter_3500_framework_repository_scrollable_semantics_test_isolation': [
        51,
      ],
      'flutter_3500_framework_repository_two_dimensional_test_super_parameter':
          [52],
      'flutter_3500_framework_repository_driver_extension_test_shuffle': [53],
      'flutter_3500_framework_tree_sliver_first_node_animation_clipping': [54],
      'flutter_3500_framework_custom_scroll_view_sliver_use_case_docs': [55],
      'flutter_3500_framework_web_selectable_region_context_menu_lifecycle': [
        56,
      ],
      'flutter_3500_framework_decoration_hit_test_and_physical_shadow_work': [
        57,
      ],
      'flutter_3500_framework_inspector_generalized_widget_creation_location': [
        58,
      ],
      'flutter_3500_framework_nested_scroll_view_sample_desktop_scrollbars': [
        59,
      ],
      'flutter_3500_framework_repository_flutter_test_cross_imports': [60],
      'flutter_3500_framework_proxy_box_absent_dry_baseline': [62],
      'flutter_3500_framework_shape_border_hit_test_fast_paths': [63],
      'flutter_3500_framework_repository_layers_example_material_ui': [64],
      'flutter_3500_framework_text_selection_handle_direction': [65],
      'flutter_3500_framework_media_query_reduce_motion': [66],
      'flutter_3500_framework_web_semantics_grouped_autofill': [67],
      'flutter_3500_framework_ios_metal_renderer_selection_cleanup': [68, 80],
      'flutter_3500_framework_icon_tree_shaker_record_use': [69],
      'flutter_3500_framework_windows_impeller_text_gamma': [70],
      'flutter_3500_framework_windows_experimental_window_destroy_notification':
          [71],
      'flutter_3500_framework_widgets_localizations_spanish_spain': [72],
      'flutter_3500_framework_render_proxy_box_default_optional_baseline': [73],
      'flutter_3500_framework_repository_widgets_api_sample_locations': [74],
      'flutter_3500_framework_skwasm_thread_local_glyph_caches': [75],
      'flutter_3500_framework_repository_framework_documentation_and_comment_cleanup':
          [76, 77, 81],
      'flutter_3500_framework_focus_order_dot_shorthand': [78],
      'flutter_3500_framework_android_embedding_numeric_password': [79],
      'flutter_3500_framework_web_selectable_region_scope_on_menu_changes': [
        82,
      ],
      'flutter_3500_framework_debug_semantics_tree_service_extension': [83],
      'flutter_3500_framework_hero_geometry_during_navigator_resize': [84],
      'flutter_3500_framework_repository_engine_and_widget_test_maintenance': [
        85,
        87,
        88,
      ],
      'flutter_3500_framework_repository_tool_redirect_documentation': [86],
      'flutter_3500_framework_navigator_pop_until_with_result': [89],
      'flutter_3500_framework_web_ios_caret_drag_keyboard': [90, 93],
      'flutter_3500_framework_repository_windows_text_shadow_benchmark': [
        91,
        97,
      ],
      'flutter_3500_framework_translucent_hit_test_event_order_documentation': [
        92,
      ],
      'flutter_3500_framework_android_process_text_background_queue': [94],
      'flutter_3500_framework_repository_accessibility_assessment_batch': [95],
      'flutter_3500_framework_debug_accessibility_inspector_service_response_maps':
          [96],
      'flutter_3500_framework_raw_tooltip_animation_style_updates': [98],
      'flutter_3500_framework_impeller_text_shadow_content_cache': [99],
      'flutter_3500_framework_toggleable_radial_reaction_duration': [100],
      'flutter_3500_framework_repository_analyzer_plugin_reland': [101],
      'flutter_3500_framework_repository_analyzer_plugin_internal_import_rules':
          [102],
      'flutter_3500_framework_repository_analyzer_plugin_test_rules': [103],
      'flutter_3500_framework_flutter_test_widgets_app_initial_routes': [104],
      'flutter_3500_framework_repository_ios_ui_driver_simulator_jobs': [105],
      'flutter_3500_framework_repository_analyzer_plugin_golden_test_tags': [
        106,
      ],
      'flutter_3500_framework_box_constraints_overshoot_normalization': [107],
      'flutter_3500_framework_license_entry_crlf_paragraphs': [108],
      'flutter_3500_framework_repository_analyzer_plugin_link_syntax': [109],
      'flutter_3500_framework_repository_analyzer_legacy_private_lints_cleanup':
          [110],
      'flutter_3500_framework_widget_of_the_week_api_videos': [111],
      'flutter_3500_framework_text_input_type_numeric_password': [112],
      'flutter_3500_framework_dirty_view_rendering_revert': [113, 114],
      'flutter_3500_framework_unused_html_canvas_element_declaration': [115],
      'flutter_3500_framework_resize_image_logical_cache_size': [116],
      'flutter_3500_framework_box_shadow_paint_cache_revert': [117, 119],
      'flutter_3500_framework_linux_popup_tooltip_initial_placement_revert': [
        118,
        134,
      ],
      'flutter_3500_framework_fuchsia_touch_source_migration_revert': [
        120,
        132,
      ],
      'flutter_3500_framework_repository_design_package_triage_docs': [121],
      'flutter_3500_framework_actions_handler_typed_lookup': [122],
      'flutter_3500_framework_sliver_clip_widgets': [123],
      'flutter_3500_framework_service_extension_response_fields': [124],
      'flutter_3500_framework_web_decoration_image_lerp_test_history': [
        125,
        129,
      ],
      'flutter_3500_framework_sliver_fill_remaining_overscroll_extent': [126],
      'flutter_3500_framework_json_message_codec_utf8': [127],
      'flutter_3500_framework_android_platform_view_first_layout': [128],
      'flutter_3500_framework_text_editing_controller_formatter_documentation':
          [130],
      'flutter_3500_framework_impeller_cached_single_glyph_shadow_position': [
        131,
      ],
      'flutter_3500_framework_widgets_error_message_design_references': [133],
      'flutter_3500_framework_repository_text_style_paint_test_cleanup': [135],
      'flutter_3500_framework_app_exit_removed_observers': [136],
      'flutter_3500_framework_backdrop_filter_group_blur_documentation': [137],
      'flutter_3500_framework_cupertino_private_generic_constructor_cleanup': [
        138,
      ],
      'flutter_3500_framework_synchronous_future_completion_refactor': [139],
      'flutter_3500_framework_const_enum_comparisons_in_assertions': [140],
      'flutter_3500_framework_hsv_hsl_shortest_hue_interpolation': [141],
      'flutter_3500_framework_paint_image_center_slice_rounding': [142],
      'flutter_3500_framework_android_embedding_input_type_three_argument_removal':
          [143],
      'flutter_3500_framework_experimental_linux_window_missing_title': [144],
      'flutter_3500_framework_navigator_named_route_completion_type': [145],
      'flutter_3500_framework_repository_pinned_header_show_on_screen_test': [
        146,
      ],
      'flutter_3500_framework_repository_agp9_test_fixture_revert_and_reland': [
        147,
        152,
      ],
      'flutter_3500_framework_android_hcpp_channel_default': [148],
      'flutter_3500_framework_macos_text_input_out_of_bounds_ranges': [149],
      'flutter_3500_framework_scroll_physics_should_update': [150],
      'flutter_3500_framework_form_field_state_wrapper_hooks': [151],
      'flutter_3500_framework_live_widget_test_frame_pointer_zone': [153],
      'flutter_3500_framework_repository_ios_simulator_driver_jobs_second_batch':
          [154],
      'flutter_3500_framework_experimental_linux_window_controller_mixins': [
        155,
      ],
      'flutter_3500_framework_viewport_pinned_sliver_reveal_offset': [156],
      'flutter_3500_framework_absorb_pointer_ignore_pointer_hit_testing_sample':
          [157],
      'flutter_3500_framework_foundation_listen_package_dependency': [158],
      'flutter_3500_framework_windows_cmake_warning_suppression': [159],
      'flutter_3500_framework_repository_tap_region_navigation_test_coordinates':
          [160],
      'flutter_3500_framework_pointer_ignoring_semantics_parameter_removal': [
        161,
      ],
      'flutter_3500_framework_render_semantics_geometry_and_focus_blocking': [
        162,
      ],
      'flutter_3500_framework_repository_test_semantics_matchers': [163],
      'flutter_3500_framework_raw_scrollbar_mouse_cursor': [164],
      'flutter_3500_framework_fade_in_image_overlay_transition': [165],
      'flutter_3500_framework_decoration_image_placeholder': [166],
      'flutter_3500_framework_repository_analyzer_plugin_compilation': [167],
      'flutter_3500_framework_web_voiceover_child_focus_direction': [168],
      'flutter_3500_framework_paged_view_selection_edge_scrolling': [169],
      'flutter_3500_framework_nested_scroll_view_fling_extent': [170],
      'flutter_3500_framework_focusable_action_detector_skip_traversal': [171],
      'flutter_3500_framework_merge_semantics_sibling_node_updates': [172],
      'flutter_3500_framework_text_input_surrogate_pair_deletion': [173],
      'flutter_3500_framework_blocked_semantics_geometry_updates': [174],
      'flutter_3500_framework_ios_hardware_keyboard_dead_key_composition': [
        175,
      ],
      'flutter_3500_framework_list_view_separated_item_extent_builder': [176],
      'flutter_3500_framework_flutter_test_precache_image': [177],
      'flutter_3500_framework_web_local_golden_tests': [178],
      'flutter_3500_framework_flutter_logo_enum_comparisons': [179],
      'flutter_3500_framework_cupertino_segmented_control_super_parameters': [
        180,
      ],
      'flutter_3500_framework_experimental_macos_window_content_sizing': [181],
      'flutter_3500_framework_repository_zero_area_layout_widget_tests': [182],
      'flutter_3500_framework_experimental_linux_window_rendering_and_drag': [
        183,
      ],
      'flutter_3500_framework_pointer_event_device_kind_comparisons': [184],
      'flutter_3500_framework_web_ios_semantics_input_font_size': [185],
      'flutter_3500_framework_sdk_pub_dependency_roll': [186],
      'flutter_3500_framework_text_input_editing_delta_reexport': [187],
      'flutter_3500_framework_accessibility_evaluations_feature_flag_removal': [
        188,
      ],
      'flutter_3500_framework_repository_dart_313_constructor_style': [189],
      'flutter_3500_framework_repository_unawaited_futures_ignore_cleanup': [
        190,
      ],
      'flutter_3500_framework_engine_clang_revision_roll': [191],
      'flutter_3500_framework_repository_design_documents_rfc_process': [192],
      'flutter_3500_framework_android_platform_view_unbuffered_motion_dispatch':
          [193],
      'flutter_3500_framework_bouncing_scroll_physics_stationary_overscroll_spring':
          [194],
      'flutter_3500_framework_ios_engine_native_translate_support': [195],
      'flutter_3500_framework_reorderable_drag_start_listener_enabled_documentation':
          [196],
      'flutter_3500_framework_widgets_app_router_focus_scope': [197],
      'flutter_3500_framework_web_ios_caret_drag_keyboard_reland': [198],
      'flutter_3500_framework_framework_doc_import_directives': [199],
      'flutter_3500_framework_experimental_win32_window_position_callback_allocation':
          [200],
      'flutter_3500_framework_repository_lazy_debug_fields_analyzer_rule': [
        201,
      ],
      'flutter_3500_framework_repository_router_semantics_test_overlay_disposal':
          [202],
      'flutter_3500_framework_repository_agp9_add_to_app_fixture_reland': [203],
      'flutter_3500_framework_media_query_lookup_and_padding_documentation': [
        204,
      ],
      'flutter_3500_framework_framework_and_tooling_pub_dependency_roll': [205],
      'flutter_3500_framework_experimental_linux_gtk_type_documentation_cleanup':
          [206],
      'flutter_3500_framework_raw_tooltip_escape_dismissal_reland': [
        207,
        208,
        212,
      ],
      'flutter_3500_framework_web_content_hash_original_asset_key_resolution': [
        210,
      ],
      'flutter_3500_framework_framework_api_doc_reference_fixes': [211],
      'flutter_3500_framework_painting_and_widget_doc_reference_fixes': [213],
      'flutter_3500_framework_repository_web_snapshot_widget_tests': [214],
      'flutter_3500_framework_slider_semantics_role_reland': [215, 221, 235],
      'flutter_3500_framework_experimental_win32_popup_message_routing': [216],
      'flutter_3500_framework_repository_web_painting_font_filter_tests': [217],
      'flutter_3500_framework_dirty_view_rendering_reland_revert': [218, 245],
      'flutter_3500_framework_repository_web_proxy_box_editable_text_tests': [
        219,
      ],
      'flutter_3500_framework_flutter_test_completer_null_cleanup': [220],
      'flutter_3500_framework_repository_dartdoc_example_directives': [222],
      'flutter_3500_framework_repository_web_text_opacity_tests': [223],
      'flutter_3500_framework_repository_material_drawer_test_location': [224],
      'flutter_3500_framework_repository_hit_test_matrix_multiplication': [225],
      'flutter_3500_framework_repository_widgets_scrollbar_test_imports': [226],
      'flutter_3500_framework_repository_zero_area_viewport_and_widget_tests': [
        227,
      ],
      'flutter_3500_framework_selection_handle_drag_caret_autoscroll': [228],
      'flutter_3500_framework_text_selection_documentation_typo': [229],
      'flutter_3500_framework_repository_unawaited_future_call_cleanup': [230],
      'flutter_3500_framework_text_painter_offset_line_metrics_cache': [231],
      'flutter_3500_framework_web_scrollable_menu_and_named_route_roles': [232],
      'flutter_3500_framework_native_asset_hook_cmake_comments': [233],
      'flutter_3500_framework_repository_standard_test_apps_android_agp': [234],
      'flutter_3500_framework_flutter_test_teardown_invariants_revert': [
        236,
        238,
      ],
      'flutter_3500_framework_rendering_driver_and_goldens_doc_references': [
        237,
      ],
      'flutter_3500_framework_repository_explicit_pattern_variable_types': [
        239,
      ],
      'flutter_3500_framework_repository_web_framework_test_coverage': [
        240,
        241,
        257,
      ],
      'flutter_3500_framework_repository_widgets_and_fixture_documentation_references':
          [242, 243],
      'flutter_3500_framework_repository_navigator_widget_layer_test_helpers': [
        244,
      ],
      'flutter_3500_framework_repository_unawaited_futures_lint': [246],
      'flutter_3500_framework_integration_test_androidx_test_dependency_pins': [
        247,
      ],
      'flutter_3500_framework_repository_gen_defaults_test_randomization': [
        248,
      ],
      'flutter_3500_framework_form_field_supporting_text_documentation': [249],
      'flutter_3500_framework_flutter_logo_painter_alpha_values': [250],
      'flutter_3500_framework_android_platform_view_gesture_id_null_aware_entries':
          [251],
      'flutter_3500_framework_web_soft_wrap_line_boundary_affinity': [252],
      'flutter_3500_framework_android_embedded_view_multitouch_pointer_order': [
        253,
      ],
      'flutter_3500_framework_explicit_sibling_semantics_geometry_on_resize': [
        254,
      ],
      'flutter_3500_framework_inherited_model_and_render_object_element_updates':
          [255],
      'flutter_3500_framework_repository_web_wimp_missing_glyph_test': [256],
      'flutter_3500_framework_web_semantics_dom_focus_and_accessibility_blocking':
          [258],
      'flutter_3500_framework_android_enable_suggestions_keyboard_language_documentation':
          [259],
      'flutter_3500_framework_symmetric_border_side_documentation': [260],
      'flutter_3500_framework_windows_text_input_composing_range_extent': [261],
      'flutter_3500_framework_repository_fuchsia_input_test_sysmem_headers': [
        262,
      ],
      'flutter_3500_framework_repository_cupertino_refresh_completer_cleanup': [
        263,
      ],
      'flutter_3500_framework_flutter_test_teardown_invariants_reland': [264],
      'flutter_3500_framework_repository_ci_java_25': [265],
      'flutter_3500_framework_semantics_sibling_conflict_rebuild': [266],
      'flutter_3500_framework_repository_safari_wasm_ci': [267],
      'flutter_3500_framework_repository_no_shuffle_tag_removal_history': [268],
      'flutter_3500_framework_flutter_test_post_test_engine_state_reset': [269],
      'flutter_3500_framework_multiframe_image_listener_restart': [270],
      'flutter_3500_framework_web_autofill_form_config_updates': [271],
      'flutter_3500_framework_repository_ai_contribution_policy_documentation':
          [272],
      'flutter_3500_framework_ios_text_focus_native_responder_restore': [273],
      'flutter_3500_framework_editable_text_multiline_selection_width': [274],
      'flutter_3500_framework_debug_accessibility_issues_and_semantics_tree': [
        275,
      ],
      'flutter_3500_framework_repository_web_ui_typo_cleanup': [276],
      'flutter_3500_framework_experimental_win32_satellite_windows': [277],
      'flutter_3500_framework_scroll_physics_constructor_dot_shorthands': [278],
      'flutter_3500_framework_experimental_desktop_windowing_view_lookup_binding':
          [279],
      'flutter_3500_framework_overlay_portal_shrink_wrapped_overlay_constraints':
          [280],
      'flutter_3500_framework_gradient_and_modal_barrier_alpha_values': [281],
      'flutter_3500_framework_repository_object_runtime_type_parameter_assignment_cleanup':
          [282],
      'flutter_3500_framework_web_semantics_dom_text_label_hit_testing': [283],
      'flutter_3500_framework_repository_macos_text_input_view_test_fixture': [
        284,
      ],
      'flutter_3500_framework_repository_ios_skia_benchmark_cleanup': [285],
      'flutter_3500_material_design_package_fix_data': [289],
      'flutter_3500_material_api_documentation_maintenance': [290, 300],
      'flutter_3500_material_private_constructor_parameters': [291, 293],
      'flutter_3500_material_legacy_defaults_ci_checks': [292],
      'flutter_3500_material_test_shuffle_history': [294, 295, 296, 304],
      'flutter_3500_material_constructor_super_parameters': [297],
      'flutter_3500_material_repository_dart_313_formatting': [298],
      'flutter_3500_material_decoupled_localization_deprecation': [299],
      'flutter_3500_material_accessibility_assessment_app_move': [301],
      'flutter_3500_material_extensible_context_menu': [305],
      'flutter_3500_ios_swift_build_wrapper': [309],
      'flutter_3500_ios_test_maintenance': [
        310,
        311,
        315,
        316,
        328,
        329,
        332,
        334,
        336,
        337,
        338,
        341,
      ],
      'flutter_3500_ios_tool_device_cpu_arch': [312, 322, 327],
      'flutter_3500_ios_keyboard_and_display_link_internals': [
        313,
        314,
        319,
        320,
        321,
        323,
        325,
      ],
      'flutter_3500_ios_accessibility_handler_lifetime': [317],
      'flutter_3500_ios_obsolete_renderer_internals': [318, 343],
      'flutter_3500_ios_obsolete_threading_plumbing': [324, 344],
      'flutter_3500_ios_workspace_optional_build': [326],
      'flutter_3500_ios_merged_thread_flag_validation': [330],
      'flutter_3500_ios_engine_shell_teardown_race': [331],
      'flutter_3500_ios_target_platform_architecture_split_revert': [333, 335],
      'flutter_3500_ios_device_screenshot_xcode27': [339],
      'flutter_3500_ios_nonrectangular_platform_view_revert': [340],
      'flutter_3500_ios_darwin_logger_thread_safety': [342, 349],
      'flutter_3500_ios_platform_view_test_context_reland': [345, 346, 348],
      'flutter_3500_ios_device_support_symbol_preparation': [347],
      'flutter_3500_ios_metal_unavailable_startup': [350],
      'flutter_3500_ios_internal_swift_symbol_visibility': [351],
      'flutter_3500_ios_syslog_os_log_revert': [352, 353],
      'flutter_3500_ios_unit_test_host_and_coverage': [
        354,
        355,
        360,
        371,
        372,
        375,
      ],
      'flutter_3500_ios_merged_thread_topology_cleanup': [356],
      'flutter_3500_ios_platform_view_background_guard': [357],
      'flutter_3500_ios_xcode_workspace_clean_opt_in': [358, 361, 364],
      'flutter_3500_ios_embedder_api_flag_documentation': [359],
      'flutter_3500_ios_unhandled_universal_links': [362],
      'flutter_3500_ios_swift_package_resolution_and_cache': [363, 365],
      'flutter_3500_ios_device_support_and_lldb_diagnostics': [366, 374],
      'flutter_3500_ios_engine_initial_gpu_availability': [367],
      'flutter_3500_ios_device_test_and_benchmark_maintenance': [
        368,
        389,
        391,
        394,
      ],
      'flutter_3500_ios_tool_context_refactors': [369, 379, 387],
      'flutter_3500_ios_engine_gpu_property_deprecation': [370],
      'flutter_3500_ios_missing_xcode_diagnostics': [373],
      'flutter_3500_ios_touch_latency_vsync_pipeline': [376, 395],
      'flutter_3500_ios_swiftpm_disable_warning': [377],
      'flutter_3500_ios_engine_main_thread': [378],
      'flutter_3500_ios_platform_view_type_validation': [380],
      'flutter_3500_ios_devicectl_existing_process': [381],
      'flutter_3500_ios_platform_view_factory_registry': [382],
      'flutter_3500_ios_shell_first_frame_callback': [383],
      'flutter_3500_ios_semantics_parent_and_bounds': [384, 385],
      'flutter_3500_ios_swiftpm_diagnostic_analytics': [386],
      'flutter_3500_ios_engine_repeat_run_result': [388],
      'flutter_3500_ios_engine_shell_setup_refactor': [390],
      'flutter_3500_ios_accessibility_bridge_reattachment': [392],
      'flutter_3500_ios_swiftpm_flavor_diagnostics': [393],
      'flutter_3500_ios_attach_mdns_socket_errors': [396],
      'flutter_3500_ios_foreground_rendering_resume': [397],
      'flutter_3500_ios_foldable_display_size': [398],
      'flutter_3500_android_gradle_validation': [402, 440, 451, 453],
      'flutter_3500_android_test_maintenance': [
        403,
        405,
        406,
        412,
        425,
        426,
        436,
        441,
      ],
      'flutter_3500_android_api37_flutter_library_loader': [404],
      'flutter_3500_android_ndk_build_configuration': [407],
      'flutter_3500_android_engine_gradle_dependencies': [408, 434],
      'flutter_3500_android_hcpp_rendering_fixes': [409, 411, 431, 448],
      'flutter_3500_android_hcpp_build_switch': [410],
      'flutter_3500_android_accessibility_runtime_guards': [413, 430],
      'flutter_3500_android_deferred_library_search_order': [414],
      'flutter_3500_android_gradle_internal_maintenance': [415, 420],
      'flutter_3500_android_detached_view_frame_guards': [417, 427],
      'flutter_3500_android_embedding_flag_fixes': [418, 445],
      'flutter_3500_android_platform_view_edge_clipping': [419],
      'flutter_3500_android_gradle_public_dsl': [421, 424, 428],
      'flutter_3500_android_app_links_application_id': [423],
      'flutter_3500_android_builtin_kotlin_validation': [429],
      'flutter_3500_android_external_texture_registration': [432],
      'flutter_3500_android_template_gradle_version': [433],
      'flutter_3500_android_gradle_assets_and_apk_outputs': [437, 447],
      'flutter_3500_android_sdk37_defaults_scope': [438, 443, 444],
      'flutter_3500_android_vulkan_driver_guard': [446],
      'flutter_3500_android_gradle_add_to_app_variant_api': [449, 452],
      'flutter_3500_android_display_list_antialias': [450],
      'flutter_3500_windows_embedder_test_maintenance': [457, 463, 467, 477],
      'flutter_3500_windows_clipboard_null_character': [458],
      'flutter_3500_windows_pointer_capture': [459, 460],
      'flutter_3500_windows_multisample_rendering': [461, 475],
      'flutter_3500_windows_accessibility_enabled_state': [462],
      'flutter_3500_desktop_flutter_gpu_setting': [464],
      'flutter_3500_desktop_doctor_extension_diagnostics': [465],
      'flutter_3500_windows_opengl_es3_context': [466],
      'flutter_3500_windows_popup_position_crash': [468],
      'flutter_3500_windows_archive_extraction_revert': [469, 471],
      'flutter_3500_windows_opengl_es2_backing_store': [470],
      'flutter_3500_windows_platform_timer_and_tasks': [472, 476],
      'flutter_3500_windows_multiwindow_view_lifecycle': [473],
      'flutter_3500_windows_multiwindow_hot_restart': [474],
      'flutter_3500_linux_internal_renderer_ownership': [481, 486],
      'flutter_3500_linux_window_geometry_signal': [482, 490],
      'flutter_3500_linux_optional_opengl_capabilities': [483, 496],
      'flutter_3500_linux_input_lifecycle': [484, 495],
      'flutter_3500_linux_accessibility_heading_text': [485],
      'flutter_3500_linux_multisample_rendering': [487],
      'flutter_3500_linux_wayland_subsurface_renderer': [488],
      'flutter_3500_linux_subsurface_rendering_fixes': [489, 497, 499],
      'flutter_3500_linux_opengl_frame_contexts': [491, 492, 493, 494],
      'flutter_3500_linux_view_rendering_lifecycle': [498, 500, 501],
      'flutter_3500_linux_flutter_tool_global_refactor': [502],
      'flutter_3500_web_canvas_layout': [506, 508, 532],
      'flutter_3500_web_chrome_test_and_launcher': [507, 526, 528],
      'flutter_3500_web_draw_atlas_filter_quality': [509],
      'flutter_3500_web_cjk_font_fallback': [510],
      'flutter_3500_web_wasm_deferred_loading': [511, 514],
      'flutter_3500_web_pointer_and_scroll_input': [512, 527, 546],
      'flutter_3500_web_render_resource_lifetimes': [513, 533, 543, 552],
      'flutter_3500_web_impeller_shader_filter_quality': [515],
      'flutter_3500_web_repository_maintenance': [516, 531, 545, 550, 556, 560],
      'flutter_3500_web_shared_rendering_frontend': [
        517,
        522,
        523,
        525,
        529,
        534,
        538,
      ],
      'flutter_3500_web_dart2wasm_browser_selection': [518, 551, 555, 559],
      'flutter_3500_web_frame_rendering_lifecycle': [519, 521, 570],
      'flutter_3500_web_wasm_dry_run_package_version': [520],
      'flutter_3500_web_wimp_multithreading_history': [524, 535, 536, 537, 541],
      'flutter_3500_web_paragraph_layout_and_rasterization': [
        530,
        539,
        544,
        557,
        568,
      ],
      'flutter_3500_web_accessibility_semantics_and_focus': [
        540,
        549,
        564,
        569,
      ],
      'flutter_3500_web_felt_local_goldens': [542],
      'flutter_3500_web_interim_dart_sdk_roll': [547],
      'flutter_3500_web_browser_locale_fallback': [548],
      'flutter_3500_web_wasm_cross_origin_storage': [553, 567],
      'flutter_3500_web_firefox_ci_coverage': [554, 558, 562],
      'flutter_3500_web_tool_posix_spawn_paths': [561],
      'flutter_3500_web_browser_history_percent_encoding': [563],
      'flutter_3500_web_impeller_render_target_cache': [565],
      'flutter_3500_web_ios_toolbar_view_resize': [566],
      'flutter_3500_tooling_wasm_web_hot_restart': [574],
      'flutter_3500_tooling_windows_native_assets_visual_studio': [575],
      'flutter_3500_tooling_adb_device_listing_parser': [576],
      'flutter_3500_tooling_repository_test_maintenance': [577, 581, 586, 589],
      'flutter_3500_tooling_web_experimental_hot_reload_flag_removal': [578],
      'flutter_3500_tooling_plugin_example_template_formatting': [579],
      'flutter_3500_tooling_flutter_tool_pub_dependency_rolls': [580, 582, 585],
      'flutter_3500_tooling_flutter_test_wasm_caching': [583],
      'flutter_3500_tooling_xcode_generated_settings_validation': [584],
      'flutter_3500_tooling_startup_vm_service_log_capture': [587],
      'flutter_3500_tooling_macos_android_studio_spotlight_timeout': [588, 595],
      'flutter_3500_tooling_repository_upgrade_suite_setup': [590, 594],
      'flutter_3500_tooling_devtools_shared_tool_dependency': [591],
      'flutter_3500_tooling_web_plugin_registrant_invalidation': [592],
      'flutter_3500_tooling_androidx_gradle_property_parsing': [593],
      'flutter_3500_tooling_repository_ci_dependencies': [596, 597, 604, 610],
      'flutter_3500_tooling_canvaskit_test_content_length': [598],
      'flutter_3500_tooling_adb_device_list_connection_state': [599],
      'flutter_3500_tooling_macos_impeller_option_analytics': [600],
      'flutter_3500_tooling_java_gradle_failure_diagnostic': [601],
      'flutter_3500_tooling_widget_preview_preferences_filesystem': [602],
      'flutter_3500_tooling_azure_metadata_startup_resilience': [603],
      'flutter_3500_tooling_wasm_legacy_js_interop_diagnostics': [605],
      'flutter_3500_tooling_web_record_use_flag_reland': [606, 608, 609],
      'flutter_3500_tooling_windows_locked_files_during_clean': [607],
      'flutter_3500_tooling_pub_workspace_platform_tooling_scope': [611],
      'flutter_3500_tooling_windows_impellerc_policy_diagnostics': [612],
      'flutter_3500_tooling_native_assets_cleanup_disappearing_file': [613],
      'flutter_3500_tooling_dap_devtools_error_deep_links': [614],
      'flutter_3500_tooling_utf8_literal_replacement_character': [615],
      'flutter_3500_tooling_test_repeated_boolean_tags': [616],
      'flutter_3500_tooling_desktop_integration_log_lifetime': [617],
      'flutter_3500_tooling_windows_impellerc_unicode_paths': [618],
      'flutter_3500_tooling_wasm_chrome_test_launch_options': [619],
      'flutter_3500_tooling_dependency_license_and_plugin_metadata_validation':
          [620, 621],
      'flutter_3500_tooling_main_wasm_test_content_length': [622],
      'flutter_3500_tooling_precache_host_arch_selection': [623],
      'flutter_3500_tooling_web_define_run_mode_forwarding': [624],
      'flutter_3500_tooling_nested_workspace_member_hot_reload': [625],
      'flutter_3500_tooling_parallel_xcode_swift_package_generation': [626],
      'flutter_3500_tooling_cocoapods_dependency_deployment_inheritance': [627],
      'flutter_3500_tooling_dart_define_file_bom_decoding': [628],
      'flutter_3500_tooling_debug_multiline_expression_protocol': [629],
      'flutter_3500_tooling_windows_native_assets_dart_executable': [630],
      'flutter_3500_tooling_linux_template_window_decoration': [631],
      'flutter_3500_tooling_daemon_platform_fields_history': [632],
      'flutter_3500_tooling_desktop_build_version_metadata': [633],
      'flutter_3500_tooling_repository_pub_dependency_roll_190838': [634],
      'flutter_3500_tooling_pub_workspace_resolution_refresh': [635],
      'flutter_3500_tooling_experimental_faster_testing_package_base_uri': [
        636,
      ],
      'flutter_3500_tooling_repository_tool_workspace_and_containers': [
        637,
        641,
        647,
      ],
      'flutter_3500_tooling_repository_test_and_ci_maintenance': [
        638,
        649,
        652,
      ],
      'flutter_3500_tooling_unused_standard_icon_fonts': [639],
      'flutter_3500_tooling_widget_preview_discovery_retries': [640],
      'flutter_3500_tooling_analyze_workspace_completion': [642],
      'flutter_3500_tooling_test_configuration_presets': [643],
      'flutter_3500_tooling_debug_adapter_library_imports': [644],
      'flutter_3500_tooling_web_test_host_play_element': [645],
      'flutter_3500_tooling_xcode_preaction_swift_environment': [646],
      'flutter_3500_tooling_debug_adapter_early_process_exit': [648],
      'flutter_3500_tooling_snapshotter_internal_simulator_flag': [650],
      'flutter_3500_tooling_plugin_registrant_input_validation': [651],
      'flutter_3500_tooling_create_repository_sample_paths': [653],
      'flutter_3500_tooling_bot_detection_runtime_precedence': [654],
      'flutter_3500_tooling_release_impeller_selection_warning': [655],
      'flutter_3500_tooling_analysis_options_inherited_and_existing_exclusions':
          [656, 667],
      'flutter_3500_tooling_wasm_dry_run_result_refactor': [657],
      'flutter_3500_tooling_obsolete_xcode_version_checks': [658],
      'flutter_3500_tooling_extension_protocol_isolate_infrastructure': [659],
      'flutter_3500_tooling_swift_package_fixture_and_test_preset_coverage': [
        660,
        662,
      ],
      'flutter_3500_tooling_darwin_native_asset_framework_install_names': [661],
      'flutter_3500_tooling_custom_device_ping_timeout': [663],
      'flutter_3500_tooling_devtools_chrome_launch_failure': [664],
      'flutter_3500_tooling_doctor_help_global_option_order': [665],
      'flutter_3500_tooling_debug_service_startup_errors': [666, 670],
      'flutter_3500_tooling_driver_test_host_import_validation': [668],
      'flutter_3500_tooling_gen_l10n_regional_script_inheritance': [669],
      'flutter_3500_tooling_record_use_recordings_merge_refactor': [671],
      'flutter_3500_tooling_windows_hot_reload_timestamp_precision': [672],
      'flutter_3500_tooling_darwin_writable_framework_output_copies': [673],
      'flutter_3500_tooling_plugin_yaml_runtime_validation': [674],
      'flutter_3500_tooling_lsp_utf8_message_content_length': [675],
      'flutter_3500_tooling_package_directory_asset_wildcards': [676],
      'flutter_3500_tooling_shared_native_asset_hook_outputs': [677],
      'flutter_3500_tooling_symbolize_stream_error_handling': [678],
      'flutter_3500_tooling_windows_depfile_unc_paths': [679],
      'flutter_3500_tooling_help_comment_wrap_column': [680],
      'flutter_3500_tooling_ios_add_to_app_swiftpm_cocoapods_artifacts': [681],
      'flutter_3500_tooling_run_build_flag_deprecation': [682],
      'flutter_3500_tooling_widget_preview_scroll_state': [683],
      'flutter_3500_tooling_cli_option_descriptors_and_service_discovery': [
        684,
        686,
      ],
      'flutter_3500_tooling_analysis_options_flow_excludes_migration': [685],
      'flutter_3500_tooling_web_debug_source_resolution_scope': [687],
      'flutter_3500_tooling_test_regex_regression_coverage': [688],
      'flutter_3500_tooling_explicit_sdk_channel_force_switch': [689],
      'flutter_3500_tooling_native_asset_tool_dependencies': [690],
      'flutter_3500_tooling_widget_preview_pub_workspace_root': [691],
      'flutter_3500_tooling_logger_command_name_detection': [692],
      'flutter_3500_tooling_missing_cached_artifact_version': [693],
      'flutter_3500_tooling_broken_standard_stream_logging': [694],
      'flutter_3500_tooling_texture_example_material_ui': [695],
      'flutter_3500_tooling_windows_engine_utf8_paths': [696],
      'flutter_3500_tooling_retired_const_finder_artifact': [697],
      'flutter_3500_tooling_widget_preview_symlink_resolution': [698],
      'flutter_3500_tooling_build_info_option_descriptors': [699],
      'flutter_3500_tooling_experimental_extension_configuration': [700],
      'flutter_3500_tooling_windows_ci_reland_and_workspace_paths': [
        701,
        702,
        724,
      ],
      'flutter_3500_tooling_android_adb_log_filtering': [703],
      'flutter_3500_tooling_clean_config_symbolize_dependency_injection': [
        704,
        708,
        711,
      ],
      'flutter_3500_tooling_repository_pub_dependency_roll_191851': [705],
      'flutter_3500_tooling_native_asset_link_test_coverage': [706],
      'flutter_3500_tooling_configured_project_build_directory': [707],
      'flutter_3500_tooling_windows_application_control_diagnostic': [709],
      'flutter_3500_tooling_overall_experience_test_shuffling': [710],
      'flutter_3500_tooling_web_server_initial_compilation_readiness': [712],
      'flutter_3500_tooling_android_sdk_license_status_fallback': [713],
      'flutter_3500_tooling_desktop_plugin_symlink_repair': [714],
      'flutter_3500_tooling_extension_project_templates': [715],
      'flutter_3500_tooling_widget_preview_lsp_reload_timing': [716],
      'flutter_3500_tooling_command_dependency_injection_migrations': [
        717,
        719,
        720,
        721,
        725,
        726,
        727,
        729,
        732,
        733,
        734,
      ],
      'flutter_3500_tooling_analyze_plugin_switch': [718],
      'flutter_3500_tooling_typed_enum_and_defaulted_option_descriptors': [722],
      'flutter_3500_tooling_debug_adapter_early_exit_error_handling': [723],
      'flutter_3500_tooling_test_stream_invalid_json': [728],
      'flutter_3500_tooling_web_debug_loader_safe_removal': [730],
      'flutter_3500_tooling_local_engine_build_artifacts': [731],
      'flutter_3500_tooling_version_freshness_test_separation': [735],
      'flutter_3500_tooling_debugging_option_descriptors': [736],
      'flutter_3500_tooling_async_package_config_read': [737],
      'flutter_3500_tooling_widget_preview_lsp_importable_libraries': [738],
      'flutter_3500_tooling_daemon_and_debug_adapter_dependency_injection': [
        739,
      ],
      'flutter_3500_tooling_apple_build_command_dependency_injection': [
        740,
        752,
      ],
      'flutter_3500_tooling_read_only_filesystem_diagnostics': [741],
      'flutter_3500_tooling_precache_download_progress_totals': [742],
      'flutter_3500_tooling_web_debug_loading_indicator_timing': [743],
      'flutter_3500_tooling_ios_native_asset_framework_minimum': [744],
      'flutter_3500_tooling_create_platform_migration_metadata': [745],
      'flutter_3500_tooling_integer_port_option_descriptors': [746],
      'flutter_3500_tooling_gen_l10n_placeholder_type_validation': [747],
      'flutter_3500_tooling_web_content_hash_entrypoints_and_assets': [
        748,
        755,
        773,
      ],
      'flutter_3500_tooling_analysis_server_rpc_message_routing': [749],
      'flutter_3500_tooling_web_wasm_run_build_cache_and_missing_assets': [750],
      'flutter_3500_tooling_sdk_and_pub_command_dependency_injection': [
        751,
        753,
      ],
      'flutter_3500_tooling_android_manifest_launcher_activity_alias': [754],
      'flutter_3500_tooling_web_wasm_legacy_import_removal_warning': [756],
      'flutter_3500_tooling_android_typed_build_cli_options': [757],
      'flutter_3500_tooling_fragment_shader_sampler_return_warning': [758],
      'flutter_3500_tooling_interactive_device_selection_flag_hint': [759],
      'flutter_3500_tooling_daemon_restart_waits_for_initial_compile': [760],
      'flutter_3500_tooling_repository_record_use_and_data_asset_test_sdk_constraints':
          [761],
      'flutter_3500_tooling_bundle_and_create_dependency_injection': [762, 763],
      'flutter_3500_tooling_repository_dap_adapters_stack_frame_uri_roll': [
        764,
        766,
      ],
      'flutter_3500_tooling_android_build_command_dependency_injection': [
        765,
        769,
        775,
      ],
      'flutter_3500_tooling_native_assets_manifest_target_paths': [767],
      'flutter_3500_tooling_debug_adapter_launch_mode_flag_placement': [768],
      'flutter_3500_tooling_test_compiler_dependency_injection': [770],
      'flutter_3500_tooling_devfs_dependency_injection': [771],
      'flutter_3500_tooling_clean_deletion_progress_completion': [774],
      'flutter_3500_tooling_web_content_hash_precache_manifest': [776],
      'flutter_3500_tooling_module_and_widget_preview_design_packages': [777],
      'flutter_3500_tooling_web_devfs_repository_module_tests': [778],
      'flutter_3500_tooling_doctor_symlinked_sdk_path_validation': [779],
      'flutter_3500_tooling_repository_tool_super_parameters': [780],
      'flutter_3500_tooling_native_plugin_template_pigeon': [781, 788],
      'flutter_3500_tooling_repository_plutil_diagnostic_stream_tests': [782],
      'flutter_3500_tooling_analyze_latest_diagnostics_per_file': [783],
      'flutter_3500_tooling_apple_typed_build_cli_options': [784],
      'flutter_3500_tooling_repository_null_aware_elements_lint': [785],
      'flutter_3500_tooling_dynamic_library_code_asset_resolution': [786],
      'flutter_3500_tooling_test_invalid_windows_target_path_diagnostic': [787],
      'flutter_3500_tooling_test_runner_and_coverage_dependency_injection': [
        789,
        799,
      ],
      'flutter_3500_tooling_repository_petitparser_and_built_collection_rolls':
          [790, 792],
      'flutter_3500_tooling_hook_data_assets_with_empty_flutter_manifest': [
        791,
      ],
      'flutter_3500_tooling_flutter_device_dependency_injection': [793],
      'flutter_3500_tooling_socket_reset_error_handling': [794],
      'flutter_3500_tooling_web_loader_source_map_output': [795],
      'flutter_3500_tooling_web_build_dependency_injection': [796],
      'flutter_3500_tooling_lazy_android_sdk_version_discovery': [797],
      'flutter_3500_tooling_ddc_library_bundle_default_compilation': [798],
      'flutter_3500_tooling_widget_preview_dtd_analysis_readiness': [
        801,
        802,
        814,
      ],
      'flutter_3500_tooling_flutter_test_hook_data_asset_bundling': [803],
      'flutter_3500_tooling_chromium_devtools_port_startup_retries': [804],
      'flutter_3500_tooling_web_drive_webdriver_browser_connection': [805],
      'flutter_3500_tooling_device_manager_bootstrap_dependency': [806],
      'flutter_3500_tooling_optional_web_content_hash_source_map_order': [807],
      'flutter_3500_tooling_plugin_registrant_dependency_order': [808],
      'flutter_3500_tooling_daemon_domains_constructor_dependencies': [809],
      'flutter_3500_tooling_repository_golden_comparator_const_lint': [810],
      'flutter_3500_tooling_web_hot_reload_base_href_paths': [811],
      'flutter_3500_tooling_command_analytics_host_os_architecture': [812],
      'flutter_3500_tooling_widget_preview_unbounded_layout_error': [813],
      'flutter_3500_tooling_extension_device_discovery_service': [815],
      'flutter_3500_tooling_repository_chrome_hot_restart_amd_test_cleanup': [
        816,
      ],
      'flutter_3500_tooling_widget_preview_serialized_reload_requests': [817],
      'flutter_3500_tooling_drive_webdriver_constructor_dependencies': [818],
      'flutter_3500_tooling_repository_update_packages_offline_revert': [
        819,
        820,
      ],
      'flutter_3500_tooling_gradle_jvm_native_access': [821],
      'flutter_3500_tooling_web_javascript_legacy_interop_compiler_switch': [
        822,
        823,
        824,
      ],
      'flutter_3500_tooling_daemon_tcp_listener_lifetime': [825],
      'flutter_3500_tooling_repository_package_scan_skips_build_outputs': [826],
      'flutter_3500_tooling_widget_preview_narrow_pane_layout': [827],
      'flutter_3500_tooling_widget_preview_rejected_reload_fallback_reverted': [
        828,
        837,
      ],
      'flutter_3500_tooling_agp_new_dsl_fix_message_matcher': [829],
      'flutter_3500_tooling_resident_runner_dependency_injection': [830],
      'flutter_3500_tooling_integration_test_listener_build_cache': [831],
      'flutter_3500_tooling_ios_native_assets_sdk_root_diagnostic': [832],
      'flutter_3500_tooling_dap_adapters_1_1_0': [833],
      'flutter_3500_tooling_local_engine_option_propagation_coverage': [834],
      'flutter_3500_tooling_chrome_test_suite_load_timeout': [835],
      'flutter_3500_tooling_web_compiler_manifest_offset_validation': [836],
      'flutter_3500_tooling_experimental_extension_build_service': [838],
      'flutter_3500_tooling_web_dev_proxy_wasm_and_release_modes': [839],
      'flutter_3500_tooling_linux_windows_typed_build_options': [840],
      'flutter_3500_tooling_linux_native_assets_dependency_injection': [841],
      'flutter_3500_tooling_target_operating_system_model': [842],
      'flutter_3500_tooling_doctor_logs_device_dependency_injection': [843],
      'flutter_3500_tooling_plugin_platform_invalid_value_diagnostic': [844],
      'flutter_3500_tooling_repository_unused_js_package_removal': [845],
      'flutter_3500_tooling_release_test_native_asset_development_hooks': [846],
      'flutter_3500_tooling_debug_tree_dump_missing_isolate': [847],
      'flutter_3500_tooling_native_asset_test_workspace_package_resolution': [
        848,
      ],
      'flutter_3500_tooling_web_asset_server_search_root_containment': [849],
      'flutter_3500_tooling_windows_path_length_error_206': [850],
      'flutter_3500_tooling_web_deprecated_js_interop_build_analytics': [851],
      'flutter_3500_docs_multiple_windows_example_exit': [855],
      'flutter_3500_docs_material_ui_example_migrations': [
        856,
        857,
        858,
        859,
        860,
        861,
      ],
      'flutter_3500_docs_flutter_view_example_refactor': [862],
      'flutter_3500_docs_multiple_windows_example_settings': [863],
      'flutter_3500_docs_repository_analyzer_syntax_rules': [864],
      'flutter_3500_docs_devicelab_ios_simulator_tasks': [865],
      'flutter_3500_other_repository_pub_package_rolls': [869, 886],
      'flutter_3500_other_repository_android_hardware_smoke_tests': [870, 875],
      'flutter_3500_other_impeller_ubersdf_shapes_and_lines': [871, 876, 892],
      'flutter_3500_other_repository_stable_changelog_sync': [872],
      'flutter_3500_other_repository_engine_group_benchmark_dependencies': [
        873,
      ],
      'flutter_3500_other_impeller_host_buffer_gpu_completion': [874],
      'flutter_3500_other_repository_mac_tool_integration_shards': [877, 880],
      'flutter_3500_other_engine_ios_swift_target_triple_cleanup': [878],
      'flutter_3500_other_repository_strict_analysis_lint': [879],
      'flutter_3500_other_android_hcpp_impeller_requirement': [881],
      'flutter_3500_other_repository_mac_arm_benchmark_migration': [
        882,
        883,
        887,
      ],
      'flutter_3500_other_repository_github_action_dependency_rolls': [
        884,
        885,
      ],
      'flutter_3500_other_repository_cherry_pick_labels': [888],
      'flutter_3500_other_repository_mirroring_workflow_name': [889],
      'flutter_3500_other_repository_pr_shepherd_runbook': [890],
      'flutter_3500_other_repository_unified_check_run_manual': [891],
      'flutter_3500_other_engine_vulkan_dependencies': [893],
      'flutter_3500_other_impeller_playground_glfw_test_teardown': [894],
      'flutter_3500_other_impeller_glyph_atlas_growth_test': [895],
      'flutter_3500_other_fuchsia_mouse_test_unused_input_report_header': [896],
      'flutter_3500_other_repository_packages_custom_analysis_flag': [897],
      'flutter_3500_other_repository_composite_action_zizmor_findings': [898],
      'flutter_3500_other_repository_android_hardware_smoke_test_readme': [899],
      'flutter_3500_other_macos_plugin_registrar_published_value_lookup': [900],
      'flutter_3500_other_repository_android_instrumented_hardware_smoke_shards':
          [901],
      'flutter_3500_other_repository_dart_skills_lint_validation': [902],
      'flutter_3500_other_angle_engine_dependency_roll': [903],
      'flutter_3500_other_repository_bot_branch_cleanup_workflow': [904],
      'flutter_3500_other_impeller_android_hardware_buffer_vulkan_device_teardown':
          [905],
      'flutter_3500_other_repository_stable_changelog_sync_189735': [906],
      'flutter_3500_other_repository_darwin_plugin_test_ci_promotion': [907],
      'flutter_3500_other_engine_tool_clang_compilation_database_wrappers': [
        908,
      ],
      'flutter_3500_other_repository_video_player_android_pub_roll': [909],
      'flutter_3500_other_impeller_image_encoding_texture_size': [910],
      'flutter_3500_other_repository_batch_release_pending_changelogs_directory':
          [911],
      'flutter_3500_other_repository_bot_branch_cleanup_workflow_event': [912],
      'flutter_3500_other_repository_quarterly_localization_task': [913],
      'flutter_3500_other_repository_readme_codecov_badge_removal': [914],
      'flutter_3500_other_repository_pub_cache_root_pubspec_hash': [915],
      'flutter_3500_other_impeller_sdf_round_rect_geometry_and_color': [916],
      'flutter_3500_other_engine_apple_embedder_sourcekit_lsp': [917],
      'flutter_3500_other_repository_engine_release_diff_skill': [918],
      'flutter_3500_other_macos_dart_snapshot_signing': [919],
      'flutter_3500_other_repository_mac_impeller_worker_revert': [920, 967],
      'flutter_3500_other_repository_accessibility_assessments_uiscene': [921],
      'flutter_3500_other_repository_commit_message_code_formatting': [922],
      'flutter_3500_other_repository_localization_workflow_label_quoting': [
        923,
      ],
      'flutter_3500_other_repository_mac_binary_verification_workflow': [
        924,
        929,
        936,
        938,
      ],
      'flutter_3500_other_impeller_2d_texture_arrays': [925],
      'flutter_3500_other_repository_android_smoke_golden_output': [926],
      'flutter_3500_other_engine_abseil_dependency_roll': [927],
      'flutter_3500_other_repository_uiscene_test_generated_subdirectory': [
        928,
      ],
      'flutter_3500_other_repository_github_labeler_v7': [930],
      'flutter_3500_other_wimp_uniform_buffer_range': [931],
      'flutter_3500_other_repository_authors_ishaq_hassan': [932],
      'flutter_3500_other_engine_clang_tidy_malformed_output': [933],
      'flutter_3500_other_engine_dart_roll_analysis_excludes': [934],
      'flutter_3500_other_repository_dev_gradle_binary_distributions': [935],
      'flutter_3500_other_repository_example_library_import_checks': [937],
      'flutter_3500_other_impeller_tiled_texture_null_handling': [939],
      'flutter_3500_other_flutter_gpu_cached_binding_indices': [940],
      'flutter_3500_other_macos_read_only_accessibility_text_role': [941],
      'flutter_3500_other_engine_serial_gc_flag_removal': [942],
      'flutter_3500_other_impeller_vulkan_swapchain_resize_image_acquisition': [
        943,
      ],
      'flutter_3500_other_impeller_pipeline_compile_queue_insertion_order': [
        944,
      ],
      'flutter_3500_other_swiftshader_mirror_llvm16_roll': [945],
      'flutter_3500_other_impeller_windows_uber_sdf_antialiasing': [946],
      'flutter_3500_other_repository_primitive_shape_rendering_golden_test': [
        947,
      ],
      'flutter_3500_other_flutter_gpu_pipeline_validation_and_draw_memoization':
          [948],
      'flutter_3500_other_impeller_metal_optimized_out_resource_bindings': [
        949,
      ],
      'flutter_3500_other_macos_lifecycle_resume_after_occlusion': [950],
      'flutter_3500_other_repository_webassembly_issue_form': [951],
      'flutter_3500_other_engine_accessibility_disabled_and_readonly_restrictions':
          [952],
      'flutter_3500_other_dart_sdk_download_host_arch_override': [953],
      'flutter_3500_other_repository_ios_embedder_test_runtime_selection': [
        954,
      ],
      'flutter_3500_other_repository_primitive_shape_windows_test_project': [
        955,
      ],
      'flutter_3500_other_repository_display_list_path_rendering_benchmarks': [
        956,
      ],
      'flutter_3500_other_repository_impeller_opengles_golden_test_coverage': [
        957,
      ],
      'flutter_3500_other_impeller_vulkan_texture_compression_features': [958],
      'flutter_3500_other_repository_android_smoke_test_graphics_retries': [
        959,
      ],
      'flutter_3500_other_engine_apple_swift_thread_sanitizer': [960],
      'flutter_3500_other_repository_shell_unit_test_dart_ffi': [961],
      'flutter_3500_other_embedder_frozen_struct_abi_documentation': [962],
      'flutter_3500_other_engine_vsync_callback_reset': [963],
      'flutter_3500_other_dart_engine_dependency_roll_bb17f25': [964],
      'flutter_3500_other_engine_unused_gpu_surface_noop_cleanup': [965],
      'flutter_3500_other_linux_arm64_desktop_engine_fontconfig': [966],
      'flutter_3500_other_repository_windows_tool_test_gradle_distribution_cache':
          [968],
      'flutter_3500_other_repository_snippets_test_ci': [969],
      'flutter_3500_other_repository_engine_integration_golden_test_rename': [
        970,
      ],
      'flutter_3500_other_flutter_gpu_redundant_render_pass_state': [971],
      'flutter_3500_other_repository_gradle_ci_cache_revert_reland': [972, 976],
      'flutter_3500_other_repository_tree_analysis_android_engine_wait': [973],
      'flutter_3500_other_impeller_gles_combined_texture_unit_limit': [974],
      'flutter_3500_other_engine_ios_swift_symbol_verification': [975],
      'flutter_3500_other_repository_ci_all_example_paths': [977],
      'flutter_3500_other_repository_ios_scenarios_uiscene': [978],
      'flutter_3500_other_impeller_availability_documentation': [979],
      'flutter_3500_other_impeller_c_api_vulkan_validation_setting': [980],
      'flutter_3500_other_repository_ios_flavors_simulator_uiscene_cocoapods': [
        981,
        987,
      ],
      'flutter_3500_other_repository_gemini_syntax_review_guidance': [982],
      'flutter_3500_other_repository_ios_scenarios_launch_argument_names': [
        983,
      ],
      'flutter_3500_other_repository_ios_scenarios_multiple_preferred_locales':
          [984],
      'flutter_3500_other_repository_package_gardener_release_instructions': [
        985,
      ],
      'flutter_3500_other_repository_archive_creator_test_expectations': [986],
      'flutter_3500_other_repository_ios_rounded_superellipse_goldens': [
        988,
        991,
      ],
      'flutter_3500_other_engine_ios_scenarios_test_runner_paths': [989],
      'flutter_3500_other_repository_ios_scenarios_app_extension_import': [990],
      'flutter_3500_other_repository_ios_scenarios_skia_golden_cleanup': [992],
      'flutter_3500_other_platform_view_backdrop_clip_path_optimization': [993],
      'flutter_3500_other_dart_sdk_roll_c86be870_reverted': [994],
      'flutter_3500_other_repository_skwasm_test_shard_reduction': [995],
      'flutter_3500_other_repository_linux_arm64_desktop_engine_builder_promotion':
          [996],
      'flutter_3500_other_repository_orphaned_devicelab_screenshot_tests': [
        997,
      ],
      'flutter_3500_other_repository_analyze_examples_cross_imports': [998],
      'flutter_3500_other_impeller_metal_image_upload_scheduling_lifecycle': [
        999,
      ],
      'flutter_3500_other_repository_video_player_2140_pub_roll': [1000],
      'flutter_3500_other_repository_agp_public_api_migration_documentation': [
        1001,
      ],
      'flutter_3500_other_repository_linux_windowing_test_build_dependencies': [
        1002,
      ],
      'flutter_3500_other_repository_sdk_archive_target_architecture': [1003],
      'flutter_3500_other_repository_webview_flutter_android_4140_pub_roll': [
        1004,
      ],
      'flutter_3500_other_repository_ios_flavors_test_ci_promotion': [1005],
      'flutter_3500_other_repository_devicelab_led_contributor_skill': [1006],
      'flutter_3500_other_repository_luci_individual_framework_test_results': [
        1007,
      ],
      'flutter_3500_other_repository_android_sdk_test_gradle_distribution_cache':
          [1008],
      'flutter_3500_other_repository_ios_dynamic_module_engine_builder_xcode_26':
          [1009],
      'flutter_3500_other_repository_material_cupertino_freeze_pr_guidance': [
        1010,
      ],
      'flutter_3500_other_repository_analyzer_plugins_in_inner_options_diagnostic':
          [1011],
      'flutter_3500_other_repository_analyzer_plugin_relative_path_documentation':
          [1012],
      'flutter_3500_other_repository_framework_analyzer_plugin_rule_migrations':
          [1013],
      'flutter_3500_other_repository_wasm_issue_campaign_label': [1014],
      'flutter_3500_other_repository_analyzer_plugin_no_test_imports': [1015],
      'flutter_3500_other_repository_analyzer_plugin_rule_reference': [1016],
      'flutter_3500_other_repository_web_tracing_timing_mac_arm64': [1017],
      'flutter_3500_other_engine_formatter_custom_git_diff_prefixes': [1018],
      'flutter_3500_other_repository_taboo_documentation_analyzer_rule': [1019],
      'flutter_3500_other_impeller_thick_circle_arc_tessellation': [1020],
      'flutter_3500_other_repository_analyzer_visitor_target_paths': [1021],
      'flutter_3500_other_impeller_external_texture_layer_tree_snapshots': [
        1022,
      ],
      'flutter_3500_other_repository_android_aar_owner_permissions_test': [
        1023,
      ],
      'flutter_3500_other_repository_windows_gradient_benchmarks': [1024],
      'flutter_3500_other_repository_metal_wide_gamut_golden_filter': [1025],
      'flutter_3500_other_repository_framework_test_ownership': [1026],
      'flutter_3500_other_repository_android_meminfo_parse_diagnostics': [1027],
      'flutter_3500_other_repository_windows_engine_goldens_presubmit': [1028],
      'flutter_3500_other_engine_macos_vsync_signpost_sdk_compilation': [1029],
      'flutter_3500_other_repository_windows_text_shadow_benchmark_bringup': [
        1030,
      ],
      'flutter_3500_other_skwasm_thread_local_skia_strike_cache': [1031],
      'flutter_3500_other_repository_ios_simulator_driver_bringup': [1032],
      'flutter_3500_other_repository_stable_changelog_sync_191383': [1033],
      'flutter_3500_other_repository_ios_team_agent_configuration': [1034],
      'flutter_3500_other_engine_libpng_1_6_58': [1035],
      'flutter_3500_other_engine_windows_utf8_conversion_apis': [1036],
      'flutter_3500_other_repository_android_smoke_retry_engine_cache': [1037],
      'flutter_3500_other_repository_windows_gallery_transition_benchmarks': [
        1038,
        1040,
      ],
      'flutter_3500_other_tooling_dart_sdk_staged_extraction': [1039],
      'flutter_3500_other_impeller_complex_rounded_superellipse_fallback': [
        1041,
      ],
      'flutter_3500_other_repository_widget_test_layer_import_guidance': [1042],
      'flutter_3500_other_tooling_windows_revision_stamp': [1043],
      'flutter_3500_other_impeller_uber_sdf_octant_uniform_reduction': [1044],
      'flutter_3500_other_repository_discoveryapis_commons_108_pub_roll': [
        1045,
      ],
      'flutter_3500_other_repository_ios_stocks_benchmark_uiscene': [1046],
      'flutter_3500_other_repository_ios_microbenchmarks_uiscene': [1047],
      'flutter_3500_other_engine_darwin_swift_optimized_builds': [1048],
      'flutter_3500_other_impeller_translated_bounded_backdrop_blur': [1049],
      'flutter_3500_other_repository_ios_channel_platform_view_benchmarks_uiscene':
          [1050],
      'flutter_3500_other_repository_ios_devicelab_third_batch_promotion': [
        1051,
      ],
      'flutter_3500_other_repository_material_prompt_suggestion_icon_rtl_generation':
          [1052],
      'flutter_3500_other_repository_ios_complex_layout_benchmark_uiscene': [
        1053,
      ],
      'flutter_3500_other_repository_ecosystem_codelab_triage_docs': [1054],
      'flutter_3500_other_impeller_uber_sdf_gradient_addition_and_revert': [
        1055,
        1058,
      ],
      'flutter_3500_other_impeller_android_powervr_b_series_vulkan_fallback': [
        1056,
      ],
      'flutter_3500_other_repository_android_legacy_hybrid_composition_tests': [
        1057,
      ],
      'flutter_3500_other_repository_stable_3472_changelog_sync': [1059],
      'flutter_3500_other_repository_legacy_material_gen_defaults_deprecation':
          [1060],
      'flutter_3500_other_repository_macos_accessibility_test_notification_dictionary':
          [1061],
      'flutter_3500_other_repository_macos_accessibility_test_nsstring_assertions':
          [1062],
      'flutter_3500_other_repository_customer_tests_forui_suite_pin': [1063],
      'flutter_3500_other_repository_ios_integration_and_manual_hosts_uiscene':
          [1064],
      'flutter_3500_other_repository_ios_macrobenchmarks_uiscene': [1065],
      'flutter_3500_other_repository_main_target_pull_request_guidance': [1066],
      'flutter_3500_other_repository_quarterly_goldctl_update_workflow': [1067],
      'flutter_3500_other_repository_mac_binary_verification_android_aot_dependency':
          [1068],
      'flutter_3500_other_impeller_texture_backed_gradient_stop_and_decal_fixes':
          [1069],
      'flutter_3500_other_repository_hosted_skills_lint_dependency': [1070],
      'flutter_3500_other_repository_gradle_distribution_cipd_cache_publication':
          [1071],
      'flutter_3500_other_repository_android_platform_view_fixtures_disable_hcpp':
          [1072],
      'flutter_3500_other_repository_website_documentation_pull_request_checklist':
          [1073],
      'flutter_3500_other_impeller_wide_gamut_gradient_textures': [1074],
      'flutter_3500_other_repository_ios_add_to_app_hosts_uiscene_windows': [
        1075,
      ],
      'flutter_3500_other_repository_hybrid_android_views_driver_synchronization':
          [1076],
      'flutter_3500_other_repository_android_hardware_smoke_instrumented_ci_promotion':
          [1077],
      'flutter_3500_other_repository_ios_driver_second_batch_ci_promotion': [
        1078,
      ],
      'flutter_3500_other_impeller_uber_sdf_full_coverage_gamma_bypass': [1079],
      'flutter_3500_other_repository_gles_buffer_bindings_is_program_mock': [
        1080,
      ],
      'flutter_3500_other_repository_superseded_ai_rule_files_removal': [1081],
      'flutter_3500_other_impeller_backdrop_group_coverage_union': [1082],
      'flutter_3500_other_impeller_rotated_gradient_blur_snapshot_clipping': [
        1083,
      ],
      'flutter_3500_other_android_hcpp_surface_control_boolean_switch': [1084],
      'flutter_3500_other_impeller_uber_sdf_linear_and_radial_gradient_reland':
          [1085],
      'flutter_3500_other_repository_ios_universal_link_simulator_fixture': [
        1086,
      ],
      'flutter_3500_other_repository_ios_uiscene_plugin_deep_link_lifecycle_tests':
          [1087],
      'flutter_3500_other_repository_ios_universal_link_ci_scheme_and_build_fix':
          [1088],
      'flutter_3500_other_repository_macos_ios_engine_ci_device_dimension': [
        1089,
      ],
      'flutter_3500_other_repository_dartdoc_ci_doc_import_fix': [1090],
      'flutter_3500_other_repository_github_release_workflow_shell_lint_cleanup':
          [1091],
      'flutter_3500_other_engine_tool_editor_compilation_database': [1092],
      'flutter_3500_other_dart_sdk_roll_4be1b711': [1093],
      'flutter_3500_other_repository_macos_wasm_local_engine_build_dependencies':
          [1094],
      'flutter_3500_other_dart_engine_dependency_roll_2383823': [1095],
      'flutter_3500_other_impeller_uber_sdf_rect_transform_pixel_size': [1096],
      'flutter_3500_other_repository_linux_local_engine_builds_ci_promotion': [
        1097,
      ],
      'flutter_3500_other_repository_luci_resultdb_test_pattern_types': [1098],
      'flutter_3500_other_repository_windows_gradient_benchmark_promotion': [
        1099,
      ],
      'flutter_3500_other_repository_web_benchmark_chrome_cleanup_reland': [
        1100,
        1101,
        1108,
      ],
      'flutter_3500_other_repository_mac_binary_verification_android_debug_dependency':
          [1102],
      'flutter_3500_other_repository_windows_gallery_transition_benchmark_promotion':
          [1103, 1104],
      'flutter_3500_other_repository_snippets_android_startup_windows_flavors_ci_promotion':
          [1105],
      'flutter_3500_other_repository_macos_windowing_test_ruby_dependency': [
        1106,
      ],
      'flutter_3500_other_repository_android_external_textures_test_gradle_lockfiles':
          [1107],
      'flutter_3500_other_repository_stable_3473_changelog_sync': [1109],
      'flutter_3500_other_repository_external_textures_macos_windowing_windows_engine_ci_promotion':
          [1110],
      'flutter_3500_other_repository_macos_wasm_local_engine_arm64_builders': [
        1111,
      ],
      'flutter_3500_other_repository_android_engine_tests_first_native_frame': [
        1112,
      ],
      'flutter_3500_other_impeller_uber_sdf_stroke_base_shape_pixel_size': [
        1113,
      ],
      'flutter_3500_other_repository_ios_external_ui_and_impeller_sdf_ci_promotion':
          [1114],
      'flutter_3500_other_repository_android_engine_hcpp_ci_shard': [1115],
      'flutter_3500_other_impeller_rounded_clip_backdrop_square_corner_fix_reverted':
          [1116],
      'flutter_3500_other_engine_freetype_2_14_2': [1117],
      'flutter_3500_other_repository_shared_darwin_plugin_test_deduplication': [
        1118,
      ],
      'flutter_3500_other_impeller_circle_and_uber_sdf_draw_callback_allocations':
          [1119],
      'flutter_3500_other_repository_android_engine_hcpp_vulkan_ci_promotion': [
        1120,
      ],
      'flutter_3500_other_repository_first_party_package_issue_picker_update': [
        1121,
      ],
      'flutter_3500_other_repository_material_3_expressive_component_migration_checklist':
          [1122],
      'flutter_3500_other_repository_dart_sdk_constraint_bump_workflow': [1123],
      'flutter_3500_other_repository_linux_ffi_readme_link': [1124],
      'flutter_3500_other_engine_vendored_cli_util_dependency_override': [1125],
      'flutter_3500_other_engine_tool_dotted_gn_target_labels': [1126],
      'flutter_3500_other_repository_mac_unopt_x64_ios_simulator_subbuild_removal':
          [1127],
      'flutter_3500_other_repository_first_party_android_plugin_kotlin_guidance':
          [1128],
      'flutter_3500_other_repository_analyzer_plugin_standard_dart_test_runner':
          [1129],
      'flutter_3500_other_repository_impeller_display_list_text_benchmark_dispatch':
          [1130],
      'flutter_3500_other_repository_stable_3448_3449_changelog_sync': [1131],
      'flutter_3500_other_repository_linux_flavors_test_xvfb': [1132],
      'flutter_3500_other_repository_cupertino_ui_111_material_ui_140_pub_roll':
          [1133],
      'flutter_3500_other_repository_web_triage_notes_reference': [1134],
      'flutter_3500_other_repository_linux_flavors_test_ci_promotion': [1135],
      'flutter_3500_other_repository_engine_fragment_and_canvas_test_expectations':
          [1136],
      'flutter_3500_other_impeller_gles_arm_texture_buffer_upload_rebind': [
        1137,
      ],
      'flutter_3500_other_impeller_vulkan_generated_mipmap_workaround_scope': [
        1138,
      ],
      'flutter_3500_other_impeller_rounded_clip_backdrop_square_corner_revert':
          [1139],
      'flutter_3500_other_repository_platform_and_plugin_test_ownership_reassignment':
          [1140],
      'flutter_3500_other_repository_web_macrobenchmark_server_port_entrypoint':
          [1141],
      'flutter_3500_other_impeller_raster_snapshot_base_mip_only': [1142],
      'flutter_3500_other_repository_ios_compile_benchmark_ci_promotion': [
        1143,
      ],
      'flutter_3500_other_repository_devicelab_test_bringup_documentation': [
        1144,
      ],
      'flutter_3500_other_flutter_gpu_2d_texture_array_api': [1145],
      'flutter_3500_other_impeller_grouped_backdrop_content_depth_reservation':
          [1146],
      'flutter_3500_other_repository_android_unstable_emulator_api_37': [1147],
      'flutter_3500_other_engine_git_hooks_worktree_path': [1148],
      'flutter_3500_other_repository_web_tests_dynamic_ci_subshards': [1149],
      'flutter_3500_other_repository_android_add_to_app_test_agp_931': [1150],
      'flutter_3500_other_repository_macos_triage_excludes_ios_prs': [1151],
      'flutter_3500_other_impeller_uber_sdf_storage_buffer_gradients': [1152],
      'flutter_3500_other_impeller_advanced_blend_backdrop_feedback_loop': [
        1153,
      ],
      'flutter_3500_other_repository_web_benchmark_scene_build_and_render_timings':
          [1154],
      'flutter_3500_other_repository_material_ui_150_pub_roll': [1155],
      'flutter_3500_other_repository_stable_3474_3475_changelog_sync': [1156],
      'flutter_3500_other_repository_android_intent_security_test_ci_promotion':
          [1157],
      'flutter_3500_other_repository_macos_ci_15_and_26_hosts': [1158],
      'flutter_3500_other_engine_animated_image_alpha_after_opaque_frame': [
        1159,
      ],
      'flutter_3500_other_repository_engine_shell_first_frame_callback_test_names':
          [1160],
      'flutter_3500_other_repository_engine_unawaited_futures_lint_cleanup': [
        1161,
      ],
      'flutter_3500_other_repository_firebase_test_lab_android_17_device': [
        1162,
      ],
      'flutter_3500_other_repository_devtools_customer_testing_revision_roll': [
        1163,
      ],
      'flutter_3500_other_repository_webview_flutter_wkwebview_3262_pub_roll': [
        1164,
      ],
      'flutter_3500_other_repository_engine_gclient_unused_download_jdk_variable':
          [1165],
      'flutter_3500_other_repository_dart_sdk_bump_release_alignment': [1166],
      'flutter_3500_other_repository_android_module_aar_legacy_agp_java17_test':
          [1167],
      'flutter_3500_other_repository_vulkan_embedder_test_context_extensions': [
        1168,
      ],
      'flutter_3500_other_repository_engine_android_17_emulator_image': [1169],
      'flutter_3500_other_repository_vulkan_embedder_test_exact_proc_names': [
        1170,
      ],
      'flutter_3500_other_repository_dev_tooling_doc_comment_references': [
        1171,
      ],
      'flutter_3500_other_repository_customer_testing_ci_script_absolute_path':
          [1172],
      'flutter_3500_other_impeller_offscreen_advanced_blend_render_target_sampling':
          [1173],
      'flutter_3500_other_engine_wasm_gn_runtime_mode_argument': [1174],
      'flutter_3500_other_repository_android_module_aar_java17_ci_promotion': [
        1175,
      ],
      'flutter_3500_other_repository_customer_testing_posix_command_shell': [
        1176,
      ],
      'flutter_3500_other_repository_stable_3476_changelog_sync': [1177],
      'flutter_3500_other_repository_linux_windowing_test_xvfb_and_openbox': [
        1178,
      ],
      'flutter_3500_other_impeller_gles_render_pass_state_deduplication': [
        1179,
      ],
      'flutter_3500_other_vulkan_embedder_external_texture_frame_callback': [
        1180,
      ],
      'flutter_3500_other_repository_apple_devicelab_test_ownership_redistribution':
          [1181],
      'flutter_3500_other_repository_record_use_test_link_hook_pattern_type': [
        1182,
      ],
      'flutter_3500_other_flutter_gpu_reusable_binding_set_api': [1183],
      'flutter_3500_other_repository_web_benchmark_gc_before_reload': [1184],
      'flutter_3500_other_engine_platform_message_dead_dart_port_response': [
        1185,
      ],
      'flutter_3500_other_repository_android_intent_test_adb_discovery': [1186],
      'flutter_3500_other_impeller_metal_pipeline_library_concurrent_access': [
        1187,
      ],
      'flutter_3500_other_repository_android_17_ci_gradle_950_cache': [1188],
      'flutter_3500_other_repository_vulkan_external_texture_skia_include_paths':
          [1189],
      'flutter_3500_other_repository_ios_ci_macos_15_temporary_host_limit': [
        1190,
      ],
      'flutter_3500_other_dart_sdk_roll_b646f112_reverted': [1191],
      'flutter_3500_other_repository_android_intent_parsing_ci_promotion': [
        1192,
      ],
      'flutter_3500_other_repository_impeller_golden_test_shader_coverage_flags':
          [1193],
      'flutter_3500_other_vulkan_impeller_external_view_embedder_root_surface_ownership':
          [1194],
      'flutter_3500_other_repository_discontinued_isolate_dependency_removal': [
        1195,
      ],
      'flutter_3500_other_repository_gallery_adaptive_breakpoints_package_removal':
          [1196],
      'flutter_3500_other_android_hcpp_platform_view_filter_limitations': [
        1197,
      ],
      'flutter_3500_other_repository_comment_references_lint_blocker': [1198],
      'flutter_3500_other_repository_stable_3477_changelog_sync': [1199],
      'flutter_3500_other_repository_dartdoc_9011_prefixed_doc_imports': [1200],
      'flutter_3500_other_impeller_vulkan_wrapped_texture_helper_extraction': [
        1201,
      ],
      'flutter_3500_other_repository_luci_bb_and_led_documentation': [1202],
      'flutter_3500_other_impeller_gles_pipeline_library_program_cache_refactor':
          [1203],
      'flutter_3500_other_impeller_sampler_cache_thread_safety': [1204],
      'flutter_3500_other_repository_macos_26_remaining_ci_suites': [1205],
      'flutter_3500_other_repository_customer_tests_material_and_cupertino_ui_pin':
          [1206],
      'flutter_3500_other_impeller_ios_hdr_image_packing_precision': [1207],
      'flutter_3500_other_dart_sdk_candidate_rolls_and_stable_314_pin': [
        1208,
        1211,
        1217,
      ],
      'flutter_3500_other_repository_3500_prerelease_branch_stamp_and_engine_pin':
          [1209, 1210],
      'flutter_3500_other_repository_3500_candidate_engine_revision_syncs': [
        1212,
        1213,
        1215,
        1219,
      ],
      'flutter_3500_other_web_engine_brotli_121_woff2_security_update': [1214],
      'flutter_3500_other_repository_ios_impeller_benchmark_suite_consolidation':
          [1216],
      'flutter_3500_other_repository_mac_unopt_standalone_engine_ci_builders': [
        1218,
      ],
      'flutter_3500_other_repository_3500_stable_changelog_links': [1220],
      'flutter_3500_other_native_plugin_binding_and_registrar_engine_id': [
        1221,
      ],
      'flutter_3500_other_repository_3500_final_engine_release_revision': [
        1222,
      ],
      'flutter_3500_soft_hyphen_rendering': [302],
      'flutter_3500_web_safe_area': [209],
    },
    structuralLines: [
      3,
      7,
      1226,
      1227,
      1228,
      1229,
      1230,
      1231,
      1232,
      1233,
      1234,
      1235,
      1236,
      1237,
      1238,
      1239,
      1240,
      1241,
      1242,
      1243,
      1244,
      1245,
      1246,
      1247,
      1248,
      1249,
      1250,
      1251,
      1252,
      1253,
      1254,
      1255,
      1256,
      1257,
      1258,
      1259,
      1260,
      1261,
      1262,
      1263,
      1264,
      1265,
      1266,
      1267,
      1268,
      1269,
      1270,
      1271,
      1272,
      1273,
      1274,
      1275,
      1276,
      1277,
      1278,
      1279,
      1280,
      1281,
      1282,
      1283,
      1284,
      1285,
      1286,
      1287,
      1288,
      1289,
      1290,
      1291,
      1292,
      1293,
      1294,
      1296,
    ],
  ),
};
