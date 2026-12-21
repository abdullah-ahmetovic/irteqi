import 'package:material_ui/material_ui.dart';

import '../models/enums.dart';
import '../models/plan.dart';
import '../screens/task_details_screen.dart';
import '../utils/formatters.dart';
import '../utils/navigation.dart';
import 'common.dart';

/// Zadatak u listi: tip, sura i ajeti, rok ili zadnja predaja i status. Klik otvara detalje.
class TaskRow extends StatelessWidget {
  const TaskRow(this.task, {super.key, this.showType = false});

  final PlanTask task;
  final bool showType;

  String get _description {
    final submitted = task.lastSubmittedAt, completed = task.completedAt;
    return switch (task.status) {
      PlanTaskStatus.submitted when submitted != null => 'predano ${Fmt.shortDate(submitted)} u ${Fmt.time(submitted)}',
      PlanTaskStatus.returned when task.lastGrade != null => 'ocjena ${task.lastGrade}/5 · ponovi predaju',
      PlanTaskStatus.completed when completed != null => 'ocjena ${task.lastGrade}/5 · ${Fmt.shortDate(completed)}',
      _ => dueText(task.dueDate),
    };
  }

  static String dueText(DateTime date) => switch (Fmt.daysFromToday(date)) {
        0 => 'rok danas, ${Fmt.shortDate(date)}',
        1 => 'rok sutra, ${Fmt.shortDate(date)}',
        _ => 'rok ${Fmt.shortDate(date)}',
      };

  @override
  Widget build(BuildContext context) => ListRow(
        leading: IconBox.task(task.type),
        title: task.range,
        subtitle: showType ? '${task.type.label} · $_description' : _description,
        trailing: [
          StatusBadge(task.status.label, task.status.colors),
          if (task.isOverdue) const StatusBadge.late('kasni'),
        ],
        onTap: () => openDetails<void>(context, TaskDetailsScreen(taskId: task.id)),
      );
}
