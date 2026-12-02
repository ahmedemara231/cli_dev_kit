import 'sdk_guidance_types.dart';

const _sdk = 'https://raw.githubusercontent.com/dart-lang/sdk';
const _checked = '2026-12-01';
const _dart3135 = SdkGuidanceSource(
  url: '$_sdk/04bcd1036cdc799ac6564988f159ee454d42c822/CHANGELOG.md',
  retrievedOn: _checked,
  sha256: 'f97f4ffc63d35f468fe84920b9d5d5d24e670fd1bdab54004fe0833aadcdb615',
);
const _dart3136 = SdkGuidanceSource(
  url: '$_sdk/0edc81df4fa2060ca4ca80bf2f91c4b5a2616004/CHANGELOG.md',
  retrievedOn: _checked,
  sha256: '0e521d64d901d3dedce8f77b1ec7bdf15073e36c492b715918251cc22ed789af',
);
const _dart3137 = SdkGuidanceSource(
  url: '$_sdk/416e33b0ffaef062a60ec966bb8c82ed2b83f128/CHANGELOG.md',
  retrievedOn: _checked,
  sha256: '09c5232c35504ca65d3943788f4beb499be3f8e8c3a525aa13fbb53dc1e1df32',
);
const _dart3140 = SdkGuidanceSource(
  url: '$_sdk/fa8c1270c374c1346931583a17c3b7f278d3822d/CHANGELOG.md',
  retrievedOn: _checked,
  sha256: 'ab9db5100a32c34628afa3b9a67407ca4c66200001a0b1072f5986cc3c99bef2',
);

const dartGuidanceData = <String, List<SdkGuidanceFinding>>{
  '3.13.5': [
    SdkGuidanceFinding(
      id: 'dart-64153',
      category: 'compatibility_fix',
      summary:
          'dart2wasm preserves reachable methods with static JS interop calls.',
      source: _dart3135,
      section: '3.13.5',
    ),
  ],
  '3.13.6': [
    SdkGuidanceFinding(
      id: 'dart-64410',
      category: 'compatibility_fix',
      summary: 'dart2js fixes generating multiple JavaScript calls for one Dart call.',
      source: _dart3136,
      section: '3.13.6',
    ),
  ],
  '3.13.7': [
    SdkGuidanceFinding(
      id: 'dart-64696',
      category: 'compatibility_fix',
      summary: 'On Android 14 and later, dart:io uses the updatable Conscrypt APEX root CA store.',
      source: _dart3137,
      section: '3.13.7',
    ),
    SdkGuidanceFinding(
      id: 'dart-568000',
      category: 'compatibility_fix',
      summary: 'BoringSSL adds certificate distrust and X.509 path validation fixes.',
      source: _dart3137,
      section: '3.13.7',
    ),
  ],
  '3.14.0': [
    SdkGuidanceFinding(
      id: 'dart-macos-spawn-path',
      category: 'required_compatibility',
      summary: 'On macOS, process spawning resolves executables using the parent PATH. Review lookups that depend on a modified child PATH.',
      source: _dart3140,
      section: '3.14.0 / Libraries / dart:io',
    ),
    SdkGuidanceFinding(
      id: 'dart-64285',
      category: 'required_compatibility',
      summary: 'Dart withdraws experimental synchronous isolate APIs inadvertently exposed in 3.13 and gates NativeCallable.isolateGroupBound behind a VM flag.',
      source: _dart3140,
      section: '3.14.0 / Libraries / dart:isolate',
    ),
    SdkGuidanceFinding(
      id: 'dart-63847',
      category: 'required_compatibility',
      summary: 'SIMD value toString results use V128 in place of lane values. Review code or tests relying on the old representation.',
      source: _dart3140,
      section: '3.14.0 / Libraries / dart:typed_data',
    ),
    SdkGuidanceFinding(
      id: 'dart-63962',
      category: 'required_compatibility',
      summary: 'Float32x4 and Float64x2 lane min and max follow IEEE 754 NaN and signed-zero semantics.',
      source: _dart3140,
      section: '3.14.0 / Libraries / dart:typed_data',
    ),
    SdkGuidanceFinding(
      id: 'dart-63811',
      category: 'optional_modernization',
      summary: 'NativeFinalizer exposes the callback used to construct it.',
      source: _dart3140,
      section: '3.14.0 / Libraries / dart:ffi',
    ),
    SdkGuidanceFinding(
      id: 'dart-3140-changelog-date',
      category: 'unverified_issue',
      summary: 'The changelog at the official 3.14.0 revision labels its release date Unreleased.',
      source: _dart3140,
      section: '3.14.0',
    ),
  ],
};

/// Exact source lines reviewed for the pinned Dart patch changelogs.
const dartPatchLineReviews = <String, SdkSourceLineReview>{
  '3.13.5': (
    source: _dart3135,
    headingLine: 1,
    findings: {
      'dart-64153': [7, 8],
    },
    structuralLines: [3, 5, 10],
  ),
  '3.13.6': (
    source: _dart3136,
    headingLine: 1,
    findings: {
      'dart-64410': [7],
    },
    structuralLines: [3, 5],
  ),
  '3.13.7': (
    source: _dart3137,
    headingLine: 1,
    findings: {
      'dart-64696': [7, 8, 9],
      'dart-568000': [10, 11, 12],
    },
    structuralLines: [3, 5, 14, 15],
  ),
};

/// Exact source lines reviewed for the pinned Dart 3.14.0 changelog.
const dartMinorLineReviews = <String, SdkSourceLineReview>{
  '3.14.0': (
    source: _dart3140,
    headingLine: 1,
    findings: {
      'dart-macos-spawn-path': [21, 22, 23, 24],
      'dart-64285': [28],
      'dart-63847': [41],
      'dart-63962': [47],
      'dart-63811': [9, 10, 11],
      'dart-3140-changelog-date': [3],
    },
    structuralLines: [17, 37, 88, 89],
  ),
};
