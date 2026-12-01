import 'package:pub_semver/pub_semver.dart';

import 'dart_guidance_data.dart';
import 'dart_release_inventory.dart';
import 'flutter_guidance_data.dart';

typedef FlutterGuidanceInput = ({
  String version,
  String rangeRole,
  Set<String?> bundledDart,
});

Map<String, Object?> sdkReleaseGuidance(
  List<FlutterGuidanceInput> releases, {
  DartReleaseInventory? dartInventory,
}) {
  final flutter = <Map<String, Object?>>[];
  final missingFlutter = <String>[];
  final unreviewedDart = <String>{};
  for (final release in releases) {
    final findings = flutterGuidanceData[release.version];
    if (findings == null) missingFlutter.add(release.version);
    final bundled = release.bundledDart.nonNulls.toList()..sort();
    unreviewedDart.addAll(
      bundled.where((version) => !dartGuidanceData.containsKey(version)),
    );
    flutter.add({
      'version': release.version,
      'role': release.rangeRole,
      'status': findings == null ? 'review_unavailable' : 'reviewed_findings',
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

  final from = _exactDartEndpoint(releases.first.bundledDart);
  final to = _exactDartEndpoint(releases.last.bundledDart);
  final hasRange = from != null && to != null && from <= to;
  final bundled = releases.expand((row) => row.bundledDart.nonNulls).toSet();
  final indexedVersions = <String>[
    if (dartInventory != null && hasRange)
      for (final version in dartInventory.versions)
        if (version >= from && version <= to) version.toString(),
  ];
  final endpointGaps = <String>[
    if (dartInventory != null && hasRange)
      for (final endpoint in {from.toString(), to.toString()})
        if (!indexedVersions.contains(endpoint)) endpoint,
  ];
  final dart =
      dartGuidanceData.entries.where((entry) {
        if (bundled.contains(entry.key)) return true;
        if (!hasRange) return false;
        final version = Version.parse(entry.key);
        return version >= from && version <= to;
      }).toList()..sort(
        (left, right) =>
            Version.parse(left.key).compareTo(Version.parse(right.key)),
      );

  return {
    'status': flutter.length == missingFlutter.length && dart.isEmpty
        ? 'unknown'
        : 'partial',
    'flutter': flutter,
    'flutter_without_reviewed_findings': missingFlutter,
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
        'inventory_versions': indexedVersions,
        'inventory_endpoint_gaps': endpointGaps,
        'inventory_versions_without_reviewed_findings': indexedVersions
            .where((version) => !dartGuidanceData.containsKey(version))
            .toList(),
      },
      'versions': [
        for (final entry in dart)
          {
            'version': entry.key,
            'reported_in_flutter_archives': bundled.contains(entry.key),
            'findings': entry.value.map((finding) => finding.report()).toList(),
          },
      ],
      'bundled_versions_without_reviewed_findings': unreviewedDart.toList()
        ..sort(),
    },
    'limitations': [
      'The catalog includes reviewed official findings and source evidence.',
      'Complete Flutter and independent Dart guidance coverage needs review.',
      'Check project applicability before selecting changes.',
    ],
  };
}

Version? _exactDartEndpoint(Set<String?> versions) {
  if (versions.length != 1) return null;
  final version = versions.single;
  return version == null ? null : parseStableDartVersion(version);
}
