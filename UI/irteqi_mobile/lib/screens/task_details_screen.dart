import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/enums.dart';
import '../models/plan.dart';
import '../models/reference.dart';
import '../models/submission.dart';
import '../providers/notification_provider.dart';
import '../providers/process_providers.dart';
import '../providers/reference_providers.dart';
import '../utils/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/navigation.dart';
import '../widgets/common.dart';
import '../widgets/live_page.dart';
import '../widgets/master_screen.dart';
import '../widgets/quran_text.dart';
import 'recording_screen.dart';
import 'submission_result_screen.dart';

typedef _TaskData = ({PlanTask task, List<Ayah> ayahs, List<Submission> attempts});

/// Detalji zadatka: uputa učitelja, kur'anski tekst, prethodni pokušaji i dugme za snimanje.
class TaskDetailsScreen extends StatefulWidget {
  const TaskDetailsScreen({super.key, required this.taskId});
  final int taskId;

  @override
  State<TaskDetailsScreen> createState() => _TaskDetailsScreenState();
}

class _TaskDetailsScreenState extends State<TaskDetailsScreen> {
  static const _minFont = 24.0, _maxFont = 40.0;
  double _fontSize = 28;

  Future<_TaskData> _load() async {
    final ayahProvider = context.read<AyahProvider>();
    final attempts = context.read<SubmissionProvider>().getAll(filter: {'planTaskId': widget.taskId});
    final task = context.read<PlanTaskProvider>().getById(widget.taskId);
    final ayahs = task.then((t) => ayahProvider.getRange(t.surahId, t.ayahFrom, t.ayahTo));
    await Future.wait([ayahs, attempts]);
    return (task: await task, ayahs: await ayahs, attempts: await attempts);
  }

  static String? _blockedReason(PlanTaskStatus status) => switch (status) {
        PlanTaskStatus.submitted => 'Snimak je predan. Čeka se pregled učitelja.',
        PlanTaskStatus.completed => 'Zadatak je završen.',
        PlanTaskStatus.cancelled => 'Zadatak je otkazan.',
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    return MasterScreen(
      section: AppSection.plan,
      title: 'Detalji zadatka',
      isDetails: true,
      child: LivePage<_TaskData>(
        load: _load,
        refreshOn: [context.read<NotificationProvider>(), context.read<SubmissionProvider>()],
        builder: (data) => [
          _summary(data.task),
          _text(data.ayahs),
          _attempts(data.attempts),
          WideButton(
            label: 'Snimi i predaj',
            icon: Icons.mic_none,
            disabledReason: _blockedReason(data.task.status),
            onPressed: () => openDetails<void>(context, RecordingScreen(task: data.task)),
          ),
        ],
      ),
    );
  }

  Widget _summary(PlanTask task) => AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(task.type.icon, size: 16, color: AppColors.muted),
                const SizedBox(width: 6),
                Expanded(child: Text(task.type.label, style: const TextStyle(fontSize: 13, color: AppColors.muted))),
                StatusBadge(task.status.label, task.status.colors),
                if (task.isOverdue) const Padding(padding: EdgeInsets.only(left: 6), child: StatusBadge.late('kasni')),
              ],
            ),
            const SizedBox(height: 8),
            Text('${task.surahId} · ${task.surahName}, ajeti ${Fmt.ayahRange(task.ayahFrom, task.ayahTo)}',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            Text('Rok ${Fmt.date(task.dueDate)} · zadao ${task.teacherName}', style: const TextStyle(fontSize: 13, color: AppColors.muted)),
            if (task.instructions != null) ...[
              const SizedBox(height: 12),
              InfoBox('Uputa učitelja: ${task.instructions}', icon: Icons.chat_bubble_outline, background: AppColors.accent50),
            ],
            if (task.cancelReason != null) ...[
              const SizedBox(height: 12),
              InfoBox('Razlog otkazivanja: ${task.cancelReason}', background: AppColors.danger50),
            ],
          ],
        ),
      );

  Widget _text(List<Ayah> ayahs) => AppCard(
        title: 'Tekst',
        action: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Manja slova',
              icon: const Icon(Icons.text_decrease, size: 20),
              onPressed: _fontSize > _minFont ? () => setState(() => _fontSize -= 4) : null,
            ),
            IconButton(
              tooltip: 'Veća slova',
              icon: const Icon(Icons.text_increase, size: 20),
              onPressed: _fontSize < _maxFont ? () => setState(() => _fontSize += 4) : null,
            ),
          ],
        ),
        child: QuranTextBox(ayahs: ayahs, maxLines: 5, fontSize: _fontSize),
      );

  Widget _attempts(List<Submission> attempts) => AppCard(
        title: 'Historija pokušaja',
        child: attempts.isEmpty
            ? const Text('Još niste predali snimak.', style: TextStyle(color: AppColors.muted))
            : Column(
                children: [
                  for (final s in attempts)
                    ListRow(
                      leading: const IconBox(Icons.mic_none),
                      title: '${s.attemptNo}. pokušaj',
                      subtitle: '${Fmt.shortDate(s.submittedAt)} · ${Fmt.duration(s.durationSeconds)} · '
                          '${(s.review?.outcome.label ?? 'Čeka pregled').toLowerCase()}',
                      trailing: [
                        if (s.review != null) GradeStars(s.review!.grade, size: 17),
                        const Icon(Icons.chevron_right, color: AppColors.faint),
                      ],
                      onTap: () => openDetails<void>(context, SubmissionResultScreen(submissionId: s.id)),
                    ),
                ],
              ),
      );
}
