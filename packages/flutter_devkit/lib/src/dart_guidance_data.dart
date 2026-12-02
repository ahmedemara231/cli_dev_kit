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
      id: 'dart-63420',
      category: 'optional_modernization',
      summary: 'dart:ffi adds Abi.iosArm64e and Abi.macosArm64e for the pointer-authenticated arm64e architecture.',
      source: _dart3140,
      section: '3.14.0 / Libraries / dart:ffi',
    ),
    SdkGuidanceFinding(
      id: 'dart-64095',
      category: 'optional_modernization',
      summary: 'Integer typed data lists and ByteData add rangeEquals for range comparisons.',
      source: _dart3140,
      section: '3.14.0 / Libraries / dart:typed_data',
    ),
    SdkGuidanceFinding(
      id: 'dart-3140-int32x4-operations',
      category: 'optional_modernization',
      summary: 'Int32x4 adds constructors, lane-wise comparisons and boolean checks, bitwise and arithmetic operations, shifts, and signed min and max.',
      source: _dart3140,
      section: '3.14.0 / Libraries / dart:typed_data',
    ),
    SdkGuidanceFinding(
      id: 'dart-62699',
      category: 'required_compatibility',
      summary: 'isA<JSArray> now accepts a value when either Array.isArray or instanceof succeeds. Review code relying on the previous test result.',
      source: _dart3140,
      section: '3.14.0 / Libraries / dart:js_interop',
    ),
    SdkGuidanceFinding(
      id: 'dart-61353',
      category: 'required_compatibility',
      summary: 'Future-to-JSPromise conversion now passes JavaScript errors to rejection handlers directly. Dart errors are still wrapped in a JavaScript Error.',
      source: _dart3140,
      section: '3.14.0 / Libraries / dart:js_interop',
    ),
    SdkGuidanceFinding(
      id: 'dart-3140-js-primitive-list-conversions',
      category: 'optional_modernization',
      summary: 'New list and JSArray extensions convert nullable and nonnullable numbers, strings and booleans between Dart and JavaScript.',
      source: _dart3140,
      section: '3.14.0 / Libraries / dart:js_interop',
    ),
    SdkGuidanceFinding(
      id: 'dart-3140-js-function-properties',
      category: 'optional_modernization',
      summary: 'JSFunction exposes length and name getters.',
      source: _dart3140,
      section: '3.14.0 / Libraries / dart:js_interop',
    ),
    SdkGuidanceFinding(
      id: 'dart-3140-js-async-helpers',
      category: 'optional_modernization',
      summary: 'JSArray.fromAsync creates arrays from asynchronous sources. JSPromise adds static resolve and reject methods.',
      source: _dart3140,
      section: '3.14.0 / Libraries / dart:js_interop',
    ),
    SdkGuidanceFinding(
      id: 'dart-3140-js-future-or-conversions',
      category: 'optional_modernization',
      summary: 'FutureOr and JSAny extensions convert possibly synchronous nullable and nonnullable values across the Dart and JavaScript boundary.',
      source: _dart3140,
      section: '3.14.0 / Libraries / dart:js_interop',
    ),
    SdkGuidanceFinding(
      id: 'dart-3140-js-varargs',
      category: 'optional_modernization',
      summary: 'toJSVarArgs and toJSCaptureThisVarArgs expose JavaScript arguments as an array to the Dart function.',
      source: _dart3140,
      section: '3.14.0 / Libraries / dart:js_interop',
    ),
    SdkGuidanceFinding(
      id: 'dart-3140-js-error-type',
      category: 'optional_modernization',
      summary: 'JSError represents the JavaScript Error class.',
      source: _dart3140,
      section: '3.14.0 / Libraries / dart:js_interop',
    ),
    SdkGuidanceFinding(
      id: 'dart-63496',
      category: 'optional_modernization',
      summary: 'Function.toJS and toJSCaptureThis support eligible Future-returning functions without optional positional parameters. The JavaScript wrapper converts the returned Future to a JSPromise.',
      source: _dart3140,
      section: '3.14.0 / Libraries / dart:js_interop',
    ),
    SdkGuidanceFinding(
      id: 'dart-61248',
      category: 'optional_modernization',
      summary: 'External extension members can use generic type parameters bounded by a JavaScript interop type.',
      source: _dart3140,
      section: '3.14.0 / Libraries / dart:js_interop',
    ),
    SdkGuidanceFinding(
      id: 'dart-44489',
      category: 'deprecation',
      summary: 'dart:mirrors is deprecated and is scheduled for removal in a future release.',
      source: _dart3140,
      section: '3.14.0 / Libraries / dart:mirrors',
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
      'dart-63420': [12, 13, 14],
      'dart-64095': [51, 52, 53, 54, 55],
      'dart-3140-int32x4-operations': [
        58,
        59,
        60,
        61,
        62,
        63,
        64,
        65,
        66,
        67,
        68,
        69,
        70,
        71,
        72,
        73,
        74,
        75,
        76,
        77,
        78,
        79,
        80,
        81,
        82,
        83,
        84,
        85,
        86,
      ],
      'dart-62699': [93, 94, 95, 96],
      'dart-61353': [98, 99, 100, 101, 102],
      'dart-3140-js-primitive-list-conversions': [
        104,
        105,
        106,
        107,
        108,
        109,
        110,
        111,
        112,
        113,
        114,
        115,
        116,
        117,
        118,
      ],
      'dart-3140-js-function-properties': [120],
      'dart-3140-js-async-helpers': [122, 123, 125],
      'dart-3140-js-future-or-conversions': [127, 128, 129, 130, 131, 132],
      'dart-3140-js-varargs': [134, 135, 136],
      'dart-3140-js-error-type': [138],
      'dart-63496': [140, 141, 142, 143, 144],
      'dart-61248': [146, 147, 148, 149],
      'dart-44489': [153, 154],
      'dart-3140-changelog-date': [3],
    },
    structuralLines: [16, 17, 37, 57, 88, 89, 156, 157, 158, 159, 160],
  ),
};
