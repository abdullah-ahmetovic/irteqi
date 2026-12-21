import 'package:material_ui/material_ui.dart';

import 'enums.dart';
import 'json_helpers.dart';

/// „#C0392B“ → boja.
Color colorFromHex(String hex) => Color(0xFF000000 | int.parse(hex.substring(1), radix: 16));

class City {
  City({required this.id, required this.name, required this.countryName});
  final int id;
  final String name, countryName;

  factory City.fromJson(Map<String, dynamic> json) =>
      City(id: json['id'], name: json['name'], countryName: json['countryName']);
}

class Level {
  Level({required this.id, required this.name, this.description});
  final int id;
  final String name;
  final String? description;

  factory Level.fromJson(Map<String, dynamic> json) =>
      Level(id: json['id'], name: json['name'], description: json['description']);
}

class AppointmentType {
  AppointmentType({required this.id, required this.name, required this.defaultMinutes});
  final int id, defaultMinutes;
  final String name;

  factory AppointmentType.fromJson(Map<String, dynamic> json) =>
      AppointmentType(id: json['id'], name: json['name'], defaultMinutes: json['defaultMinutes']);
}

/// Dan u sedmici kad akademija ima termine (fiksni raspored).
class ScheduleSlot {
  ScheduleSlot({required this.day});
  final WeekDay day;

  factory ScheduleSlot.fromJson(Map<String, dynamic> json) =>
      ScheduleSlot(day: enumByName(WeekDay.values, json['dayOfWeek']));
}

class Surah {
  Surah({
    required this.id,
    required this.nameArabic,
    required this.nameBosnian,
    required this.meaning,
    required this.ayahCount,
    required this.revelationType,
  });

  final int id, ayahCount;
  final String nameArabic, nameBosnian, meaning, revelationType;

  factory Surah.fromJson(Map<String, dynamic> json) => Surah(
        id: json['id'],
        nameArabic: json['nameArabic'],
        nameBosnian: json['nameBosnian'],
        meaning: json['meaning'],
        ayahCount: json['ayahCount'],
        revelationType: json['revelationType'],
      );
}

class Ayah {
  Ayah({
    required this.id,
    required this.surahId,
    required this.number,
    required this.text,
    required this.juz,
    required this.page,
    required this.words,
  });

  final int id, surahId, number, juz, page;
  final String text;

  /// Ajet podijeljen na riječi — indeks riječi u listi je isti na API-ju i ovdje.
  final List<String> words;

  /// U izvornom tekstu Bismilla (4 riječi) stoji ispred prvog ajeta svake sure, osim El-Fatihe (gdje je
  /// ona prvi ajet) i Et-Tevbe (gdje je nema). Prikazuje se u zasebnom redu, kao u Mushafu.
  int get basmalaLength => number == 1 && surahId != 1 && surahId != 9 ? 4 : 0;

  /// „ajet 2, riječ 7“ odnosno „Bismilla, riječ 2“.
  String wordLabel(int index) =>
      index < basmalaLength ? 'Bismilla, riječ ${index + 1}' : 'ajet $number, riječ ${index - basmalaLength + 1}';

  factory Ayah.fromJson(Map<String, dynamic> json) => Ayah(
        id: json['id'],
        surahId: json['surahId'],
        number: json['numberInSurah'],
        text: json['arabicText'],
        juz: json['juzNumber'],
        page: json['pageNumber'],
        words: List<String>.from(json['words']),
      );
}
