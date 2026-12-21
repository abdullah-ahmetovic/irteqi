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
    required this.taskStatus,
    required this.surahId,
    required this.surahName,
    required this.ayahFrom,
    required this.ayahTo,
    this.review,
  });

  final int id, planTaskId, attemptNo, durationSeconds, surahId, ayahFrom, ayahTo;
  final String surahName;
  final String? studentNote;
  final DateTime submittedAt;
  final PlanTaskStatus taskStatus;
  final Review? review;

  factory Submission.fromJson(Map<String, dynamic> json) => Submission(
        id: json['id'],
        planTaskId: json['planTaskId'],
        attemptNo: json['attemptNo'],
        durationSeconds: json['durationSeconds'],
        studentNote: json['studentNote'],
        submittedAt: parseUtc(json['submittedAt']),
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
    required this.teacherId,
    required this.teacherName,
    this.teacherImagePath,
    required this.mistakes,
  });

  final int grade, teacherId;
  final ReviewOutcome outcome;
  final String? comment, teacherImagePath;
  final DateTime reviewedAt;
  final String teacherName;
  final List<Mistake> mistakes;

  factory Review.fromJson(Map<String, dynamic> json) => Review(
        grade: json['grade'],
        outcome: enumByName(ReviewOutcome.values, json['outcome']),
        comment: json['comment'],
        reviewedAt: parseUtc(json['reviewedAt']),
        teacherId: json['teacherId'],
        teacherName: json['teacherName'],
        teacherImagePath: json['teacherImagePath'],
        mistakes: mapList(json['mistakes'], Mistake.fromJson),
      );
}

/// Greška označena na jednoj riječi ajeta.
class Mistake {
  Mistake({
    required this.ayahId,
    required this.ayahNumber,
    required this.wordIndex,
    required this.typeName,
    required this.color,
    this.audioSecond,
    this.comment,
  });

  final int ayahId, ayahNumber, wordIndex;
  final String typeName;
  final Color color;
  final int? audioSecond;
  final String? comment;

  factory Mistake.fromJson(Map<String, dynamic> json) => Mistake(
        ayahId: json['ayahId'],
        ayahNumber: json['ayahNumber'],
        wordIndex: json['wordIndex'],
        typeName: json['mistakeTypeName'],
        color: colorFromHex(json['colorHex']),
        audioSecond: json['audioSecond'],
        comment: json['comment'],
      );
}
