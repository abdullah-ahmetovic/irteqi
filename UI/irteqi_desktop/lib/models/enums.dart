import 'package:material_ui/material_ui.dart';

/// Boje oznake statusa (pozadina i tekst) — iste za isti smisao u cijeloj aplikaciji.
class StatusColors {
  const StatusColors(this.background, this.foreground);
  final Color background, foreground;

  static const waiting = StatusColors(Color(0xFFFEF3C7), Color(0xFF92400E));
  static const confirmed = StatusColors(Color(0xFFDBEAFE), Color(0xFF1E40AF));
  static const done = StatusColors(Color(0xFFDCFCE7), Color(0xFF166534));
  static const returned = StatusColors(Color(0xFFFFEDD5), Color(0xFF9A3412));
  static const rejected = StatusColors(Color(0xFFFEE2E2), Color(0xFF991B1B));
  static const cancelled = StatusColors(Color(0xFFE5E7EB), Color(0xFF374151));
  static const submitted = StatusColors(Color(0xFFE0E7FF), Color(0xFF3730A3));
  static const neutral = StatusColors(Color(0xFFEEF2F0), Color(0xFF5F6E68));
}

enum EnrollmentStatus {
  pending('Na čekanju', StatusColors.waiting),
  confirmed('Potvrđen', StatusColors.confirmed),
  rejected('Odbijen', StatusColors.rejected),
  cancelled('Povučen', StatusColors.cancelled),
  completed('Završen', StatusColors.done);

  const EnrollmentStatus(this.label, this.colors);
  final String label;
  final StatusColors colors;
}

enum PlanTaskStatus {
  pending('Na čekanju', StatusColors.waiting),
  submitted('Predan', StatusColors.submitted),
  completed('Završen', StatusColors.done),
  returned('Vraćen', StatusColors.returned),
  cancelled('Otkazan', StatusColors.cancelled);

  const PlanTaskStatus(this.label, this.colors);
  final String label;
  final StatusColors colors;
}

enum AppointmentStatus {
  pending('Na čekanju', StatusColors.waiting),
  confirmed('Potvrđen', StatusColors.confirmed),
  rejected('Odbijen', StatusColors.rejected),
  cancelled('Otkazan', StatusColors.cancelled),
  completed('Održan', StatusColors.done);

  const AppointmentStatus(this.label, this.colors);
  final String label;
  final StatusColors colors;
}

enum TaskType {
  newMaterial('Novo gradivo', Icons.add),
  revision('Ponavljanje', Icons.repeat);

  const TaskType(this.label, this.icon);
  final String label;
  final IconData icon;
}

enum StudyGoal {
  wholeQuran("Cijeli Kur'an"),
  juzAmma('Amme džuz'),
  selectedSurahs('Odabrane sure');

  const StudyGoal(this.label);
  final String label;
}

enum ReviewOutcome { approved, returned }

enum NotificationType {
  enrollment(Icons.how_to_reg_outlined),
  task(Icons.assignment_outlined),
  submission(Icons.mic_none),
  appointment(Icons.calendar_today_outlined),
  news(Icons.campaign_outlined),
  system(Icons.info_outline);

  const NotificationType(this.icon);
  final IconData icon;
}

/// Na koji zapis vodi notifikacija.
enum LinkEntityType { enrollment, task, appointment }

/// Dan u sedmici kako ga šalje API (DayOfWeek kao tekst).
enum WeekDay {
  monday('Ponedjeljak'),
  tuesday('Utorak'),
  wednesday('Srijeda'),
  thursday('Četvrtak'),
  friday('Petak'),
  saturday('Subota'),
  sunday('Nedjelja');

  const WeekDay(this.label);
  final String label;
}

/// Nazivi uloga na API-ju.
class Roles {
  static const admin = 'Admin';
  static const teacher = 'Teacher';
  static const student = 'Student';

  static String label(String role) => switch (role) {
        admin => 'Administrator',
        teacher => 'Učitelj',
        student => 'Učenik',
        _ => role,
      };
}
