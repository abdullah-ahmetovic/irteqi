import 'package:material_ui/material_ui.dart';

import 'json_helpers.dart';
import 'reference.dart';

/// Napredak učenika: naučeno po džuzevima i surama, ocjene po sedmicama i greške po tipu.
class StudentProgress {
  StudentProgress({
    required this.memorizedAyahs,
    required this.memorizedPercent,
    required this.surahsCompletedThisMonth,
    required this.juzs,
    required this.surahs,
    required this.weeklyGrades,
    required this.mistakesByType,
  });

  final int memorizedAyahs, surahsCompletedThisMonth;
  final double memorizedPercent;
  final List<JuzProgress> juzs;
  final List<SurahProgress> surahs;
  final List<WeeklyGrade> weeklyGrades;
  final List<MistakeTypeCount> mistakesByType;

  factory StudentProgress.fromJson(Map<String, dynamic> json) => StudentProgress(
        memorizedAyahs: json['memorizedAyahs'],
        memorizedPercent: toDoubleOrNull(json['memorizedPercent'])!,
        surahsCompletedThisMonth: json['surahsCompletedThisMonth'],
        juzs: mapList(json['juzs'], JuzProgress.fromJson),
        surahs: mapList(json['surahs'], SurahProgress.fromJson),
        weeklyGrades: mapList(json['weeklyGrades'], WeeklyGrade.fromJson),
        mistakesByType: mapList(json['mistakesByType'], MistakeTypeCount.fromJson),
      );
}

class JuzProgress {
  JuzProgress({required this.juz, required this.totalAyahs, required this.memorizedAyahs});

  final int juz, totalAyahs, memorizedAyahs;

  factory JuzProgress.fromJson(Map<String, dynamic> json) =>
      JuzProgress(juz: json['juz'], totalAyahs: json['totalAyahs'], memorizedAyahs: json['memorizedAyahs']);
}

class SurahProgress {
  SurahProgress({required this.surahId, required this.name, required this.ayahCount, required this.memorizedAyahs, required this.status});

  final int surahId, ayahCount, memorizedAyahs;
  final String name, status;

  bool get isMemorized => memorizedAyahs == ayahCount;

  factory SurahProgress.fromJson(Map<String, dynamic> json) => SurahProgress(
        surahId: json['surahId'],
        name: json['surahName'],
        ayahCount: json['ayahCount'],
        memorizedAyahs: json['memorizedAyahs'],
        status: json['status'],
      );
}

class WeeklyGrade {
  WeeklyGrade({required this.weekStart, this.averageGrade});

  final DateTime weekStart;
  final double? averageGrade;

  factory WeeklyGrade.fromJson(Map<String, dynamic> json) =>
      WeeklyGrade(weekStart: parseDate(json['weekStart']), averageGrade: toDoubleOrNull(json['averageGrade']));
}

class MistakeTypeCount {
  MistakeTypeCount({required this.name, required this.color, required this.count});

  final String name;
  final Color color;
  final int count;

  factory MistakeTypeCount.fromJson(Map<String, dynamic> json) =>
      MistakeTypeCount(name: json['name'], color: colorFromHex(json['colorHex']), count: json['count']);
}
