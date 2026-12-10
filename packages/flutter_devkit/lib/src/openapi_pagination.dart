part of 'contract_catalog.dart';

const _openApiPaginationKey = 'x-devkit-pagination';

Map<String, Object?>? _comparePagination(Map? before, Map? after) {
  if (sameProjectValue(before, after)) return null;
  final previous = before ?? const {'status': 'not_declared'};
  final current = after ?? const {'status': 'not_declared'};
  final partial =
      previous['status'] == 'partial' || current['status'] == 'partial';
  return {
    'status': partial ? 'partial' : 'observed',
    'before': previous,
    'after': current,
    if (!partial)
      'changed_fields': [
        for (final field in ['mode', 'position_parameter', 'size_parameter'])
          if (previous[field] != current[field]) field,
      ],
    'runtime': 'unverified',
  };
}

Map<String, Object?> _describePagination(
  Object? input,
  List<_ParameterEntry> effective, {
  required bool incompleteParameters,
}) {
  const modes = {'cursor', 'offset', 'page'};
  const keys = {'mode', 'position_parameter', 'size_parameter'};
  if (input is! Map ||
      input.length > keys.length ||
      !input.keys.every(keys.contains) ||
      !modes.contains(input['mode']) ||
      !_safePaginationParameter(input['position_parameter']) ||
      (input.containsKey('size_parameter') &&
          !_safePaginationParameter(input['size_parameter'])) ||
      input['position_parameter'] == input['size_parameter']) {
    return {
      'status': 'partial',
      'runtime': 'unverified',
      'diagnostics': ['invalid_pagination_declaration'],
    };
  }
  final queryNames = {
    for (final parameter in effective)
      if (parameter.key!.location == 'query') parameter.key!.name,
  };
  final position = input['position_parameter'] as String;
  final size = input['size_parameter'] as String?;
  final missing = [
    for (final name in [position, ?size])
      if (!queryNames.contains(name)) name,
  ];
  final diagnostics = [
    if (incompleteParameters) 'incomplete_parameter_inventory',
    if (missing.isNotEmpty && !incompleteParameters)
      'missing_pagination_query_parameter',
  ];
  return {
    'status': diagnostics.isEmpty ? 'observed' : 'partial',
    'mode': input['mode'],
    'position_parameter': position,
    if (size != null) 'size_parameter': size,
    if (missing.isNotEmpty && !incompleteParameters)
      'missing_query_parameters': missing,
    'runtime': 'unverified',
    'diagnostics': diagnostics,
  };
}

bool _safePaginationParameter(Object? value) =>
    value is String &&
    value.isNotEmpty &&
    value.length <= 128 &&
    !_unsafeParameterName.hasMatch(value) &&
    !containsRecognizedCredential(value);
