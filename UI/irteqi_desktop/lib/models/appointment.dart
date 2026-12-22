import 'enums.dart';
import 'json_helpers.dart';

class Appointment {
  Appointment({
    required this.id,
    required this.studentId,
    required this.studentName,
    this.studentImagePath,
    required this.teacherId,
    required this.teacherName,
    this.teacherImagePath,
    required this.typeName,
    required this.startAt,
    required this.endAt,
    required this.status,
    this.studentNote,
    this.teacherNote,
    this.cancelReason,
    this.cancelledById,
  });

  final int id, studentId, teacherId;
  final int? cancelledById;
  final String studentName, teacherName, typeName;
  final String? studentImagePath, teacherImagePath, studentNote, teacherNote, cancelReason;
  final DateTime startAt, endAt;
  final AppointmentStatus status;

  int get minutes => endAt.difference(startAt).inMinutes;

  bool get hasStarted => !DateTime.now().isBefore(startAt);

  /// Napomena uz termin: razlog i ko je otkazao, bilješka učitelja ili napomena učenika.
  String? get remark => switch (status) {
        AppointmentStatus.rejected => cancelReason == null ? null : 'Razlog: $cancelReason',
        AppointmentStatus.cancelled => cancelReason == null ? _cancelledBy : '$_cancelledBy: $cancelReason',
        AppointmentStatus.completed => teacherNote,
        _ => studentNote,
      };

  String get _cancelledBy => switch (cancelledById) {
        null => 'Otkazano',
        final id when id == studentId => 'Otkazao učenik',
        final id when id == teacherId => 'Otkazao učitelj',
        _ => 'Otkazao administrator',
      };

  factory Appointment.fromJson(Map<String, dynamic> json) => Appointment(
        id: json['id'],
        studentId: json['studentId'],
        studentName: json['studentName'],
        studentImagePath: json['studentImagePath'],
        teacherId: json['teacherId'],
        teacherName: json['teacherName'],
        teacherImagePath: json['teacherImagePath'],
        typeName: json['appointmentTypeName'],
        startAt: parseUtc(json['startAt']),
        endAt: parseUtc(json['endAt']),
        status: enumByName(AppointmentStatus.values, json['status']),
        studentNote: json['studentNote'],
        teacherNote: json['teacherNote'],
        cancelReason: json['cancelReason'],
        cancelledById: json['cancelledById'],
      );
}
