import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/appointment.dart';
import '../models/enums.dart';
import '../models/statistics.dart';
import '../models/submission.dart';
import '../models/user.dart';
import '../providers/auth_provider.dart';
import '../providers/process_providers.dart';
import '../utils/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/navigation.dart';
import '../widgets/appointment_actions.dart';
import '../widgets/bar_chart_view.dart';
import '../widgets/common.dart';
import '../widgets/master_screen.dart';
import '../widgets/overdue_tasks_dialog.dart';
import 'appointments_screen.dart';
import 'student_profile_screen.dart';
import 'submission_review_screen.dart';

/// Početni ekran zavisi od uloge prijavljenog korisnika.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      context.read<AuthProvider>().isAdmin ? const _AdminHome() : const _TeacherHome();
}

/// Šta danas čeka učitelja.
class _TeacherHome extends StatefulWidget {
  const _TeacherHome();

  @override
  State<_TeacherHome> createState() => _TeacherHomeState();
}

class _TeacherHomeState extends State<_TeacherHome> {
  late Future<(TeacherDashboard, List<Submission>, List<Appointment>)> _data;
  late final _appointments = context.read<AppointmentProvider>();

  @override
  void initState() {
    super.initState();
    _data = _load();
    _appointments.addListener(_refresh);
  }

  @override
  void dispose() {
    _appointments.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() => setState(() {
        _data = _load();
      });

  Future<(TeacherDashboard, List<Submission>, List<Appointment>)> _load() async {
    final today = Fmt.apiDate(DateTime.now());
    // Tri nezavisna zahtjeva idu istovremeno.
    final stats = context.read<DashboardProvider>().teacher();
    final pending = context.read<SubmissionProvider>().get(filter: {'onlyPending': true}, pageSize: 5);
    final appointments = _appointments.getAll(filter: {'from': today, 'to': today});
    await Future.wait([stats, pending, appointments]);
    return (
      await stats,
      (await pending).items,
      (await appointments).where((a) => a.status != AppointmentStatus.rejected && a.status != AppointmentStatus.cancelled).toList(),
    );
  }

  Future<void> _showOverdueTasks() async {
    final studentId = await showDialog<int>(context: context, builder: (_) => const OverdueTasksDialog());
    if (studentId == null || !mounted) return;
    await openDetails(context, StudentProfileScreen(studentId: studentId));
    if (mounted) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return MasterScreen(
      section: AppSection.home,
      title: 'Početna',
      subtitle: 'Pregled rada za danas',
      child: FutureView(
        future: _data,
        onRetry: _refresh,
        builder: (data) {
          final (stats, submissions, appointments) = data;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _StatRow([
                StatCard(
                  icon: Icons.inbox_outlined,
                  value: stats.pendingSubmissions,
                  label: Fmt.plural(stats.pendingSubmissions, 'predaja čeka pregled', 'predaje čekaju pregled', 'predaja čeka pregled'),
                  onTap: () => openSection(context, AppSection.submissions),
                ),
                StatCard(
                  icon: Icons.calendar_today_outlined,
                  value: stats.todayAppointments,
                  label: Fmt.plural(stats.todayAppointments, 'današnji termin', 'današnja termina', 'današnjih termina'),
                  color: const Color(0xFF8A6A12),
                  background: AppColors.accent50,
                  onTap: () => openSection(context, AppSection.appointments),
                ),
                StatCard(
                  icon: Icons.people_outline,
                  value: stats.activeStudents,
                  label: Fmt.plural(stats.activeStudents, 'aktivan učenik', 'aktivna učenika', 'aktivnih učenika'),
                  onTap: () => openSection(context, AppSection.students),
                ),
                StatCard(
                  icon: Icons.error_outline,
                  value: stats.overdueTasks,
                  label: '${Fmt.plural(stats.overdueTasks, 'zadatak', 'zadatka', 'zadataka')} sa isteklim rokom',
                  color: AppColors.danger,
                  background: AppColors.danger50,
                  onTap: _showOverdueTasks,
                ),
              ]),
              const SizedBox(height: 18),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 11, child: _pendingCard(submissions)),
                  const SizedBox(width: 18),
                  Expanded(flex: 7, child: _todayCard(appointments)),
                ],
              ),
              const SizedBox(height: 18),
              _activityCard(stats),
            ],
          );
        },
      ),
    );
  }

  Widget _pendingCard(List<Submission> submissions) => AppCard(
        title: 'Čeka pregled',
        subtitle: 'najstarije prvo',
        padding: EdgeInsets.zero,
        actions: [TextButton(onPressed: () => openSection(context, AppSection.submissions), child: const Text('Sve predaje'))],
        child: submissions.isEmpty
            ? const EmptyState('Nema predaja koje čekaju pregled.', icon: Icons.task_alt)
            : Column(
                children: [
                  for (final s in submissions)
                    InkWell(
                      onTap: () => _review(s),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.rowLine))),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 5,
                              child: UserCell(userId: s.studentId, name: s.studentName, imagePath: s.studentImagePath, size: 28),
                            ),
                            Expanded(flex: 6, child: Text('${s.taskType.label} · ${s.surahName} ${Fmt.ayahRange(s.ayahFrom, s.ayahTo)}')),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 4,
                              child: Text('${Fmt.shortDate(s.submittedAt)} ${Fmt.time(s.submittedAt)}\n${s.attemptNo}. pokušaj',
                                  style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
                            ),
                            SizedBox(width: 72, child: s.isLate ? const Align(child: StatusBadge.late('kasni')) : null),
                            ActionButton(label: 'Pregledaj', small: true, onPressed: () => _review(s)),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
      );

  Future<void> _review(Submission s) async {
    await openDetails(context, SubmissionReviewScreen(submissionId: s.id));
    if (mounted) _refresh();
  }

  Widget _todayCard(List<Appointment> appointments) => AppCard(
        title: 'Današnji termini',
        subtitle: '${Fmt.dayName(DateTime.now())}, ${Fmt.date(DateTime.now())}',
        child: appointments.isEmpty
            ? const EmptyState('Danas nemate termina.', icon: Icons.event_available_outlined)
            : Column(
                children: [
                  for (final a in appointments)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Row(
                            children: [
                              SizedBox(width: 52, child: Text(Fmt.time(a.startAt), style: const TextStyle(fontWeight: FontWeight.w700))),
                              Expanded(
                                child: UserCell(
                                  userId: a.studentId,
                                  name: a.studentName,
                                  imagePath: a.studentImagePath,
                                  subtitle: '${a.typeName} · ${a.minutes} min',
                                  size: 28,
                                ),
                              ),
                              StatusBadge(a.status.label, a.status.colors),
                            ],
                          ),
                          Padding(padding: const EdgeInsets.only(top: 8), child: AppointmentActions(a)),
                        ],
                      ),
                    ),
                ],
              ),
      );

  Widget _activityCard(TeacherDashboard stats) {
    final total = stats.last14Days.fold(0, (sum, d) => sum + d.submissions);
    return AppCard(
      title: 'Predaje po danima',
      subtitle: 'zadnjih 14 dana · ukupno $total · prosječna ocjena ${Fmt.decimal(stats.averageGrade)} · zlatni broj je prosjek tog dana',
      child: BarChartView([
        for (final d in stats.last14Days)
          BarItem(
            label: Fmt.shortDate(d.date),
            value: d.submissions,
            note: d.averageGrade == null ? null : '★ ${Fmt.decimal(d.averageGrade)}',
            tooltip: '${Fmt.date(d.date)}\nPredaja: ${d.submissions}\nProsječna ocjena: ${Fmt.decimal(d.averageGrade)}',
            highlighted: Fmt.daysFromToday(d.date) == 0,
          ),
      ]),
    );
  }
}

/// Stanje akademije.
class _AdminHome extends StatefulWidget {
  const _AdminHome();

  @override
  State<_AdminHome> createState() => _AdminHomeState();
}

class _AdminHomeState extends State<_AdminHome> {
  late Future<(AdminDashboard, List<Teacher>)> _data;
  late final _appointments = context.read<AppointmentProvider>();

  @override
  void initState() {
    super.initState();
    _data = _load();
    _appointments.addListener(_refresh);
  }

  @override
  void dispose() {
    _appointments.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() => setState(() {
        _data = _load();
      });

  Future<(AdminDashboard, List<Teacher>)> _load() async {
    final stats = context.read<DashboardProvider>().admin();
    final teachers = context.read<TeacherProvider>().getAll();
    await Future.wait([stats, teachers]);
    return (await stats, await teachers);
  }

  @override
  Widget build(BuildContext context) {
    return MasterScreen(
      section: AppSection.home,
      title: 'Početna',
      subtitle: 'Pregled akademije',
      child: FutureView(
        future: _data,
        onRetry: _refresh,
        builder: (data) {
          final (stats, teachers) = data;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _StatRow([
                StatCard(
                  icon: Icons.people_outline,
                  value: stats.activeStudents,
                  label: Fmt.plural(stats.activeStudents, 'aktivan učenik', 'aktivna učenika', 'aktivnih učenika'),
                ),
                StatCard(
                  icon: Icons.menu_book_outlined,
                  value: stats.teachers,
                  label: Fmt.plural(stats.teachers, 'učitelj', 'učitelja', 'učitelja'),
                  onTap: () => openSection(context, AppSection.users),
                ),
                StatCard(
                  icon: Icons.how_to_reg_outlined,
                  value: stats.pendingEnrollments,
                  label: Fmt.plural(stats.pendingEnrollments, 'upis na čekanju', 'upisa na čekanju', 'upisa na čekanju'),
                  color: const Color(0xFF8A6A12),
                  background: AppColors.accent50,
                  onTap: () => openSection(context, AppSection.enrollments),
                ),
                StatCard(
                  icon: Icons.calendar_today_outlined,
                  value: stats.appointmentsThisWeek,
                  label: '${Fmt.plural(stats.appointmentsThisWeek, 'termin', 'termina', 'termina')} ove sedmice',
                  onTap: () => openDetails(context, const AppointmentsScreen()),
                ),
              ]),
              const SizedBox(height: 18),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 7,
                    child: AppCard(
                      title: 'Upisi po mjesecima',
                      subtitle: 'zadnjih 12 mjeseci',
                      child: BarChartView(height: 230, [
                        for (final m in stats.enrollmentsPerMonth)
                          BarItem(
                            label: '${m.month.toString().padLeft(2, '0')}.',
                            value: m.count,
                            tooltip: '${m.month.toString().padLeft(2, '0')}/${m.year}\nUpisa: ${m.count}',
                            highlighted: m.month == DateTime.now().month && m.year == DateTime.now().year,
                          ),
                      ]),
                    ),
                  ),
                  const SizedBox(width: 18),
                  Expanded(flex: 6, child: _teacherLoad(teachers)),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _teacherLoad(List<Teacher> teachers) => AppCard(
        title: 'Opterećenje učitelja',
        subtitle: 'učenika / kapacitet',
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            for (final t in teachers)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.rowLine))),
                child: Row(
                  children: [
                    Expanded(flex: 5, child: UserCell(userId: t.id, name: t.fullName, imagePath: t.imagePath, size: 28)),
                    Expanded(
                      flex: 5,
                      child: ProgressLine(t.activeStudents / t.maxStudents, color: t.isFull ? const Color(0xFFC2410C) : AppColors.primary),
                    ),
                    const SizedBox(width: 18),
                    SizedBox(
                      width: 52,
                      child: Text('${t.activeStudents}/${t.maxStudents}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    SizedBox(width: 44, child: t.isFull ? const StatusBadge.late('pun') : null),
                  ],
                ),
              ),
          ],
        ),
      );
}

class _StatRow extends StatelessWidget {
  const _StatRow(this.cards);
  final List<Widget> cards;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          for (var i = 0; i < cards.length; i++) ...[
            if (i > 0) const SizedBox(width: 18),
            Expanded(child: cards[i]),
          ],
        ],
      );
}
