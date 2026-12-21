import 'enums.dart';
import 'json_helpers.dart';

/// Red u listi „Moji učenici“ i zaglavlje profila učenika.
class StudentOverview {
  StudentOverview({
    required this.id,
    required this.fullName,
    this.imagePath,
    required this.levelName,
    required this.goal,
    this.goalNote,
    required this.dailyMinutes,
    required this.dateOfBirth,
    this.cityName,
    this.teacherName,
    required this.enrolledAt,
    required this.memorizedAyahs,
    required this.memorizedPercent,
    this.lastActivityAt,
    this.averageGrade30Days,
    required this.openTasks,
    required this.overdueTasks,
  });

  final int id, memorizedAyahs, openTasks, overdueTasks, dailyMinutes;
  final String fullName, levelName;
  final String? imagePath, teacherName, goalNote, cityName;
  final StudyGoal goal;
  final DateTime enrolledAt, dateOfBirth;
  final DateTime? lastActivityAt;
  final double memorizedPercent;
  final double? averageGrade30Days;

  bool get isInactive => lastActivityAt == null || DateTime.now().difference(lastActivityAt!).inDays >= 7;

  factory StudentOverview.fromJson(Map<String, dynamic> json) => StudentOverview(
        id: json['id'],
        fullName: json['fullName'],
        imagePath: json['imagePath'],
        levelName: json['levelName'],
        goal: enumByName(StudyGoal.values, json['goal']),
        goalNote: json['goalNote'],
        dailyMinutes: json['dailyMinutes'],
        dateOfBirth: parseDate(json['dateOfBirth']),
        cityName: json['cityName'],
        teacherName: json['teacherName'],
        enrolledAt: parseUtc(json['enrolledAt']),
        memorizedAyahs: json['memorizedAyahs'],
        memorizedPercent: toDoubleOrNull(json['memorizedPercent'])!,
        lastActivityAt: parseUtcOrNull(json['lastActivityAt']),
        averageGrade30Days: toDoubleOrNull(json['averageGrade30Days']),
        openTasks: json['openTasks'],
        overdueTasks: json['overdueTasks'],
      );
}

class MemorizedSegment {
  MemorizedSegment({
    required this.id,
    required this.surahId,
    required this.surahName,
    required this.ayahFrom,
    required this.ayahTo,
    required this.memorizedAt,
    required this.intervalDays,
    this.lastRevisedAt,
    this.nextDueDate,
  });

  final int id, surahId, ayahFrom, ayahTo, intervalDays;
  final String surahName;
  final DateTime memorizedAt;
  final DateTime? lastRevisedAt, nextDueDate;

  factory MemorizedSegment.fromJson(Map<String, dynamic> json) => MemorizedSegment(
        id: json['id'],
        surahId: json['surahId'],
        surahName: json['surahName'],
        ayahFrom: json['ayahFrom'],
        ayahTo: json['ayahTo'],
        memorizedAt: parseUtc(json['memorizedAt']),
        intervalDays: json['intervalDays'],
        lastRevisedAt: parseUtcOrNull(json['lastRevisedAt']),
        nextDueDate: parseDateOrNull(json['nextDueDate']),
      );
}

/// Prijedlog sistema za ponavljanje, sa objašnjenjem zašto.
class Recommendation {
  Recommendation({
    required this.memorizedSegmentId,
    required this.surahId,
    required this.surahName,
    required this.ayahFrom,
    required this.ayahTo,
    required this.priority,
    required this.explanations,
  });

  final int memorizedSegmentId, surahId, ayahFrom, ayahTo;
  final String surahName;
  final double priority;
  final List<String> explanations;

  factory Recommendation.fromJson(Map<String, dynamic> json) => Recommendation(
        memorizedSegmentId: json['memorizedSegmentId'],
        surahId: json['surahId'],
        surahName: json['surahName'],
        ayahFrom: json['ayahFrom'],
        ayahTo: json['ayahTo'],
        priority: toDoubleOrNull(json['priority'])!,
        explanations: List<String>.from(json['explanations']),
      );
}

class Recommendations {
  Recommendations({this.message, required this.items});

  /// Poruka kad nema prijedloga (npr. učenik još nema naučenog gradiva).
  final String? message;
  final List<Recommendation> items;

  factory Recommendations.fromJson(Map<String, dynamic> json) =>
      Recommendations(message: json['message'], items: mapList(json['items'], Recommendation.fromJson));
}
