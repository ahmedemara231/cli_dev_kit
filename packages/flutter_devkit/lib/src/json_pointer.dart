/// Returns the decoded tokens of a document-local JSON pointer fragment.
List<String>? localJsonPointerTokens(String reference) {
  if (!reference.startsWith('#/')) return null;
  final String pointer;
  try {
    pointer = Uri.decodeComponent(reference.substring(1));
  } on ArgumentError {
    return null;
  } on FormatException {
    return null;
  }
  final tokens = pointer.substring(1).split('/');
  if (tokens.any(_invalidEscape.hasMatch)) return null;
  return tokens
      .map((token) => token.replaceAll('~1', '/').replaceAll('~0', '~'))
      .toList();
}

final _invalidEscape = RegExp(r'~(?:[^01]|$)');
