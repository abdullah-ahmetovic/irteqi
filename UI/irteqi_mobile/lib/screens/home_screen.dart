import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/appointment.dart';
import '../models/enums.dart';
import '../models/news.dart';
import '../models/plan.dart';
import '../models/recommendation.dart';
import '../models/reference.dart';
import '../models/submission.dart';
import '../providers/auth_provider.dart';
import '../providers/notification_provider.dart';
import '../providers/process_providers.dart';
import '../providers/reference_providers.dart';
import '../utils/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/navigation.dart';
import '../widgets/common.dart';
import '../widgets/live_page.dart';
import '../widgets/master_screen.dart';
import '../widgets/recommendation_card.dart';
import '../widgets/task_row.dart';
import 'news_screen.dart';
import 'recommendations_screen.dart';

class _HomeData {
  _HomeData({
    required this.tasks,
    required this.latest,
    required this.recommendations,
    required this.surahs,
    this.nextAppointment,
    required this.news,
  });

  final List<PlanTask> tasks;
  final Map<int, Submission> latest;
  final Recommendations recommendations;
  final List<Surah> surahs;
  final Appointment? nextAppointment;
  final List<News> news;

  /// Zadaci sa rokom danas ili ranije koji još nisu završeni.
  Iterable<PlanTask> get today =>
      tasks.where((t) => (t.canSubmit || t.status == PlanTaskStatus.submitted) && Fmt.daysFromToday(t.dueDate) <= 0);

  /// Prvi zadatak koji tek dolazi na red.
  PlanTask? get next => tasks.where((t) => t.canSubmit && Fmt.daysFromToday(t.dueDate) > 0).firstOrNull;
}

/// Početna: današnji zadaci, preporuke za ponavljanje, sljedeći termin i zadnje obavijesti.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  Future<_HomeData> _load(BuildContext context) async {
    final taskProvider = context.read<PlanTaskProvider>();
    final plan = context.read<PlanProvider>().getMine();
    final tasks = plan.then((p) async => p == null ? <PlanTask>[] : await taskProvider.getAll(filter: {'planId': p.id}));
    final latest = context.read<SubmissionProvider>().getLatestByTask();
    final recommendations = context.read<ProgressProvider>().getRecommendations();
    final surahs = context.read<SurahProvider>().getCached();
    final appointments = context.read<AppointmentProvider>().get(filter: {'upcoming': true});
    final news = context.read<NewsProvider>().get(pageSize: 3);
    await Future.wait([tasks, latest, recommendations, surahs, appointments, news]);
    return _HomeData(
      tasks: await tasks,
      latest: await latest,
      recommendations: await recommendations,
      surahs: await surahs,
      nextAppointment: (await appointments).items.where((a) => a.isActive).firstOrNull,
      news: (await news).items,
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    return MasterScreen(
      section: AppSection.home,
      title: 'Irteqi',
      child: LivePage<_HomeData>(
        load: () => _load(context),
        refreshOn: [context.read<NotificationProvider>(), context.read<SubmissionProvider>(), context.read<AppointmentProvider>()],
        builder: (data) => [
          Text(Fmt.dayAndMonth(DateTime.now()), style: const TextStyle(fontSize: 13, color: AppColors.muted)),
          Text('Es-selamu alejkum, ${user?.firstName ?? ''}', style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700)),
          const SizedBox(height: 14),
          _todayCard(context, data),
          SectionTitle(
            'Preporučeno za ponavljanje',
            action: LinkText('Sve', onTap: () => openDetails<void>(context, const RecommendationsScreen())),
          ),
          const SizedBox(height: 8),
          _recommendations(data),
          _appointmentCard(context, data.nextAppointment),
          if (data.news.isNotEmpty)
            AppCard(
              title: 'Obavijesti',
              action: LinkText('Sve', onTap: () => openDetails<void>(context, const NewsScreen())),
              child: Column(children: [for (final n in data.news) NewsRow(n)]),
            ),
        ],
      ),
    );
  }

  Widget _todayCard(BuildContext context, _HomeData data) {
    final next = data.next;
    return AppCard(
      title: 'Današnji zadaci',
      action: LinkText('Plan', onTap: () => openSection(context, AppSection.plan)),
      child: data.today.isEmpty
          ? Text(
              next == null
                  ? 'Nemate zadataka za danas.'
                  : 'Nemate zadataka za danas. Sljedeći: ${next.range}, ${TaskRow.dueText(next.dueDate)}',
              style: const TextStyle(color: AppColors.muted),
            )
          : Column(children: [for (final t in data.today) TaskRow(t, latest: data.latest[t.id], showType: true)]),
    );
  }

  Widget _recommendations(_HomeData data) {
    final items = data.recommendations.items;
    if (items.isEmpty) {
      return AppCard(
        child: Text(data.recommendations.message ?? 'Trenutno nema gradiva koje treba ponoviti.',
            style: const TextStyle(color: AppColors.muted)),
      );
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final r in items)
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: SizedBox(width: 285, child: RecommendationCard(r, data.surahs)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _appointmentCard(BuildContext context, Appointment? a) => AppCard(
        onTap: () => openSection(context, AppSection.appointments),
        child: a == null
            ? const ListRow(
                leading: IconBox(Icons.calendar_today_outlined),
                title: 'Nemate zakazan termin',
                subtitle: 'Zakažite preslušavanje kod učitelja',
                trailing: [Icon(Icons.chevron_right, color: AppColors.faint)],
              )
            : Row(
                children: [
                  const IconBox(Icons.calendar_today_outlined),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Sljedeći termin', style: TextStyle(fontSize: 12, color: AppColors.muted)),
                        Text('${_day(a.startAt)} ${Fmt.time(a.startAt)} · ${a.typeName}',
                            style: const TextStyle(fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                  StatusBadge(a.status.label, a.status.colors),
                ],
              ),
      );

  static String _day(DateTime date) => switch (Fmt.daysFromToday(date)) {
        0 => 'Danas',
        1 => 'Sutra',
        _ => '${Fmt.capitalize(Fmt.shortDay(date))} ${Fmt.shortDate(date)}',
      };
}
