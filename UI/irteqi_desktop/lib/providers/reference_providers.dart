import '../models/reference.dart';
import 'api_client.dart';
import 'base_provider.dart';

/// Provideri za referentne podatke (padajuće liste i ekran „Referentni podaci“).

class CountryProvider extends BaseCrudProvider<Country> {
  CountryProvider(ApiClient api) : super(api, 'Countries');

  @override
  Country fromJson(Map<String, dynamic> json) => Country.fromJson(json);
}

class CityProvider extends BaseCrudProvider<City> {
  CityProvider(ApiClient api) : super(api, 'Cities');

  @override
  City fromJson(Map<String, dynamic> json) => City.fromJson(json);
}

class LevelProvider extends BaseCrudProvider<Level> {
  LevelProvider(ApiClient api) : super(api, 'Levels');

  @override
  Level fromJson(Map<String, dynamic> json) => Level.fromJson(json);
}

class MistakeTypeProvider extends BaseCrudProvider<MistakeType> {
  MistakeTypeProvider(ApiClient api) : super(api, 'MistakeTypes');

  @override
  MistakeType fromJson(Map<String, dynamic> json) => MistakeType.fromJson(json);
}

class AppointmentTypeProvider extends BaseCrudProvider<AppointmentType> {
  AppointmentTypeProvider(ApiClient api) : super(api, 'AppointmentTypes');

  @override
  AppointmentType fromJson(Map<String, dynamic> json) => AppointmentType.fromJson(json);
}

class ScheduleSlotProvider extends BaseCrudProvider<ScheduleSlot> {
  ScheduleSlotProvider(ApiClient api) : super(api, 'ScheduleSlots');

  @override
  ScheduleSlot fromJson(Map<String, dynamic> json) => ScheduleSlot.fromJson(json);
}

/// Sure se ne dodaju i ne brišu; mijenjaju se samo bosanski naziv i značenje.
class SurahProvider extends BaseProvider<Surah> {
  SurahProvider(ApiClient api) : super(api, 'Surahs');

  List<Surah>? _cache;

  @override
  Surah fromJson(Map<String, dynamic> json) => Surah.fromJson(json);

  /// Sve 114 sure za padajuću listu (učitaju se jednom).
  Future<List<Surah>> getCached() async => _cache ??= await getAll();

  Future<Surah> update(int id, Map<String, dynamic> request) async {
    final result = fromJson(await api.put('$endpoint/$id', body: request));
    _cache = null;
    notifyListeners();
    return result;
  }
}

class AyahProvider extends BaseProvider<Ayah> {
  AyahProvider(ApiClient api) : super(api, 'Ayahs');

  @override
  Ayah fromJson(Map<String, dynamic> json) => Ayah.fromJson(json);

  Future<List<Ayah>> getRange(int surahId, int from, int to) =>
      getAll(filter: {'surahId': surahId, 'ayahFrom': from, 'ayahTo': to});
}
