import 'enums.dart';
import 'json_helpers.dart';

/// Termin preslušavanja ili ispita kod učitelja.
class Appointment {
  Appointment({
    required this.id,
    required this.studentId,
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
    required this.canCancel,
  });

  final int id, studentId, teacherId;
  final int? cancelledById;
  final String teacherName, typeName;
  final String? teacherImagePath, studentNote, teacherNote, cancelReason;
  final DateTime startAt, endAt;
  final AppointmentStatus status;

  /// Učenik može otkazati najkasnije 2 sata prije početka (provjerava API).
  final bool canCancel;

  int get minutes => endAt.difference(startAt).inMinutes;

  /// Uz razlog piše i ko je otkazao termin.
  String get reasonLabel => switch (cancelledById) {
        _ when status == AppointmentStatus.rejected => 'Razlog odbijanja',
        null => 'Razlog',
        final id when id == studentId => 'Otkazali ste. Razlog',
        final id when id == teacherId => 'Otkazao učitelj. Razlog',
        _ => 'Otkazao administrator. Razlog',
      };

  bool get isActive => status == AppointmentStatus.pending || status == AppointmentStatus.confirmed;

  factory Appointment.fromJson(Map<String, dynamic> json) => Appointment(
        id: json['id'],
        studentId: json['studentId'],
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
        canCancel: json['canStudentCancel'],
      );
}

/// Slobodan termin učitelja za odabrani dan.
class FreeSlot {
  FreeSlot({required this.startAt, required this.time});

  final DateTime startAt;

  /// Vrijeme akademije za prikaz, npr. „17:20“.
  final String time;

  factory FreeSlot.fromJson(Map<String, dynamic> json) =>
      FreeSlot(startAt: parseUtc(json['startAt']), time: json['localTime']);
}
