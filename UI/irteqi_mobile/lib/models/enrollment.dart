import 'enums.dart';
import 'json_helpers.dart';

/// Zahtjev za upis sa upitnikom učenika.
class Enrollment {
  Enrollment({
    required this.id,
    required this.status,
    required this.createdAt,
    this.decidedAt,
    this.teacherId,
    this.teacherName,
    this.teacherImagePath,
    this.rejectionReason,
    this.profile,
  });

  final int id;
  final int? teacherId;
  final String? teacherName, teacherImagePath, rejectionReason;
  final EnrollmentStatus status;
  final DateTime createdAt;
  final DateTime? decidedAt;
  final StudentProfile? profile;

  factory Enrollment.fromJson(Map<String, dynamic> json) => Enrollment(
        id: json['id'],
        status: enumByName(EnrollmentStatus.values, json['status']),
        createdAt: parseUtc(json['createdAt']),
        decidedAt: parseUtcOrNull(json['decidedAt']),
        teacherId: json['assignedTeacherId'],
        teacherName: json['assignedTeacherName'],
        teacherImagePath: json['assignedTeacherImagePath'],
        rejectionReason: json['rejectionReason'],
        profile: json['profile'] == null ? null : StudentProfile.fromJson(json['profile']),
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

/// Dio sure koji je učenik naučio prije upisa.
class Segment {
  const Segment({required this.surahId, required this.surahName, required this.ayahFrom, required this.ayahTo});

  final int surahId, ayahFrom, ayahTo;
  final String surahName;

  Map<String, dynamic> toRequest() => {'surahId': surahId, 'ayahFrom': ayahFrom, 'ayahTo': ayahTo};
}
