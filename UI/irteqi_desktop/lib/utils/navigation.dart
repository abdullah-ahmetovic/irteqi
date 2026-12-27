import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/enums.dart';
import '../models/news.dart';
import '../providers/api_client.dart';
import '../providers/auth_provider.dart';
import '../providers/process_providers.dart';
import '../screens/appointments_screen.dart';
import '../screens/enrollments_screen.dart';
import '../screens/home_screen.dart';
import '../screens/news_screen.dart';
import '../screens/notifications_screen.dart';
import '../screens/reference_data_screen.dart';
import '../screens/reports_screen.dart';
import '../screens/student_profile_screen.dart';
import '../screens/students_screen.dart';
import '../screens/submission_review_screen.dart';
import '../screens/submissions_screen.dart';
import '../screens/users_screen.dart';
import '../widgets/dialogs.dart';

/// Stavke menija i ekrani na koje vode.
enum AppSection {
  home('Početna', Icons.home_outlined, HomeScreen()),
  students('Moji učenici', Icons.people_outline, StudentsScreen()),
  submissions('Predaje na čekanju', Icons.inbox_outlined, SubmissionsScreen()),
  appointments('Termini', Icons.calendar_today_outlined, AppointmentsScreen()),
  enrollments('Zahtjevi za upis', Icons.how_to_reg_outlined, EnrollmentsScreen()),
  users('Korisnici', Icons.people_outline, UsersScreen()),
  news('Obavijesti', Icons.image_outlined, NewsScreen()),
  reference('Referentni podaci', Icons.storage_outlined, ReferenceDataScreen()),
  reports('Izvještaji', Icons.description_outlined, ReportsScreen()),
  notifications('Notifikacije', Icons.notifications_none, NotificationsScreen());

  const AppSection(this.label, this.icon, this.screen);
  final String label;
  final IconData icon;
  final Widget screen;

  static const teacher = [home, students, submissions, appointments, reports];
  static const admin = [home, enrollments, users, news, reference, reports];
}

/// Prelaz na drugi ekran bez animacije (kao u desktop programima).
Route<T> appRoute<T>(Widget screen) => PageRouteBuilder<T>(
      pageBuilder: (_, _, _) => screen,
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
    );

/// Otvoreni ekrani koji mogu imati nesačuvan unos (pregled predaje); svaki prijavi svoju provjeru.
final unsavedChecks = <bool Function()>{};

bool get hasUnsavedReview => unsavedChecks.any((isUnsaved) => isUnsaved());

/// Pita prije nego što se započeti pregled izgubi; true znači da se ekran smije zatvoriti.
Future<bool> confirmDiscardReview(BuildContext context) => confirmAction(
      context,
      title: 'Pregled nije poslan',
      message: 'Započeli ste pregled predaje, ali ga niste poslali. Ako izađete, ocjena, komentar i označene greške će biti izgubljeni.',
      confirmLabel: 'Odbaci pregled',
      danger: true,
      onConfirm: () async {},
    );

/// Otvara stavku menija; prethodni ekrani se zatvaraju.
Future<void> openSection(BuildContext context, AppSection section) => openScreen(context, section.screen);

/// Isto kao stavka menija, ali sa zadanim filterom ili otvorenim zapisom.
Future<void> openScreen(BuildContext context, Widget screen) async {
  if (hasUnsavedReview && !await confirmDiscardReview(context)) return;
  if (context.mounted) unawaited(Navigator.of(context).pushAndRemoveUntil(appRoute(screen), (_) => false));
}

/// Otvara detalje preko trenutnog ekrana („Nazad“ vraća na njega).
Future<T?> openDetails<T>(BuildContext context, Widget screen) => Navigator.of(context).push(appRoute<T>(screen));

/// Klik na notifikaciju: označi pročitanu i otvori povezani zapis.
Future<void> openNotificationLink(BuildContext context, AppNotification notification) async {
  final auth = context.read<AuthProvider>();
  final submissions = context.read<SubmissionProvider>();
  final enrollments = context.read<EnrollmentProvider>();
  final appointments = context.read<AppointmentProvider>();
  final id = notification.linkId;
  if (id == null) return;
  try {
    switch (notification.linkType) {
      case LinkEntityType.enrollment when auth.isAdmin:
        final enrollment = await enrollments.getById(id);
        if (context.mounted) await openScreen(context, EnrollmentsScreen(selected: enrollment));
      case LinkEntityType.enrollment:
        final enrollment = await enrollments.getById(id);
        if (context.mounted) await openDetails(context, StudentProfileScreen(studentId: enrollment.studentId));
      case LinkEntityType.submission:
        await submissions.getById(id);
        if (context.mounted) await openDetails(context, SubmissionReviewScreen(submissionId: id));
      case LinkEntityType.appointment:
        final appointment = await appointments.getById(id);
        if (context.mounted) await openScreen(context, AppointmentsScreen(selected: appointment));
      // Notifikacije o planu, zadacima i vijestima dobijaju samo učenici.
      case LinkEntityType.plan || LinkEntityType.task || LinkEntityType.news || null:
        break;
    }
  } on ApiException catch (e) {
    if (!context.mounted) return;
    // Stara notifikacija o učeniku čije je članstvo završeno: učitelj više nema pristup njegovim podacima.
    final isFormerStudent = !auth.isAdmin && (e.statusCode == 403 || e.statusCode == 404);
    isFormerStudent ? showInfo(context, 'Zapis više nije dostupan jer ovaj učenik više nije kod vas.') : showError(context, e);
  }
}
