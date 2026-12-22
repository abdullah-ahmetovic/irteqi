import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/plan.dart';
import '../providers/process_providers.dart';
import '../utils/app_theme.dart';
import '../utils/formatters.dart';
import 'common.dart';
import 'dialogs.dart';
import 'paged_table.dart';

/// Zadaci kojima je rok prošao, najstariji rok prvi. Vraća Id učenika čiji profil treba otvoriti.
class OverdueTasksDialog extends StatelessWidget {
  const OverdueTasksDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final tasks = context.read<PlanTaskProvider>();
    void open(PlanTask t) => Navigator.pop(context, t.studentId);
    return AppDialog(
      title: 'Zadaci sa isteklim rokom',
      width: 820,
      actions: [OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Zatvori'))],
      child: PagedTable<PlanTask>(
        load: (page, size) => tasks.get(filter: {'onlyOverdue': true}, page: page, pageSize: size),
        pageSize: 6,
        onRowTap: open,
        emptyText: 'Nijednom zadatku nije istekao rok.',
        columns: [
          TableColumnDef('Učenik', (t) => UserCell(userId: t.studentId, name: t.studentName, imagePath: t.studentImagePath, size: 28), flex: 5),
          TableColumnDef('Zadatak', (t) => Text('${t.type.label} · ${t.surahName} ${Fmt.ayahRange(t.ayahFrom, t.ayahTo)}'), flex: 6),
          TableColumnDef(
            'Rok',
            (t) => Text(Fmt.date(t.dueDate), style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w600)),
            flex: 3,
          ),
          TableColumnDef('', (t) => ActionButton(label: 'Profil', small: true, onPressed: () => open(t)), width: 100),
        ],
      ),
    );
  }
}
