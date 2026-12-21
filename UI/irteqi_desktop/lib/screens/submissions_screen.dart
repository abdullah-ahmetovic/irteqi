import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/json_helpers.dart';
import '../models/enums.dart';
import '../models/submission.dart';
import '../providers/process_providers.dart';
import '../utils/formatters.dart';
import '../utils/navigation.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/form_fields.dart';
import '../widgets/master_screen.dart';
import '../widgets/paged_table.dart';
import 'submission_review_screen.dart';

/// Snimci koje učenici čekaju da učitelj pregleda (od najstarijeg).
class SubmissionsScreen extends StatefulWidget {
  const SubmissionsScreen({super.key});

  @override
  State<SubmissionsScreen> createState() => _SubmissionsScreenState();
}

class _SubmissionsScreenState extends State<SubmissionsScreen> {
  Map<int, String> _students = {};
  int? _studentId;
  TaskType? _type;
  DateTime? _from, _to;

  @override
  void initState() {
    super.initState();
    _loadStudents();
  }

  Future<void> _loadStudents() async {
    try {
      final students = await context.read<StudentProvider>().getAll();
      if (mounted) setState(() => _students = {for (final s in students) s.id: s.fullName});
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  void _clear() => setState(() {
        _studentId = null;
        _type = null;
        _from = _to = null;
      });

  Future<void> _open(Submission s) => openDetails(context, SubmissionReviewScreen(submissionId: s.id));

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SubmissionProvider>();
    final hasFilter = _studentId != null || _type != null || _from != null || _to != null;
    return MasterScreen(
      section: AppSection.submissions,
      title: 'Predaje na čekanju',
      subtitle: 'Snimci koje učenici čekaju da pregledate, od najstarijeg',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilterDropdown<int>(
                  label: 'Učenik', width: 240, value: _studentId, options: _students, onChanged: (v) => setState(() => _studentId = v)),
              FilterDropdown<TaskType>(
                label: 'Tip',
                value: _type,
                options: {for (final t in TaskType.values) t: t.label},
                onChanged: (v) => setState(() => _type = v),
              ),
              DateFilter(label: 'Od', value: _from, onChanged: (v) => setState(() => _from = v)),
              DateFilter(label: 'Do', value: _to, onChanged: (v) => setState(() => _to = v)),
              if (hasFilter) OutlinedButton(onPressed: _clear, child: const Text('Poništi filtere')),
            ],
          ),
          const SizedBox(height: 14),
          PagedTable<Submission>(
            filter: (_studentId, _type, _from, _to),
            refreshOn: provider,
            load: (page, size) => provider.get(
              filter: {
                'onlyPending': true,
                'studentId': _studentId,
                'taskType': _type?.apiName,
                'from': Fmt.apiDateOrNull(_from),
                'to': Fmt.apiDateOrNull(_to),
              },
              page: page,
              pageSize: size,
            ),
            onRowTap: _open,
            emptyText: hasFilter ? 'Nema predaja za odabrane filtere.' : 'Nema predaja koje čekaju pregled.',
            columns: [
              TableColumnDef('Učenik', (s) => UserCell(userId: s.studentId, name: s.studentName, imagePath: s.studentImagePath), flex: 5),
              TableColumnDef(
                'Zadatak',
                (s) => Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    TaskTypeChip(s.taskType),
                    Text('${s.surahName} ${Fmt.ayahRange(s.ayahFrom, s.ayahTo)}', style: const TextStyle(fontWeight: FontWeight.w600)),
                  ],
                ),
                flex: 7,
              ),
              TableColumnDef(
                'Predano',
                (s) => Text('${Fmt.date(s.submittedAt)} ${Fmt.time(s.submittedAt)}'),
                flex: 4,
              ),
              TableColumnDef(
                'Rok',
                (s) => Wrap(spacing: 8, runSpacing: 2, children: [
                  Text(Fmt.shortDate(s.dueDate)),
                  if (s.isLate) const StatusBadge.late('kasni'),
                ]),
                flex: 3,
              ),
              TableColumnDef('Pokušaj', (s) => Text('${s.attemptNo}.'), flex: 2),
              TableColumnDef('Trajanje', (s) => Text(Fmt.duration(s.durationSeconds)), flex: 2),
              TableColumnDef(
                '',
                (s) => ActionButton(label: 'Pregledaj', icon: Icons.play_arrow, small: true, style: ActionStyle.primary, onPressed: () => _open(s)),
                width: 150,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
