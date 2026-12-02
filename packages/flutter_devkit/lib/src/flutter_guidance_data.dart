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
          'Flutter create templates adopt material_ui. Review the '
          'dependencies and imports of newly generated apps.',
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
      'flutter_3500_soft_hyphen_rendering': [302],
      'flutter_3500_web_safe_area': [209],
    },
    structuralLines: [3, 7, 1296],
  ),
};
