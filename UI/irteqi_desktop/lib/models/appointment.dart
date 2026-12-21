import 'enums.dart';
import 'json_helpers.dart';

class Appointment {
  Appointment({
    required this.id,
    required this.studentId,
    required this.studentName,
    this.studentImagePath,
    required this.teacherName,
    required this.typeName,
    required this.startAt,
    required this.endAt,
    required this.status,
    this.studentNote,
    this.teacherNote,
    this.cancelReason,
  });

  final int id, studentId;
  final String studentName, teacherName, typeName;
  final String? studentImagePath, studentNote, teacherNote, cancelReason;
  final DateTime startAt, endAt;
  final AppointmentStatus status;

  int get minutes => endAt.difference(startAt).inMinutes;

  bool get hasStarted => !DateTime.now().isBefore(startAt);

  factory Appointment.fromJson(Map<String, dynamic> json) => Appointment(
        id: json['id'],
        studentId: json['studentId'],
        studentName: json['studentName'],
        studentImagePath: json['studentImagePath'],
        teacherName: json['teacherName'],
        typeName: json['appointmentTypeName'],
        startAt: parseUtc(json['startAt']),
        endAt: parseUtc(json['endAt']),
        status: enumByName(AppointmentStatus.values, json['status']),
        studentNote: json['studentNote'],
        teacherNote: json['teacherNote'],
        cancelReason: json['cancelReason'],
      );
}
