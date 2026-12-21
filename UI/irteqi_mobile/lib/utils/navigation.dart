import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/enums.dart';
import '../models/news.dart';
import '../providers/process_providers.dart';
import '../screens/appointments_screen.dart';
import '../screens/home_screen.dart';
import '../screens/news_screen.dart';
import '../screens/plan_screen.dart';
import '../screens/profile_screen.dart';
import '../screens/progress_screen.dart';
import '../screens/submission_result_screen.dart';
import '../screens/task_details_screen.dart';
import '../widgets/dialogs.dart';

/// Stavke donjeg menija i ekrani na koje vode.
enum AppSection {
  home('Početna', Icons.home_outlined, HomeScreen()),
  plan('Plan', Icons.layers_outlined, PlanScreen()),
  appointments('Termini', Icons.calendar_today_outlined, AppointmentsScreen()),
  progress('Napredak', Icons.trending_up, ProgressScreen()),
  profile('Profil', Icons.person_outline, ProfileScreen());

  const AppSection(this.label, this.icon, this.screen);
  final String label;
  final IconData icon;
  final Widget screen;

  static const lockedMessage = 'Plan i termini su dostupni kad administrator odobri vaš upis.';

  bool get needsEnrollment => this == plan || this == appointments;
}

/// Otvara stavku menija. Početna je uvijek na dnu, pa dugme „nazad“ na telefonu vraća na nju.
void openSection(BuildContext context, AppSection section, [Widget? screen]) {
  final navigator = Navigator.of(context)..popUntil((route) => route.isFirst);
  if (section != AppSection.home) navigator.push(_instantRoute(screen ?? section.screen));
}

/// Između stavki menija nema animacije, kao kod kartica.
Route<void> _instantRoute(Widget screen) => PageRouteBuilder<void>(
      pageBuilder: (_, _, _) => screen,
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
    );

/// Otvara detalje preko trenutnog ekrana („Nazad“ vraća na njega).
Future<T?> openDetails<T>(BuildContext context, Widget screen) =>
    Navigator.of(context).push(MaterialPageRoute<T>(builder: (_) => screen));

/// Otvara zapis na koji se notifikacija odnosi.
Future<void> openNotificationLink(BuildContext context, AppNotification notification) async {
  final id = notification.linkId;
  final isEnrolled = context.read<EnrollmentProvider>().isEnrolled;
  switch (notification.linkType) {
    // Bivši učenik ima stare notifikacije, ali plan i termini mu više nisu dostupni.
    case LinkEntityType.task || LinkEntityType.appointment when !isEnrolled:
      showInfo(context, AppSection.lockedMessage);
    // Ocijenjena predaja vodi pravo na rezultat, a ostale notifikacije o zadatku na zadatak.
    case LinkEntityType.task when notification.type == NotificationType.submission:
      final latest = await context.read<SubmissionProvider>().get(filter: {'planTaskId': id}, pageSize: 1);
      if (context.mounted && latest.items.isNotEmpty) {
        await openDetails<void>(context, SubmissionResultScreen(submissionId: latest.items.first.id));
      }
    case LinkEntityType.task:
      await openDetails<void>(context, TaskDetailsScreen(taskId: id!));
    case LinkEntityType.appointment:
      final appointment = await context.read<AppointmentProvider>().getById(id!);
      if (!context.mounted) return;
      openSection(context, AppSection.appointments, AppointmentsScreen(showPast: appointment.endAt.isBefore(DateTime.now())));
    case LinkEntityType.enrollment:
      openSection(context, AppSection.home);
    case LinkEntityType.news:
      await openDetails<void>(context, NewsDetailsScreen(newsId: id!));
    case null:
      break;
  }
}
