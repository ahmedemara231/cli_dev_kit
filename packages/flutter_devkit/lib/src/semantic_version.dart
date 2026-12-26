import 'package:pub_semver/pub_semver.dart';

import 'security.dart';

/// Recognizes exact Semantic Versioning labels used in local catalogs.
bool isExactSemanticVersion(String value) =>
    _semver.stringMatch(value) == value;

/// Validates bounded SDK constraint text before it can appear in a report.
({String text, VersionConstraint constraint})? parseBoundedSdkConstraint(
  Object? value,
) {
  if (value is! String || value.length > 256) return null;
  final text = value.trim().replaceAll(_constraintWhitespace, ' ');
  if (!_constraintText.hasMatch(text) || containsRecognizedCredential(text)) {
    return null;
  }
  try {
    return (text: text, constraint: VersionConstraint.parse(text));
  } on FormatException {
    return null;
  }
}

final _constraintText = RegExp(r'^[ A-Za-z0-9.+^<>=-]+(?![\s\S])');
final _constraintWhitespace = RegExp(r'\s+');
const _prereleaseIdentifier = r'(?:0|[1-9][0-9]*|[0-9]*[A-Za-z-][0-9A-Za-z-]*)';
final _semver = RegExp(
  r'^(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)'
  '(?:-$_prereleaseIdentifier(?:\\.$_prereleaseIdentifier)*)?'
  r'(?:\+[0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*)?$',
);
