import 'package:pub_semver/pub_semver.dart';

import 'android_release_guidance.dart';
import 'cocoapods_release_guidance.dart';
import 'dart_guidance_data.dart';
import 'dart_release_inventory.dart';
import 'flutter_guidance_data.dart';
import 'flutter_migration_guidance.dart';
import 'linux_desktop_release_guidance.dart';
import 'package_release_guidance.dart';
import 'pub_package_metadata.dart';
import 'sdk_guidance_capture.dart';
import 'sdk_guidance_types.dart';
import 'visual_studio_release_guidance.dart';
import 'xcode_release_guidance.dart';

typedef FlutterGuidanceInput = ({
  String version,
  String rangeRole,
  Set<String?> bundledDart,
  Set<String> revisions,
});

const _breakingIndexKey = (
  'flutter-breaking-index',
  FlutterMigrationGuidance.indexSnapshot,
);

/// Selects primary inventory sources and applicable reviewed Flutter sources.
Iterable<({String sdk, String version})> sdkGuidanceSources(
  List<FlutterGuidanceInput> releases,
  DartReleaseInventory? inventory,
) sync* {
  for (final release in releases) {
    yield (sdk: 'flutter', version: release.version);
  }
  final (:bundled, :indexed, from: _, to: _) = _dartGuidanceRange(
    releases,
    inventory,
  );
  final versions = {
    ...bundled.where((version) => parseStableDartVersion(version) != null),
    ...indexed,
  }.map(Version.parse).toList()..sort();
  for (final version in versions) {
    yield (sdk: 'dart', version: version.toString());
  }
  for (final release in releases) {
    final version = release.version;
    if (version == flutter347HotfixVersion) {
      yield (sdk: 'flutter-supplement', version: version);
    }
    if (FlutterMigrationGuidance.forSource('flutter-migration', version) !=
        null) {
      yield (sdk: 'flutter-migration', version: version);
    }
    for (final slug in FlutterMigrationGuidance.guideSlugs(version)) {
      yield (sdk: 'flutter-guide:$slug', version: version);
    }
    if (release.revisions.length == 1) {
      for (final MapEntry(:key, :value) in _nativeToolchainRevisions(
        version,
      ).entries) {
        if (value == release.revisions.single) {
          yield (sdk: key, version: version);
        }
      }
    }
  }
  final index = FlutterMigrationGuidance.forSource(
    _breakingIndexKey.$1,
    _breakingIndexKey.$2,
  )!;
  final series = index.report()['series'] as Map;
  if (releases.any((release) => series.containsKey(_flutterSeries(release)))) {
    yield (sdk: _breakingIndexKey.$1, version: _breakingIndexKey.$2);
  }
}

Map<String, Object?> sdkReleaseGuidance(
  List<FlutterGuidanceInput> releases, {
  DartReleaseInventory? dartInventory,
  List<SdkGuidanceCapture> captures = const [],
}) {
  final sources = <(String, String), SdkGuidanceCapture>{};
  for (final capture in captures) {
    final key = (capture.sdk, capture.version);
    if (sources.containsKey(key)) {
      throw const FormatException(
        'Select at most one SDK guidance capture per source kind and version.',
      );
    }
    sources[key] = capture;
  }
  final flutter = <Map<String, Object?>>[];
  final pubVersions = [
    for (final capture in captures)
      if (capture.sdk.startsWith(pubPackageSourcePrefix))
        sources.remove((capture.sdk, capture.version))!.report,
  ];
  final pubArchives = [
    for (final capture in captures)
      if (capture.sdk.startsWith(pubArchiveSourcePrefix))
        sources.remove((capture.sdk, capture.version))!.report,
  ];
  final android = <Map<String, Object?>>[];
  final xcode = <Map<String, Object?>>[];
  final cocoaPods = <Map<String, Object?>>[];
  final visualStudio = <Map<String, Object?>>[];
  final linuxDesktop = <Map<String, Object?>>[];
  final missingFlutter = <String>[];
  final unreviewedDart = <String>{};
  final crossesDesignPackageTransition = releases.any(
    (release) =>
        release.version == '3.50.0' &&
        const {'target', 'intervening'}.contains(release.rangeRole),
  );
  final packages = <Map<String, Object?>>[];
  if (crossesDesignPackageTransition) {
    for (final package in PackageReleaseGuidance.flutter350Packages) {
      final capture = sources.remove((package.sourceKind, package.version));
      packages.add({
        'package': package.name,
        'version': package.version,
        'status': capture == null ? 'not_captured' : 'captured',
        if (capture != null) 'captured_source': capture.report,
      });
    }
  }
  for (final release in releases) {
    final findings = flutterGuidanceData[release.version];
    if (findings == null) missingFlutter.add(release.version);
    final bundled = release.bundledDart.nonNulls.toList()..sort();
    unreviewedDart.addAll(
      bundled.where((version) => !dartGuidanceData.containsKey(version)),
    );
    final capture = sources.remove(('flutter', release.version));
    final supplement = sources.remove(('flutter-supplement', release.version));
    final nativeRevisions = _nativeToolchainRevisions(release.version);
    android.add(
      _nativeToolchainRelease(
        release,
        sources,
        'flutter-android',
        nativeRevisions['flutter-android'],
      ),
    );
    xcode.add(
      _nativeToolchainRelease(
        release,
        sources,
        'flutter-xcode',
        nativeRevisions['flutter-xcode'],
      ),
    );
    cocoaPods.add(
      _nativeToolchainRelease(
        release,
        sources,
        'flutter-cocoapods',
        nativeRevisions['flutter-cocoapods'],
      ),
    );
    visualStudio.add(
      _nativeToolchainRelease(
        release,
        sources,
        'flutter-visual-studio',
        nativeRevisions['flutter-visual-studio'],
      ),
    );
    linuxDesktop.add(
      _nativeToolchainRelease(
        release,
        sources,
        'flutter-linux-desktop',
        nativeRevisions['flutter-linux-desktop'],
      ),
    );
    flutter.add({
      'version': release.version,
      'role': release.rangeRole,
      'status': findings == null ? 'review_unavailable' : 'reviewed_findings',
      if (capture != null) 'captured_source': capture.report,
      if (supplement != null) 'supplemental_source': supplement.report,
      'source_review': _sourceReview(
        capture,
        findings ?? const [],
        supplement: supplement,
        patchReview: flutterPatchLineReviews[release.version],
        minorReview: flutterMinorLineReviews[release.version],
      ),
      'findings': [
        if (findings != null)
          for (final finding in findings) finding.report(),
      ],
      'bundled_dart': bundled,
      'bundled_dart_status': switch ((
        bundled.length,
        release.bundledDart.contains(null),
      )) {
        (0, _) => 'unavailable',
        (1, false) => 'reported',
        (1, true) => 'incomplete',
        _ => 'ambiguous',
      },
    });
  }

  final (:from, :to, :bundled, indexed: indexedVersions) = _dartGuidanceRange(
    releases,
    dartInventory,
  );
  final hasRange = from != null && to != null && from <= to;
  final endpointGaps = <String>[
    if (dartInventory != null && hasRange)
      for (final endpoint in {from.toString(), to.toString()})
        if (!indexedVersions.contains(endpoint)) endpoint,
  ];
  final dart =
      {
          ...bundled.where(
            (version) => parseStableDartVersion(version) != null,
          ),
          ...indexedVersions,
          ...dartGuidanceData.keys,
          for (final (sdk, version) in sources.keys)
            if (sdk == 'dart') version,
        }.where((key) {
          if (bundled.contains(key)) return true;
          if (!hasRange) return false;
          final version = Version.parse(key);
          return version >= from && version <= to;
        }).toList()
        ..sort(
          (left, right) => Version.parse(left).compareTo(Version.parse(right)),
        );
  final dartRows = <Map<String, Object?>>[];
  for (final version in dart) {
    final source = sources.remove(('dart', version));
    final findings = dartGuidanceData[version] ?? const [];
    dartRows.add({
      'version': version,
      'reported_in_flutter_archives': bundled.contains(version),
      if (dartInventory != null && hasRange)
        'reported_in_dart_inventory': indexedVersions.contains(version),
      'findings': [for (final finding in findings) finding.report()],
      'source_review': _sourceReview(
        source,
        findings,
        patchReview: dartPatchLineReviews[version],
        minorReview: dartMinorLineReviews[version],
      ),
      if (source != null) 'captured_source': source.report,
    });
  }
  final flutterSourceGaps = _versionsWithReview(
    flutter,
    'exact_section_origin',
    (origin) => origin == 'unavailable',
  );
  final dartSourceGaps = _versionsWithReview(
    dartRows,
    'exact_section_origin',
    (origin) => origin == 'unavailable',
  );
  final migration = _flutterMigrationRange(releases, sources);

  return {
    'status':
        flutter.length == missingFlutter.length &&
            !dart.any(dartGuidanceData.containsKey) &&
            captures.length == sources.length
        ? 'unknown'
        : 'partial',
    'flutter': flutter,
    'flutter_without_reviewed_findings': missingFlutter,
    'flutter_migration_range': migration,
    'exact_sdk_sources': {
      'status': flutterSourceGaps.isNotEmpty || dartSourceGaps.isNotEmpty
          ? 'incomplete'
          : !hasRange || dartInventory == null || endpointGaps.isNotEmpty
          ? 'dart_inventory_unverified'
          : 'sections_available',
      'flutter_without_exact_sections': flutterSourceGaps,
      'flutter_with_supplemental_sections': _versionsWithReview(
        flutter,
        'exact_section_origin',
        (origin) => origin == 'supplemental',
      ),
      'dart_without_exact_sections': dartSourceGaps,
      'flutter_with_unclassified_content': _versionsWithReview(
        flutter,
        'unclassified_content_observed',
        (value) => value == true,
      ),
      'dart_with_unclassified_content': _versionsWithReview(
        dartRows,
        'unclassified_content_observed',
        (value) => value == true,
      ),
    },
    'android_toolchain_range': {
      'status': android.every((row) => row['status'] == 'captured')
          ? 'sources_available'
          : 'incomplete',
      'scope': ['gradle', 'agp', 'java', 'kgp'],
      'releases': android,
      'limitations': [
        'Covers reviewed thresholds for Gradle, AGP, the Gradle JVM and external KGP.',
        'Effective tools, Android SDK and native builds require separate evidence.',
      ],
    },
    'xcode_toolchain_range': {
      'status': xcode.every((row) => row['status'] == 'captured')
          ? 'sources_available'
          : 'incomplete',
      'scope': ['xcode'],
      'platforms': ['ios', 'macos'],
      'releases': xcode,
      'limitations': [
        'Covers required and recommended Xcode versions from reviewed Flutter source.',
        'Installed Xcode, effective SDK, signing and native builds require separate verification.',
      ],
    },
    'cocoapods_toolchain_range': {
      'status': cocoaPods.every((row) => row['status'] == 'captured')
          ? 'sources_available'
          : 'incomplete',
      'scope': ['cocoapods'],
      'platforms': ['ios', 'macos'],
      'releases': cocoaPods,
      'limitations': [
        'The reviewed thresholds apply when Flutter uses CocoaPods.',
        'Effective dependency manager selection, installed tool versions and native builds require separate verification.',
      ],
    },
    'visual_studio_toolchain_range': {
      'status': visualStudio.every((row) => row['status'] == 'captured')
          ? 'sources_available'
          : 'incomplete',
      'scope': ['visual_studio', 'windows_sdk'],
      'platforms': ['windows'],
      'releases': visualStudio,
      'limitations': [
        'Covers the reviewed Visual Studio selection policy and Windows SDK detection.',
        'Installed toolchains, effective generators and native builds require separate verification.',
      ],
    },
    'linux_desktop_toolchain_range': {
      'status': linuxDesktop.every((row) => row['status'] == 'captured')
          ? 'sources_available'
          : 'incomplete',
      'scope': ['cmake', 'cxx', 'gtk'],
      'platforms': ['linux'],
      'releases': linuxDesktop,
      'limitations': [
        'Covers reviewed requirements in the stock Linux desktop application template.',
        'Installed tools, project-specific native dependencies and builds require separate verification.',
      ],
    },
    'package_range': {
      'status': !crossesDesignPackageTransition
          ? 'review_unavailable_for_range'
          : packages.every((row) => row['status'] == 'captured')
          ? 'reviewed_sources_available'
          : 'incomplete',
      if (crossesDesignPackageTransition) 'flutter_transition': '3.50.0',
      'releases': packages,
      'limitations': [
        'Covers reviewed standalone Material and Cupertino changes around the Flutter 3.50 transition.',
        'Full project package ranges, dependency resolution and compatibility require separate evidence.',
      ],
    },
    if (pubVersions.isNotEmpty) 'selected_pub_package_versions': pubVersions,
    if (pubArchives.isNotEmpty) 'selected_pub_package_archives': pubArchives,
    'dart_range': {
      'status': switch ((
        hasRange,
        dartInventory != null,
        endpointGaps.isEmpty,
      )) {
        (false, _, _) => 'endpoints_unresolved',
        (true, false, _) => 'reviewed_entries_only',
        (true, true, false) => 'inventory_endpoint_gaps',
        (true, true, true) => 'inventory_available',
      },
      'from': from?.toString(),
      'to': to?.toString(),
      if (dartInventory != null) ...{
        'inventory_source': dartInventory.source,
        'inventory_versions': indexedVersions.toList(),
        'inventory_endpoint_gaps': endpointGaps,
        'inventory_versions_without_reviewed_findings': indexedVersions
            .where((version) => !dartGuidanceData.containsKey(version))
            .toList(),
      },
      'versions': dartRows,
      'nonstable_or_unresolved_bundled_versions': [
        for (final version in (bundled.toList()..sort()))
          if (parseStableDartVersion(version) == null) version,
      ],
      'bundled_versions_without_reviewed_findings': unreviewedDart.toList()
        ..sort(),
    },
    if (sources.isNotEmpty)
      'unused_captures': [
        for (final capture in sources.values)
          {'sdk': capture.sdk, 'version': capture.version},
      ],
    'limitations': [
      'The catalog includes reviewed official findings and source evidence.',
      'Complete Flutter and independent Dart guidance coverage needs review.',
      'Check project applicability before selecting changes.',
    ],
  };
}

Map<String, String?> _nativeToolchainRevisions(String version) => {
  'flutter-android': AndroidReleaseGuidance.forVersion(version)?.revision,
  'flutter-xcode': XcodeReleaseGuidance.forVersion(version)?.revision,
  'flutter-cocoapods': CocoaPodsReleaseGuidance.forVersion(version)?.revision,
  'flutter-visual-studio': VisualStudioReleaseGuidance.forVersion(version)
      ?.revision,
  'flutter-linux-desktop': LinuxDesktopReleaseGuidance.forVersion(version)
      ?.revision,
};

Map<String, Object?> _nativeToolchainRelease(
  FlutterGuidanceInput release,
  Map<(String, String), SdkGuidanceCapture> sources,
  String kind,
  String? revision,
) {
  final key = (kind, release.version);
  final status = switch (revision) {
    null => 'review_unavailable',
    _ when release.revisions.length != 1 => 'archive_revision_unresolved',
    _ when !release.revisions.contains(revision) => 'archive_revision_mismatch',
    _ when !sources.containsKey(key) => 'not_captured',
    _ => 'captured',
  };
  return {
    'flutter_version': release.version,
    'role': release.rangeRole,
    'status': status,
    if (status == 'captured') 'captured_source': sources.remove(key)!.report,
  };
}

Map<String, Object?> _flutterMigrationRange(
  List<FlutterGuidanceInput> releases,
  Map<(String, String), SdkGuidanceCapture> sources,
) {
  final index = sources[_breakingIndexKey];
  final indexedSeries = index?.report['series'] as Map?;
  final rows = <Map<String, Object?>>[];
  final matchedSeries = <String>{};
  var linkedSources = false;
  for (final release in releases) {
    final series = _flutterSeries(release);
    final inIndex = indexedSeries?.containsKey(series) == true;
    if (inIndex) matchedSeries.add(series);
    final announcement = sources.remove(('flutter-migration', release.version));
    final guideRows = [
      for (final slug in FlutterMigrationGuidance.guideSlugs(release.version))
        {
          'id': slug,
          ...switch (sources.remove(('flutter-guide:$slug', release.version))) {
            null => {'status': 'not_captured'},
            final source => {'status': 'captured', 'source': source.report},
          },
        },
    ];
    linkedSources |=
        announcement != null ||
        guideRows.any((row) => row['status'] == 'captured');
    rows.add({
      'flutter_version': release.version,
      'role': release.rangeRole,
      'index_status': switch ((index != null, inIndex)) {
        (false, _) => 'not_selected',
        (true, false) => 'series_unavailable',
        (true, true) => 'series_reference',
      },
      if (inIndex) 'index_series': series,
      'patch_specific_index_status': 'unavailable_from_series_index',
      'migration_source_status': announcement != null
          ? 'captured'
          : FlutterMigrationGuidance.forSource(
                  'flutter-migration',
                  release.version,
                ) ==
                null
          ? 'review_unavailable'
          : 'not_selected',
      if (announcement != null)
        'captured_migration_source': announcement.report,
      'linked_guides_status': guideRows.isEmpty
          ? 'review_unavailable'
          : guideRows.every((row) => row['status'] == 'captured')
          ? 'reviewed_sources_available'
          : 'incomplete',
      if (guideRows.isNotEmpty) 'linked_guides': guideRows,
    });
  }
  if (matchedSeries.isNotEmpty) sources.remove(_breakingIndexKey);
  return {
    'status': matchedSeries.isEmpty && !linkedSources
        ? 'unavailable'
        : 'partial',
    if (matchedSeries.isNotEmpty) 'index_source': index!.report,
    'releases': rows,
    'limitations': [
      'The breaking-change index identifies series and package guides.',
      'A series reference does not establish exact patch guidance or complete change coverage.',
    ],
  };
}

String _flutterSeries(FlutterGuidanceInput release) =>
    release.version.split('.').take(2).join('.');

Map<String, Object?> _sourceReview(
  SdkGuidanceCapture? source,
  List<SdkGuidanceFinding> reviewedFindings, {
  SdkGuidanceCapture? supplement,
  SdkSourceLineReview? patchReview,
  SdkSourceLineReview? minorReview,
}) {
  final primary = _reviewSection(source);
  final selected = primary ?? _reviewSection(supplement);
  final section = selected?.section;
  final findings = section?['explicit_findings'] as List?;
  final unclassifiedRanges = section?['unclassified_line_ranges'];
  return {
    'capture_status': source?.report['status'] ?? 'not_selected',
    'reviewed_findings_count': reviewedFindings.length,
    'exact_section_origin': primary != null
        ? 'primary'
        : section != null
        ? 'supplemental'
        : 'unavailable',
    if (section != null) ...{
      'publisher_classified_count': findings!.length,
      'unclassified_content_observed':
          (section['unclassified_lines_observed'] as int) > 0,
      'findings_truncated': section['findings_truncated'] == true,
      'summaries_truncated': section['summaries_truncated'] == true,
    },
    if (selected != null && unclassifiedRanges is List)
      'unclassified_source': {
        'url': selected.url,
        'sha256': selected.sha256,
        'section_line': selected.section['section_line'],
        'line_ranges': unclassifiedRanges,
        if (selected.section.containsKey('unclassified_lines_omitted'))
          'omitted_lines': selected.section['unclassified_lines_omitted'],
      },
    if (patchReview != null)
      'patch_line_review': _reviewSourceLines(
        patchReview,
        selected,
        reviewedFindings,
      ),
    if (minorReview != null)
      'minor_line_review': _reviewSourceLines(
        minorReview,
        selected,
        reviewedFindings,
      ),
  };
}

typedef _SdkReviewSection = ({
  Map<String, Object?> section,
  String url,
  String sha256,
});

_SdkReviewSection? _reviewSection(SdkGuidanceCapture? capture) {
  if (capture?.report case {
    'release_notes': {
      'exact_section': final Map<String, Object?> section,
      'url': final String url,
      'sha256': final String sha256,
    },
  }) {
    return (section: section, url: url, sha256: sha256);
  }
  return null;
}

Map<String, Object?> _reviewSourceLines(
  SdkSourceLineReview review,
  _SdkReviewSection? selected,
  List<SdkGuidanceFinding> reviewedFindings,
) {
  final findings = <Map<String, Object?>>[];
  final structural = <int>[];
  if (selected == null) {
    return {
      'status': 'source_unavailable',
      'findings': findings,
      'structural_lines': structural,
    };
  }
  final section = selected.section;
  var remaining = section['unclassified_lines_observed'] as int;
  final source = {'url': selected.url, 'sha256': selected.sha256};
  if (selected.sha256 != review.source.sha256 ||
      section['section_line'] != review.headingLine) {
    return {
      'status': 'source_mismatch',
      'source': source,
      'findings': findings,
      'structural_lines': structural,
      'remaining_unclassified_lines': remaining,
    };
  }

  final ranges =
      (section['unclassified_line_ranges'] as List?)?.cast<Map>() ??
      const <Map>[];
  final reviewedBeyondLimit =
      (section['reviewed_lines_beyond_range_limit'] as List?)?.toSet() ??
      const <int>{};
  bool containsLine(int line) =>
      reviewedBeyondLimit.contains(line) ||
      ranges.any(
        (range) =>
            (range['start'] as int) <= line && line <= (range['end'] as int),
      );
  final publisherCategories = <int, String>{
    for (final record in (section['explicit_findings'] as List).cast<Map>())
      record['line'] as int: record['category'] as String,
  };
  final covered = <int>{};
  for (final finding in reviewedFindings) {
    final lines = review.findings[finding.id];
    bool matchesPublisher(int line) =>
        publisherCategories[line] == finding.category;
    if (lines == null ||
        !lines.every((line) => containsLine(line) || matchesPublisher(line))) {
      continue;
    }
    covered.addAll(lines.where(containsLine));
    final publisherLines = lines.where(matchesPublisher).toList();
    findings.add({
      'id': finding.id,
      'category': finding.category,
      'lines': lines,
      if (publisherLines.isNotEmpty)
        'publisher_classified_lines': publisherLines,
    });
  }
  structural.addAll(review.structuralLines.where(containsLine));
  covered.addAll(structural);
  remaining -= covered.length;
  return {
    'status':
        remaining == 0 &&
            findings.length == review.findings.length &&
            structural.length == review.structuralLines.length
        ? 'verified'
        : 'partial',
    'source': source,
    'findings': findings,
    'structural_lines': structural,
    'remaining_unclassified_lines': remaining,
  };
}

List<String> _versionsWithReview(
  List<Map<String, Object?>> rows,
  String key,
  bool Function(Object?) matches,
) => [
  for (final row in rows)
    if (matches((row['source_review'] as Map)[key])) row['version'] as String,
];

({Version? from, Version? to, Set<String> bundled, Set<String> indexed})
_dartGuidanceRange(
  List<FlutterGuidanceInput> releases,
  DartReleaseInventory? inventory,
) {
  final from = _exactDartEndpoint(releases.first.bundledDart);
  final to = _exactDartEndpoint(releases.last.bundledDart);
  return (
    from: from,
    to: to,
    bundled: releases.expand((row) => row.bundledDart.nonNulls).toSet(),
    indexed: {
      if (inventory != null && from != null && to != null && from <= to)
        for (final version in inventory.versions)
          if (version >= from && version <= to) version.toString(),
    },
  );
}

Version? _exactDartEndpoint(Set<String?> versions) {
  if (versions.length != 1) return null;
  final version = versions.single;
  return version == null ? null : parseStableDartVersion(version);
}
