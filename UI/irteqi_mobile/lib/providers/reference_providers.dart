import '../models/reference.dart';
import 'api_client.dart';
import 'base_provider.dart';

/// Provideri za referentne podatke (padajuće liste i kur'anski tekst).

class CityProvider extends BaseProvider<City> {
  CityProvider(ApiClient api) : super(api, 'Cities');

  @override
  City fromJson(Map<String, dynamic> json) => City.fromJson(json);
}

class LevelProvider extends BaseProvider<Level> {
  LevelProvider(ApiClient api) : super(api, 'Levels');

  @override
  Level fromJson(Map<String, dynamic> json) => Level.fromJson(json);
}

class AppointmentTypeProvider extends BaseProvider<AppointmentType> {
  AppointmentTypeProvider(ApiClient api) : super(api, 'AppointmentTypes');

  @override
  AppointmentType fromJson(Map<String, dynamic> json) => AppointmentType.fromJson(json);
}

class ScheduleSlotProvider extends BaseProvider<ScheduleSlot> {
  ScheduleSlotProvider(ApiClient api) : super(api, 'ScheduleSlots');

  @override
  ScheduleSlot fromJson(Map<String, dynamic> json) => ScheduleSlot.fromJson(json);
}

class SurahProvider extends BaseProvider<Surah> {
  SurahProvider(ApiClient api) : super(api, 'Surahs');

  List<Surah>? _cache;

  @override
  Surah fromJson(Map<String, dynamic> json) => Surah.fromJson(json);

  /// Sve 114 sure za padajuću listu (učitaju se jednom).
  Future<List<Surah>> getCached() async => _cache ??= await getAll();
}

class AyahProvider extends BaseProvider<Ayah> {
  AyahProvider(ApiClient api) : super(api, 'Ayahs');

  @override
  Ayah fromJson(Map<String, dynamic> json) => Ayah.fromJson(json);

  Future<List<Ayah>> getRange(int surahId, int from, int to) =>
      getAll(filter: {'surahId': surahId, 'ayahFrom': from, 'ayahTo': to});
}
