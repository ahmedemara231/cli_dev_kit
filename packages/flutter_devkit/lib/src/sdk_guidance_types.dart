final class SdkGuidanceSource {
  const SdkGuidanceSource({
    required this.url,
    required this.retrievedOn,
    required this.sha256,
  });

  final String url;
  final String retrievedOn;
  final String sha256;
}

typedef SdkSourceLineReview = ({
  SdkGuidanceSource source,
  int headingLine,
  Map<String, List<int>> findings,
  List<int> structuralLines,
});

final class SdkGuidanceFinding {
  const SdkGuidanceFinding({
    required this.id,
    required this.category,
    required this.summary,
    required this.source,
    required this.section,
  });

  final String id;
  final String category;
  final String summary;
  final SdkGuidanceSource source;
  final String section;

  Map<String, Object?> report() => {
    'id': id,
    'category': category,
    'summary': summary,
    'project_applicability': 'unverified',
    'source': {
      'url': source.url,
      'retrieved_on': source.retrievedOn,
      'sha256': source.sha256,
      'section': section,
    },
  };
}
