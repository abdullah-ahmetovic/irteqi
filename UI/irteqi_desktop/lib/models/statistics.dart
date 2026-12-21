import 'package:material_ui/material_ui.dart';

import 'json_helpers.dart';
import 'reference.dart';

class TeacherDashboard {
  TeacherDashboard({
    required this.pendingSubmissions,
    required this.todayAppointments,
    required this.activeStudents,
    required this.overdueTasks,
    required this.last14Days,
    this.averageGrade,
  });

  final int pendingSubmissions, todayAppointments, activeStudents, overdueTasks;
  final List<DailyActivity> last14Days;

  /// Prosječna ocjena predaja u zadnjih 14 dana.
  final double? averageGrade;

  factory TeacherDashboard.fromJson(Map<String, dynamic> json) => TeacherDashboard(
        pendingSubmissions: json['pendingSubmissions'],
        todayAppointments: json['todayAppointments'],
        activeStudents: json['activeStudents'],
        overdueTasks: json['overdueTasks'],
        last14Days: mapList(json['last14Days'], DailyActivity.fromJson),
        averageGrade: toDoubleOrNull(json['averageGrade']),
      );
}

class DailyActivity {
  DailyActivity({required this.date, required this.submissions, this.averageGrade});

  final DateTime date;
  final int submissions;
  final double? averageGrade;

  factory DailyActivity.fromJson(Map<String, dynamic> json) => DailyActivity(
        date: parseDate(json['date']),
        submissions: json['submissions'],
        averageGrade: toDoubleOrNull(json['averageGrade']),
      );
}

class AdminDashboard {
  AdminDashboard({
    required this.activeStudents,
    required this.teachers,
    required this.pendingEnrollments,
    required this.appointmentsThisWeek,
    required this.enrollmentsPerMonth,
  });

  final int activeStudents, teachers, pendingEnrollments, appointmentsThisWeek;
  final List<MonthlyCount> enrollmentsPerMonth;

  factory AdminDashboard.fromJson(Map<String, dynamic> json) => AdminDashboard(
        activeStudents: json['activeStudents'],
        teachers: json['teachers'],
        pendingEnrollments: json['pendingEnrollments'],
        appointmentsThisWeek: json['appointmentsThisWeek'],
        enrollmentsPerMonth: mapList(json['enrollmentsPerMonth'], MonthlyCount.fromJson),
      );
}

class MonthlyCount {
  MonthlyCount({required this.year, required this.month, required this.count});

  final int year, month, count;

  factory MonthlyCount.fromJson(Map<String, dynamic> json) =>
      MonthlyCount(year: json['year'], month: json['month'], count: json['count']);
}

/// Napredak učenika (desktop koristi ukupno naučeno i greške po tipu).
class StudentProgress {
  StudentProgress({required this.memorizedAyahs, required this.memorizedPercent, required this.mistakesByType});

  final int memorizedAyahs;
  final double memorizedPercent;
  final List<MistakeTypeCount> mistakesByType;

  factory StudentProgress.fromJson(Map<String, dynamic> json) => StudentProgress(
        memorizedAyahs: json['memorizedAyahs'],
        memorizedPercent: toDoubleOrNull(json['memorizedPercent'])!,
        mistakesByType: mapList(json['mistakesByType'], MistakeTypeCount.fromJson),
      );
}

class MistakeTypeCount {
  MistakeTypeCount({required this.name, required this.color, required this.count});

  final String name;
  final Color color;
  final int count;

  factory MistakeTypeCount.fromJson(Map<String, dynamic> json) =>
      MistakeTypeCount(name: json['name'], color: colorFromHex(json['colorHex']), count: json['count']);
}
