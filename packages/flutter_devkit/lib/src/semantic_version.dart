/// Recognizes exact Semantic Versioning labels used in local catalogs.
bool isExactSemanticVersion(String value) =>
    _semver.stringMatch(value) == value;

const _prereleaseIdentifier = r'(?:0|[1-9][0-9]*|[0-9]*[A-Za-z-][0-9A-Za-z-]*)';
final _semver = RegExp(
  r'^(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)'
  '(?:-$_prereleaseIdentifier(?:\\.$_prereleaseIdentifier)*)?'
  r'(?:\+[0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*)?$',
);
