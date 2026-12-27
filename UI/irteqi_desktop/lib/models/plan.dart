import 'enums.dart';
import 'json_helpers.dart';

class Plan {
  Plan({
    required this.id,
    required this.studentId,
    required this.studentName,
    required this.title,
    required this.startDate,
    required this.endDate,
    this.note,
    required this.isArchived,
    required this.taskCount,
    required this.completedTaskCount,
  });

  final int id, studentId, taskCount, completedTaskCount;
  final String studentName, title;
  final DateTime startDate, endDate;
  final String? note;
  final bool isArchived;

  /// Period plana je istekao, pa se novi zadatak ne može dodati dok se plan ne produži.
  bool get hasEnded {
    final now = DateTime.now();
    return endDate.isBefore(DateTime(now.year, now.month, now.day));
  }

  factory Plan.fromJson(Map<String, dynamic> json) => Plan(
        id: json['id'],
        studentId: json['studentId'],
        studentName: json['studentName'],
        title: json['title'],
        startDate: parseDate(json['startDate']),
        endDate: parseDate(json['endDate']),
        note: json['note'],
        isArchived: json['isArchived'],
        taskCount: json['taskCount'],
        completedTaskCount: json['completedTaskCount'],
      );
}

class PlanTask {
  PlanTask({
    required this.id,
    required this.studentId,
    required this.studentName,
    this.studentImagePath,
    required this.type,
    required this.surahId,
    required this.surahName,
    required this.ayahFrom,
    required this.ayahTo,
    required this.dueDate,
    required this.isOverdue,
    this.instructions,
    required this.status,
    this.cancelReason,
    required this.submissionCount,
  });

  final int id, studentId, surahId, ayahFrom, ayahTo, submissionCount;
  final TaskType type;
  final PlanTaskStatus status;
  final String studentName, surahName;
  final String? studentImagePath, instructions, cancelReason;
  final DateTime dueDate;
  final bool isOverdue;

  factory PlanTask.fromJson(Map<String, dynamic> json) => PlanTask(
        id: json['id'],
        studentId: json['studentId'],
        studentName: json['studentName'],
        studentImagePath: json['studentImagePath'],
        type: enumByName(TaskType.values, json['type']),
        surahId: json['surahId'],
        surahName: json['surahName'],
        ayahFrom: json['ayahFrom'],
        ayahTo: json['ayahTo'],
        dueDate: parseDate(json['dueDate']),
        isOverdue: json['isOverdue'],
        instructions: json['instructions'],
        status: enumByName(PlanTaskStatus.values, json['status']),
        cancelReason: json['cancelReason'],
        submissionCount: json['submissionCount'],
      );
}

/// Prvi dio sure koji učenik još nije naučio i koji mu nije zadan — samo pomoć pri unosu.
class NextMaterial {
  NextMaterial({required this.surahId, required this.surahName, required this.ayahFrom, required this.ayahTo});

  final int surahId, ayahFrom, ayahTo;
  final String surahName;

  factory NextMaterial.fromJson(Map<String, dynamic> json) => NextMaterial(
        surahId: json['surahId'],
        surahName: json['surahName'],
        ayahFrom: json['ayahFrom'],
        ayahTo: json['ayahTo'],
      );
}
