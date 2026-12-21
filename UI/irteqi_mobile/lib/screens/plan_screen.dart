import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/enums.dart';
import '../models/json_helpers.dart';
import '../models/plan.dart';
import '../models/submission.dart';
import '../providers/notification_provider.dart';
import '../providers/process_providers.dart';
import '../utils/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/navigation.dart';
import '../widgets/common.dart';
import '../widgets/form_fields.dart';
import '../widgets/live_page.dart';
import '../widgets/master_screen.dart';
import '../widgets/task_row.dart';

typedef _PlanData = ({Plan? plan, List<PlanTask> tasks, Map<int, Submission> latest});

/// Moj plan: napredak plana i zadaci grupisani po statusu. Klik na zadatak otvara detalje.
class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key});

  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  TaskType? _type;
  String _text = '';

  Future<_PlanData> _load() async {
    final taskProvider = context.read<PlanTaskProvider>();
    final submissions = context.read<SubmissionProvider>();
    final plan = await context.read<PlanProvider>().getMine();
    if (plan == null) return (plan: null, tasks: <PlanTask>[], latest: <int, Submission>{});
    final tasks = taskProvider.getAll(filter: {'planId': plan.id, 'type': _type?.apiName, 'text': _text});
    final latest = submissions.getLatestByTask();
    await Future.wait([tasks, latest]);
    return (plan: plan, tasks: await tasks, latest: await latest);
  }

  @override
  Widget build(BuildContext context) {
    return MasterScreen(
      section: AppSection.plan,
      title: 'Moj plan',
      child: LivePage<_PlanData>(
        load: _load,
        filter: (_type, _text),
        refreshOn: [context.read<NotificationProvider>(), context.read<SubmissionProvider>()],
        builder: (data) {
          final plan = data.plan;
          if (plan == null) {
            return const [
              EmptyState('Učitelj vam još nije napravio plan. Dobit ćete notifikaciju kad stigne prvi zadatak.',
                  icon: Icons.layers_outlined),
            ];
          }
          return [
            _planCard(plan),
            Wrap(
              spacing: 8,
              children: [
                for (final type in [null, ...TaskType.values])
                  ChoiceChip(
                    label: Text(type?.label ?? 'Svi'),
                    selected: _type == type,
                    onSelected: (_) => setState(() => _type = type),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            SearchBox(hint: 'Pretraži po suri…', onChanged: (v) => setState(() => _text = v)),
            const SizedBox(height: 14),
            if (data.tasks.isEmpty)
              EmptyState(_type == null && _text.isEmpty ? 'Plan još nema zadataka.' : 'Nema zadataka za ovu pretragu.')
            else
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [for (final status in PlanTaskStatus.values) ..._group(status, data)],
                ),
              ),
          ];
        },
      ),
    );
  }

  Widget _planCard(Plan plan) => AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(plan.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            Text('${Fmt.shortDate(plan.startDate)}–${Fmt.date(plan.endDate)} · ${plan.teacherName}',
                style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
            if (plan.note != null)
              Padding(padding: const EdgeInsets.only(top: 6), child: Text(plan.note!, style: const TextStyle(fontSize: 13))),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: ProgressLine(plan.taskCount == 0 ? 0 : plan.completedTaskCount / plan.taskCount)),
                const SizedBox(width: 12),
                Text('${plan.completedTaskCount}/${plan.taskCount}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              ],
            ),
          ],
        ),
      );

  List<Widget> _group(PlanTaskStatus status, _PlanData data) {
    final tasks = data.tasks.where((t) => t.status == status);
    return [
      if (tasks.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(status.label.toUpperCase(),
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, letterSpacing: 0.3, color: AppColors.faint)),
        ),
      for (final t in tasks) TaskRow(t, latest: data.latest[t.id]),
    ];
  }
}
