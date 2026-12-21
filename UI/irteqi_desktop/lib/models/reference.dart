import 'package:material_ui/material_ui.dart';

import 'enums.dart';
import 'json_helpers.dart';

/// „#C0392B“ → boja.
Color colorFromHex(String hex) => Color(0xFF000000 | int.parse(hex.substring(1), radix: 16));

class Country {
  Country({required this.id, required this.name});
  final int id;
  final String name;

  factory Country.fromJson(Map<String, dynamic> json) => Country(id: json['id'], name: json['name']);
}

class City {
  City({required this.id, required this.name, required this.countryId, required this.countryName});
  final int id, countryId;
  final String name, countryName;

  factory City.fromJson(Map<String, dynamic> json) =>
      City(id: json['id'], name: json['name'], countryId: json['countryId'], countryName: json['countryName']);
}

class Level {
  Level({required this.id, required this.name, this.description});
  final int id;
  final String name;
  final String? description;

  factory Level.fromJson(Map<String, dynamic> json) =>
      Level(id: json['id'], name: json['name'], description: json['description']);
}

class MistakeType {
  MistakeType({required this.id, required this.name, this.description, required this.colorHex});
  final int id;
  final String name, colorHex;
  final String? description;

  Color get color => colorFromHex(colorHex);

  factory MistakeType.fromJson(Map<String, dynamic> json) =>
      MistakeType(id: json['id'], name: json['name'], description: json['description'], colorHex: json['colorHex']);
}

class AppointmentType {
  AppointmentType({required this.id, required this.name, required this.defaultMinutes});
  final int id, defaultMinutes;
  final String name;

  factory AppointmentType.fromJson(Map<String, dynamic> json) =>
      AppointmentType(id: json['id'], name: json['name'], defaultMinutes: json['defaultMinutes']);
}

/// Fiksni raspored akademije: dan, od–do i trajanje jednog termina.
class ScheduleSlot {
  ScheduleSlot({
    required this.id,
    required this.day,
    required this.startTime,
    required this.endTime,
    required this.slotMinutes,
  });

  final int id, slotMinutes;
  final WeekDay day;

  /// Vrijeme kao „HH:mm“ (lokalno vrijeme akademije).
  final String startTime, endTime;

  factory ScheduleSlot.fromJson(Map<String, dynamic> json) => ScheduleSlot(
        id: json['id'],
        day: enumByName(WeekDay.values, json['dayOfWeek']),
        startTime: (json['startTime'] as String).substring(0, 5),
        endTime: (json['endTime'] as String).substring(0, 5),
        slotMinutes: json['slotMinutes'],
      );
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
