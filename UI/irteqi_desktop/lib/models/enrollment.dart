import 'enums.dart';
import 'json_helpers.dart';

/// Zahtjev za upis sa upitnikom učenika i prijavljenim gradivom.
class Enrollment {
  Enrollment({
    required this.id,
    required this.studentId,
    required this.studentName,
    required this.studentEmail,
    this.studentImagePath,
    this.cityName,
    required this.status,
    this.note,
    required this.createdAt,
    this.decidedAt,
    this.decidedByName,
    this.assignedTeacherName,
    this.rejectionReason,
    this.profile,
    required this.priorSegments,
  });

  final int id, studentId;
  final String studentName, studentEmail;
  final String? studentImagePath, cityName, note, decidedByName, assignedTeacherName, rejectionReason;
  final EnrollmentStatus status;
  final DateTime createdAt;
  final DateTime? decidedAt;
  final StudentProfile? profile;
  final List<Segment> priorSegments;

  factory Enrollment.fromJson(Map<String, dynamic> json) => Enrollment(
        id: json['id'],
        studentId: json['studentId'],
        studentName: json['studentName'],
        studentEmail: json['studentEmail'],
        studentImagePath: json['studentImagePath'],
        cityName: json['cityName'],
        status: enumByName(EnrollmentStatus.values, json['status']),
        note: json['note'],
        createdAt: parseUtc(json['createdAt']),
        decidedAt: parseUtcOrNull(json['decidedAt']),
        decidedByName: json['decidedByName'],
        assignedTeacherName: json['assignedTeacherName'],
        rejectionReason: json['rejectionReason'],
        profile: json['profile'] == null ? null : StudentProfile.fromJson(json['profile']),
        priorSegments: mapList(json['priorSegments'], Segment.fromJson),
      );
}

class StudentProfile {
  StudentProfile({
    required this.dateOfBirth,
    required this.levelName,
    required this.goal,
    this.goalNote,
    required this.dailyMinutes,
  });

  final DateTime dateOfBirth;
  final String levelName;
  final StudyGoal goal;
  final String? goalNote;
  final int dailyMinutes;

  factory StudentProfile.fromJson(Map<String, dynamic> json) => StudentProfile(
        dateOfBirth: parseDate(json['dateOfBirth']),
        levelName: json['levelName'],
        goal: enumByName(StudyGoal.values, json['goal']),
        goalNote: json['goalNote'],
        dailyMinutes: json['dailyMinutes'],
      );
}

/// Dio sure (raspon ajeta).
class Segment {
  Segment({required this.surahId, required this.surahName, required this.ayahFrom, required this.ayahTo});

  final int surahId, ayahFrom, ayahTo;
  final String surahName;

  factory Segment.fromJson(Map<String, dynamic> json) => Segment(
        surahId: json['surahId'],
        surahName: json['surahName'],
        ayahFrom: json['ayahFrom'],
        ayahTo: json['ayahTo'],
      );
}
