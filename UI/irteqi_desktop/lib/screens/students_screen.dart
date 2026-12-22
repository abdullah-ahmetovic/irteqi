import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/enums.dart';
import '../models/student.dart';
import '../providers/auth_provider.dart';
import '../providers/process_providers.dart';
import '../providers/reference_providers.dart';
import '../utils/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/navigation.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/form_fields.dart';
import '../widgets/master_screen.dart';
import '../widgets/paged_table.dart';
import 'student_profile_screen.dart';

/// Učenici prijavljenog učitelja.
class StudentsScreen extends StatefulWidget {
  const StudentsScreen({super.key});


  @override
  State<StudentsScreen> createState() => _StudentsScreenState();
}

class _StudentsScreenState extends State<StudentsScreen> {
  /// Izmjene na profilu učenika (plan, zadaci, ocjene) mijenjaju i kolone ove liste.
  late final _changes = Listenable.merge([context.read<PlanProvider>(), context.read<PlanTaskProvider>(), context.read<SubmissionProvider>()]);
  Map<int, String> _levels = {};
  String _text = '';
  int? _levelId;
  bool _inactive = false;
  bool _overdue = false;

  /// Broj aktivnih učenika bez obzira na filtere.
  int? _activeCount;

  @override
  void initState() {
    super.initState();
    _loadHeader();
  }

  Future<void> _loadHeader() async {
    try {
      final loading = (context.read<LevelProvider>().getAll(), context.read<StudentProvider>().get(pageSize: 1));
      await Future.wait([loading.$1, loading.$2]);
      final levels = await loading.$1, students = await loading.$2;
      if (!mounted) return;
      setState(() {
        _levels = {for (final l in levels) l.id: l.name};
        _activeCount = students.count;
      });
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _open(StudentOverview student) => openDetails(context, StudentProfileScreen(studentId: student.id));

  @override
  Widget build(BuildContext context) {
    final provider = context.read<StudentProvider>();
    final capacity = context.read<AuthProvider>().user?.teacherProfile?.maxStudents;
    return MasterScreen(
      section: AppSection.students,
      title: 'Moji učenici',
      subtitle: _activeCount == null
          ? null
          : '$_activeCount ${Fmt.plural(_activeCount!, 'aktivan učenik', 'aktivna učenika', 'aktivnih učenika')}'
              '${capacity == null ? '' : ' · kapacitet $capacity'}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SearchBox(hint: 'Pretraži po imenu ili korisničkom imenu...', width: 330, onChanged: (v) => setState(() => _text = v)),
              FilterDropdown<int>(label: 'Nivo', value: _levelId, options: _levels, onChanged: (v) => setState(() => _levelId = v)),
              _check('Neaktivni duže od 7 dana', _inactive, (v) => setState(() => _inactive = v)),
              _check('Ima zadatke sa isteklim rokom', _overdue, (v) => setState(() => _overdue = v)),
            ],
          ),
          const SizedBox(height: 14),
          PagedTable<StudentOverview>(
            filter: (_text, _levelId, _inactive, _overdue),
            refreshOn: _changes,
            load: (page, size) => provider.get(
              filter: {
                'text': _text,
                'levelId': _levelId,
                'inactiveOver7Days': _inactive ? true : null,
                'hasOverdueTasks': _overdue ? true : null,
              },
              page: page,
              pageSize: size,
            ),
            onRowTap: _open,
            emptyText: 'Nema učenika za odabrane filtere.',
            columns: [
              TableColumnDef('Učenik', (s) => UserCell(userId: s.id, name: s.fullName, imagePath: s.imagePath, subtitle: '@${s.username}'), flex: 5),
              TableColumnDef('Nivo', (s) => StatusBadge(s.levelName, StatusColors.neutral), flex: 3),
              TableColumnDef(
                'Naučeno',
                (s) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ProgressLine(s.memorizedPercent / 100),
                    const SizedBox(height: 4),
                    Text(
                      '${s.memorizedAyahs} ${Fmt.plural(s.memorizedAyahs, 'ajet', 'ajeta', 'ajeta')} · ${Fmt.percent(s.memorizedPercent)}',
                      style: const TextStyle(fontSize: 12, color: AppColors.muted),
                    ),
                  ],
                ),
                flex: 4,
              ),
              TableColumnDef(
                'Zadnja aktivnost',
                (s) => Text(
                  Fmt.relativeDay(s.lastActivityAt),
                  style: s.isInactive
                      ? const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w600)
                      : const TextStyle(color: AppColors.muted),
                ),
                flex: 3,
              ),
              TableColumnDef(
                'Ocjena (30 d)',
                (s) => Row(children: [
                  const Icon(Icons.star_border, size: 17, color: AppColors.accent),
                  const SizedBox(width: 4),
                  Text(Fmt.decimal(s.averageGrade30Days)),
                ]),
                flex: 3,
              ),
              TableColumnDef(
                'Otvoreni zadaci',
                (s) => Wrap(spacing: 8, children: [Text('${s.openTasks}'), if (s.overdueTasks > 0) const StatusBadge.late('rok istekao')]),
                flex: 3,
              ),
              TableColumnDef('', (s) => ActionButton(label: 'Detalji', small: true, onPressed: () => _open(s)), width: 110),
            ],
          ),
        ],
      ),
    );
  }

  Widget _check(String label, bool value, ValueChanged<bool> onChanged) => InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: () => onChanged(!value),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Checkbox(value: value, onChanged: (v) => onChanged(v ?? false)),
            Padding(padding: const EdgeInsets.only(right: 8), child: Text(label, style: const TextStyle(fontSize: 13))),
          ],
        ),
      );
}
