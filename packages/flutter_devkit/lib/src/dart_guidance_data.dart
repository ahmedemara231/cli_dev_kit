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
const _dart3141 = SdkGuidanceSource(
  url: '$_sdk/c8a0db5978a68d4037f7e5294ffc79867935c8c2/CHANGELOG.md',
  retrievedOn: '2026-12-06',
  sha256: '02ec4b972373d8abd76052620818d7beaa3a1d71bd4c3d9d744af03ecc60eda4',
);
const _dart3142 = SdkGuidanceSource(
  url: '$_sdk/00891b1a251ec6b56a9819c6e2fedad7a9de5372/CHANGELOG.md',
  retrievedOn: '2026-12-06',
  sha256: '036de31dffa20f181d72e29541834b2cca421ea8392bf63e89c4c79b00de8c99',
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
      id: 'dart-54366',
      category: 'required_compatibility',
      summary:
          'The analyzer now reports an error for @JS on an external constructor '
          'or factory of a dart:js_interop extension type. Move the annotation '
          'to the extension type declaration to rename non-object-literal constructors.',
      source: _dart3140,
      section: '3.14.0 / Tools / Analyzer',
    ),
    SdkGuidanceFinding(
      id: 'dart-61740',
      category: 'optional_modernization',
      summary:
          'The future_sync_value lint recommends Future.syncValue when a '
          'Future.sync callback returns a synchronous value.',
      source: _dart3140,
      section: '3.14.0 / Tools / Linter',
    ),
    SdkGuidanceFinding(
      id: 'dart-3140-cli-precompiled-cache',
      category: 'required_compatibility',
      summary:
          'Precompiled dart run package commands and dart test executables now '
          'use .dart_tool/dartdev/bin/ and recompile when source files change. '
          'Review tooling that uses the previous .dart_tool/pub/bin/ location.',
      source: _dart3140,
      section: '3.14.0 / Tools / Dart CLI',
    ),
    SdkGuidanceFinding(
      id: 'dart-3140-cli-platform-script',
      category: 'required_compatibility',
      summary:
          'For precompiled dart run package commands and dart test, '
          'Platform.script now identifies the Dart source file instead of the '
          'kernel snapshot. Review callers that relied on the snapshot path.',
      source: _dart3140,
      section: '3.14.0 / Tools / Dart CLI',
    ),
    SdkGuidanceFinding(
      id: 'dart-3140-cli-experiment-snapshots',
      category: 'toolchain',
      summary:
          'dart run and dart test now use snapshots compiled with the requested '
          'experiments, avoiding the slower run-from-source fallback.',
      source: _dart3140,
      section: '3.14.0 / Tools / Dart CLI',
    ),
    SdkGuidanceFinding(
      id: 'dart-63240',
      category: 'optional_modernization',
      summary:
          'dart migrate can prepare, preview and apply successive minor SDK '
          'constraint upgrades for packages that already require Dart 3.0 or '
          'later. Cleanup is optional, and dependent packages migrate in '
          'lockstep when their constraints support the target.',
      source: _dart3140,
      section: '3.14.0 / Tools / Dart CLI',
    ),
    SdkGuidanceFinding(
      id: 'dart-64298',
      category: 'optional_modernization',
      summary:
          'dart run adds -e and --eval for inline Dart snippets. It can use the '
          'current package configuration or resolve an on-demand package '
          'constraint, including with --offline.',
      source: _dart3140,
      section: '3.14.0 / Tools / Dart CLI',
    ),
    SdkGuidanceFinding(
      id: 'dart-style-1886',
      category: 'toolchain',
      summary:
          'The formatter honors experiments in the surrounding '
          'analysis_options.yaml when parsing source.',
      source: _dart3140,
      section: '3.14.0 / Tools / Formatter',
    ),
    SdkGuidanceFinding(
      id: 'dart-style-1885',
      category: 'toolchain',
      summary:
          'Fixes a formatter crash for enums with a primary constructor when '
          'trailing commas are preserved.',
      source: _dart3140,
      section: '3.14.0 / Tools / Formatter',
    ),
    SdkGuidanceFinding(
      id: 'dart-style-1888',
      category: 'toolchain',
      summary:
          'Restores missing trailing commas on enum values with a primary '
          'constructor. The formatter change also applies to Dart 3.13 code.',
      source: _dart3140,
      section: '3.14.0 / Tools / Formatter',
    ),
    SdkGuidanceFinding(
      id: 'dart-3140-formatter-128-space-indentation',
      category: 'toolchain',
      summary: 'Fixes a formatter crash at exactly 128 spaces of indentation.',
      source: _dart3140,
      section: '3.14.0 / Tools / Formatter',
    ),
    SdkGuidanceFinding(
      id: 'dart-pub-4569',
      category: 'optional_modernization',
      summary:
          'dart pub upgrade accepts package targets with a version constraint, '
          '@latest or @resolvable for targeted upgrades and resolution diagnostics.',
      source: _dart3140,
      section: '3.14.0 / Tools / Pub',
    ),
    SdkGuidanceFinding(
      id: 'dart-63919',
      category: 'optional_modernization',
      summary:
          'dart2js and dartdevc add a switch to disable deprecated JavaScript '
          'interop libraries. Opting out blocks their imports and makes their '
          'dart.library.* conditions false.',
      source: _dart3140,
      section: '3.14.0 / Tools / dart2js and dartdevc',
    ),
    SdkGuidanceFinding(
      id: 'dart-54394',
      category: 'required_compatibility',
      summary:
          'dart2wasm emits standardized WebAssembly try_table exception '
          'handling instructions by default. Review support in Wasm targets.',
      source: _dart3140,
      section: '3.14.0 / Tools / dart2wasm',
    ),
    SdkGuidanceFinding(
      id: 'dart-63543',
      category: 'required_compatibility',
      summary:
          'dart2wasm requires native wasm:js-string built-ins and works around '
          'WebAssembly.compileStreaming bugs in Safari 26.5 and earlier.',
      source: _dart3140,
      section: '3.14.0 / Tools / dart2wasm',
    ),
    SdkGuidanceFinding(
      id: 'dart-64328',
      category: 'required_compatibility',
      summary:
          'dart.library.isolate evaluates to false in conditional imports '
          'compiled with dart2wasm. Review any fallback that may now be selected.',
      source: _dart3140,
      section: '3.14.0 / Tools / dart2wasm',
    ),
    SdkGuidanceFinding(
      id: 'dart-3140-wasm-standalone-interop',
      category: 'required_compatibility',
      summary:
          'dart compile wasm --standalone no longer supports dart:js_interop.',
      source: _dart3140,
      section: '3.14.0 / Tools / dart2wasm',
    ),
    SdkGuidanceFinding(
      id: 'dart-64170',
      category: 'required_compatibility',
      summary:
          'dart2wasm emits 128-bit WebAssembly SIMD instructions for Int32x4, '
          'Float32x4, Float64x2 and their typed-data list views. Check SIMD '
          'support in targets that run code using those types.',
      source: _dart3140,
      section: '3.14.0 / Tools / dart2wasm',
    ),
    SdkGuidanceFinding(
      id: 'dart-3140-changelog-date',
      category: 'unverified_issue',
      summary: 'The changelog at the official 3.14.0 revision labels its release date Unreleased.',
      source: _dart3140,
      section: '3.14.0',
    ),
  ],
  '3.14.1': [
    SdkGuidanceFinding(
      id: 'dart-64917',
      category: 'compatibility_fix',
      summary:
          'Fixes an AOT compiler crash when a closure captures a final local '
          'assigned in a pattern switch.',
      source: _dart3141,
      section: '3.14.1',
    ),
  ],
  '3.14.2': [
    SdkGuidanceFinding(
      id: 'dart-64956',
      category: 'compatibility_fix',
      summary:
          'On macOS versions before 26, Process.start and Process.run again '
          'accept executable paths containing a slash that resolve relative '
          'to workingDirectory.',
      source: _dart3142,
      section: '3.14.2',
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
  '3.14.1': (
    source: _dart3141,
    headingLine: 1,
    findings: {
      'dart-64917': [7, 8, 9],
    },
    structuralLines: [3, 5, 11],
  ),
  '3.14.2': (
    source: _dart3142,
    headingLine: 1,
    findings: {
      'dart-64956': [7, 8, 9],
    },
    structuralLines: [3, 5, 11],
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
      'dart-54366': [166, 167, 168, 169, 170],
      'dart-61740': [176, 177, 178, 179],
      'dart-3140-cli-precompiled-cache': [185, 186, 187, 188, 189],
      'dart-3140-cli-platform-script': [191, 192, 193, 194],
      'dart-3140-cli-experiment-snapshots': [196, 197, 198, 199, 200],
      'dart-63240': [
        202,
        203,
        204,
        205,
        206,
        207,
        208,
        209,
        210,
        211,
        212,
        213,
        214,
        215,
        217,
      ],
      'dart-64298': [219, 220, 221, 222, 223, 224],
      'dart-style-1886': [231, 232],
      'dart-style-1885': [234, 235],
      'dart-style-1888': [237, 238, 239],
      'dart-3140-formatter-128-space-indentation': [241, 242],
      'dart-pub-4569': [250, 251, 252, 253],
      'dart-63919': [
        259,
        260,
        261,
        262,
        263,
        264,
        265,
        269,
        270,
        271,
        272,
        273,
        274,
        275,
      ],
      'dart-54394': [279, 280],
      'dart-63543': [281, 282, 283],
      'dart-64328': [284, 285],
      'dart-3140-wasm-standalone-interop': [286],
      'dart-64170': [287, 288, 289],
      'dart-3140-changelog-date': [3],
    },
    structuralLines: [
      16,
      17,
      37,
      57,
      88,
      89,
      156,
      157,
      158,
      159,
      160,
      172,
      181,
      226,
      227,
      244,
      245,
      246,
      255,
      291,
      292,
      293,
      294,
      295,
    ],
  ),
};
