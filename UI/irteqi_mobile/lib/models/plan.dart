import '../utils/formatters.dart';
import 'enums.dart';
import 'json_helpers.dart';

/// Aktivni plan učenika.
class Plan {
  Plan({
    required this.id,
    required this.teacherName,
    required this.title,
    required this.startDate,
    required this.endDate,
    this.note,
    required this.taskCount,
    required this.completedTaskCount,
  });

  final int id, taskCount, completedTaskCount;
  final String teacherName, title;
  final DateTime startDate, endDate;
  final String? note;

  factory Plan.fromJson(Map<String, dynamic> json) => Plan(
        id: json['id'],
        teacherName: json['teacherName'],
        title: json['title'],
        startDate: parseDate(json['startDate']),
        endDate: parseDate(json['endDate']),
        note: json['note'],
        taskCount: json['taskCount'],
        completedTaskCount: json['completedTaskCount'],
      );
}

/// Zadatak iz plana: novo gradivo ili ponavljanje.
class PlanTask {
  PlanTask({
    required this.id,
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
    required this.teacherName,
    this.completedAt,
    this.lastSubmittedAt,
    this.lastGrade,
  });

  final int id, surahId, ayahFrom, ayahTo, submissionCount;
  final TaskType type;
  final PlanTaskStatus status;
  final String surahName, teacherName;
  final String? instructions, cancelReason;
  final DateTime dueDate;
  final bool isOverdue;
  final DateTime? completedAt;

  /// Zadnja predaja ovog zadatka i njena ocjena (null dok nije pregledana).
  final DateTime? lastSubmittedAt;
  final int? lastGrade;

  /// Snimak se predaje samo dok zadatak čeka na učenika.
  bool get canSubmit => status == PlanTaskStatus.pending || status == PlanTaskStatus.returned;

  /// Npr. „El-Mulk 1–15“.
  String get range => '$surahName ${Fmt.ayahRange(ayahFrom, ayahTo)}';

  factory PlanTask.fromJson(Map<String, dynamic> json) => PlanTask(
        id: json['id'],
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
        teacherName: json['teacherName'],
        completedAt: parseUtcOrNull(json['completedAt']),
        lastSubmittedAt: parseUtcOrNull(json['lastSubmittedAt']),
        lastGrade: json['lastGrade'],
      );
}
