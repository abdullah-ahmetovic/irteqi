import 'package:material_ui/material_ui.dart';

import 'enums.dart';
import 'json_helpers.dart';
import 'reference.dart';

/// Predaja (snimak) zadatka; review je popunjen kad je učitelj ocijeni.
class Submission {
  Submission({
    required this.id,
    required this.planTaskId,
    required this.attemptNo,
    required this.durationSeconds,
    this.studentNote,
    required this.submittedAt,
    required this.dueDate,
    required this.isLate,
    required this.studentId,
    required this.studentName,
    this.studentImagePath,
    required this.taskType,
    required this.taskStatus,
    required this.surahId,
    required this.surahName,
    required this.ayahFrom,
    required this.ayahTo,
    this.review,
  });

  final int id, planTaskId, attemptNo, durationSeconds, studentId, surahId, ayahFrom, ayahTo;
  final String studentName, surahName;
  final String? studentNote, studentImagePath;
  final DateTime submittedAt, dueDate;
  final bool isLate;
  final TaskType taskType;
  final PlanTaskStatus taskStatus;
  final Review? review;

  factory Submission.fromJson(Map<String, dynamic> json) => Submission(
        id: json['id'],
        planTaskId: json['planTaskId'],
        attemptNo: json['attemptNo'],
        durationSeconds: json['durationSeconds'],
        studentNote: json['studentNote'],
        submittedAt: parseUtc(json['submittedAt']),
        dueDate: parseDate(json['dueDate']),
        isLate: json['isLate'],
        studentId: json['studentId'],
        studentName: json['studentName'],
        studentImagePath: json['studentImagePath'],
        taskType: enumByName(TaskType.values, json['taskType']),
        taskStatus: enumByName(PlanTaskStatus.values, json['taskStatus']),
        surahId: json['surahId'],
        surahName: json['surahName'],
        ayahFrom: json['ayahFrom'],
        ayahTo: json['ayahTo'],
        review: json['review'] == null ? null : Review.fromJson(json['review']),
      );
}

class Review {
  Review({
    required this.grade,
    required this.outcome,
    this.comment,
    required this.reviewedAt,
    required this.teacherName,
    required this.mistakes,
  });

  final int grade;
  final ReviewOutcome outcome;
  final String? comment;
  final DateTime reviewedAt;
  final String teacherName;
  final List<Mistake> mistakes;

  factory Review.fromJson(Map<String, dynamic> json) => Review(
        grade: json['grade'],
        outcome: enumByName(ReviewOutcome.values, json['outcome']),
        comment: json['comment'],
        reviewedAt: parseUtc(json['reviewedAt']),
        teacherName: json['teacherName'],
        mistakes: mapList(json['mistakes'], Mistake.fromJson),
      );
}

/// Greška označena na jednoj riječi ajeta.
class Mistake {
  Mistake({
    required this.ayahId,
    required this.ayahNumber,
    required this.wordIndex,
    required this.typeId,
    required this.typeName,
    required this.color,
    this.audioSecond,
    this.comment,
  });

  final int ayahId, ayahNumber, wordIndex, typeId;
  final String typeName;
  final Color color;
  final int? audioSecond;
  final String? comment;

  factory Mistake.fromJson(Map<String, dynamic> json) => Mistake(
        ayahId: json['ayahId'],
        ayahNumber: json['ayahNumber'],
        wordIndex: json['wordIndex'],
        typeId: json['mistakeTypeId'],
        typeName: json['mistakeTypeName'],
        color: colorFromHex(json['colorHex']),
        audioSecond: json['audioSecond'],
        comment: json['comment'],
      );

  Map<String, dynamic> toRequest() => {
        'ayahId': ayahId,
        'wordIndex': wordIndex,
        'mistakeTypeId': typeId,
        'audioSecond': audioSecond,
        'comment': comment,
      };
}
