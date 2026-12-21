/// Jedna stranica rezultata i ukupan broj zapisa (PagedResult na API-ju).
class SearchResult<T> {
  const SearchResult(this.items, this.count);

  final List<T> items;
  final int count;
}

/// API vraća datume i vremena u UTC-u; prikazuju se u lokalnom vremenu računara.
DateTime parseUtc(String value) {
  final hasZone = value.endsWith('Z') || RegExp(r'[+-]\d{2}:\d{2}$').hasMatch(value);
  return DateTime.parse(hasZone ? value : '${value}Z').toLocal();
}

DateTime? parseUtcOrNull(Object? value) => value == null ? null : parseUtc(value as String);

/// DateOnly sa API-ja (npr. „2026-10-17“) — datum bez vremenske zone.
DateTime parseDate(String value) => DateTime.parse(value);

DateTime? parseDateOrNull(Object? value) => value == null ? null : parseDate(value as String);

/// Vrijednost enuma po nazivu koji šalje API (npr. „NewMaterial“ → TaskType.newMaterial).
T enumByName<T extends Enum>(List<T> values, Object? name) =>
    values.firstWhere((v) => v.name.toLowerCase() == (name as String).toLowerCase());

/// Naziv enuma za API: newMaterial → „NewMaterial“.
extension EnumApiName on Enum {
  String get apiName => name[0].toUpperCase() + name.substring(1);
}

List<T> mapList<T>(Object? json, T Function(Map<String, dynamic>) fromJson) =>
    (json as List? ?? const []).map((e) => fromJson(e as Map<String, dynamic>)).toList();

double? toDoubleOrNull(Object? value) => (value as num?)?.toDouble();
