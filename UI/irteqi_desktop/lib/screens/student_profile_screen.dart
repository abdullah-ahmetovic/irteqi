import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/json_helpers.dart';
import '../models/appointment.dart';
import '../models/enums.dart';
import '../models/plan.dart';
import '../models/statistics.dart';
import '../models/student.dart';
import '../providers/process_providers.dart';
import '../utils/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/navigation.dart';
import '../widgets/appointment_actions.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/form_fields.dart';
import '../widgets/master_screen.dart';
import '../widgets/paged_table.dart';
import '../widgets/plan_dialogs.dart';
import '../widgets/recommendation_list.dart';
import '../widgets/segment_dialog.dart';
import 'submission_review_screen.dart';

typedef _ProfileData = ({
  StudentOverview student,
  List<MemorizedSegment> segments,
  StudentProgress progress,
  Recommendations recommendations,
  Plan? plan,
  List<Plan> archivedPlans,
});

/// Profil učenika sa tabovima: Pregled, Plan i zadaci, Termini, Prijedlozi za ponavljanje.
class StudentProfileScreen extends StatefulWidget {
  const StudentProfileScreen({super.key, required this.studentId});
  final int studentId;

  @override
  State<StudentProfileScreen> createState() => _StudentProfileScreenState();
}

class _StudentProfileScreenState extends State<StudentProfileScreen> with SingleTickerProviderStateMixin {
  late final _tabs = TabController(length: 4, vsync: this);
  late final _plans = context.read<PlanProvider>();
  late final _tasks = context.read<PlanTaskProvider>();
  late final _submissions = context.read<SubmissionProvider>();
  late final _segments = context.read<MemorizedSegmentProvider>();
  late Future<_ProfileData> _data;

  @override
  void initState() {
    super.initState();
    _tabs.addListener(_onTab);
    _plans.addListener(_refresh);
    _tasks.addListener(_refresh);
    _submissions.addListener(_refresh);
    _segments.addListener(_refresh);
    _data = _load();
  }

  @override
  void dispose() {
    _plans.removeListener(_refresh);
    _tasks.removeListener(_refresh);
    _submissions.removeListener(_refresh);
    _segments.removeListener(_refresh);
    _tabs.dispose();
    super.dispose();
  }

  void _onTab() {
    if (!_tabs.indexIsChanging) setState(() {});
  }

  void _refresh() => setState(() {
        _data = _load();
      });

  Future<_ProfileData> _load() async {
    final students = context.read<StudentProvider>();
    final id = widget.studentId;
    final student = students.getById(id);
    final segments = _segments.getAll(filter: {'studentId': id});
    final progress = students.getProgress(id);
    final recommendations = students.getRecommendations(id);
    final allPlans = _plans.getForStudent(id);
    await Future.wait([student, segments, progress, recommendations, allPlans]);
    final plans = await allPlans;
    return (
      student: await student,
      segments: await segments,
      progress: await progress,
      recommendations: await recommendations,
      plan: plans.where((p) => !p.isArchived).firstOrNull,
      archivedPlans: plans.where((p) => p.isArchived).toList(),
    );
  }

  Future<void> _addTask(_ProfileData data, [Recommendation? recommendation]) => showDialog<void>(
        context: context,
        builder: (_) => TaskDialog(plan: data.plan!, recommendation: recommendation),
      );

  @override
  Widget build(BuildContext context) {
    return MasterScreen(
      section: AppSection.students,
      title: 'Profil učenika',
      subtitle: 'Naučeno gradivo, plan, termini i prijedlozi',
      child: FutureView(
        future: _data,
        onRetry: _refresh,
        builder: (data) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            BackRow(children: [
              Text('Moji učenici / ${data.student.fullName}', style: const TextStyle(fontSize: 12.5, color: AppColors.faint)),
            ]),
            _header(data.student),
            const SizedBox(height: 10),
            TabBar(
              controller: _tabs,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: [
                const Tab(text: 'Pregled'),
                const Tab(text: 'Plan i zadaci'),
                const Tab(text: 'Termini'),
                Tab(
                  child: Row(children: [
                    const Text('Prijedlozi za ponavljanje'),
                    if (data.recommendations.items.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      StatusBadge('${data.recommendations.items.length}', StatusColors.waiting),
                    ],
                  ]),
                ),
              ],
            ),
            const SizedBox(height: 16),
            switch (_tabs.index) {
              0 => _OverviewTab(segments: data.segments, progress: data.progress),
              1 => _PlanTab(student: data.student, activePlan: data.plan, archivedPlans: data.archivedPlans, onAddTask: () => _addTask(data)),
              2 => _AppointmentsTab(studentId: widget.studentId),
              _ => AppCard(
                  title: 'Prijedlozi za ponavljanje',
                  subtitle: 'na osnovu vremena od zadnjeg ponavljanja, grešaka i zadnje ocjene',
                  child: RecommendationList(
                    data.recommendations,
                    onAdd: (r) => _addTask(data, r),
                    disabledReason: data.plan == null ? 'Prvo kreirajte plan za učenika.' : _planEndedReason(data.plan!),
                  ),
                ),
            },
          ],
        ),
      ),
    );
  }

  Widget _header(StudentOverview s) => AppCard(
        child: Row(
          children: [
            UserAvatar(userId: s.id, name: s.fullName, imagePath: s.imagePath, size: 64),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.fullName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                  Text(['@${s.username}', Fmt.age(s.dateOfBirth), if (s.cityName != null) s.cityName!].join(' · '), style: const TextStyle(color: AppColors.muted)),
                  const SizedBox(height: 6),
                  Wrap(spacing: 8, runSpacing: 6, children: [
                    StatusBadge('Nivo: ${s.levelName}', StatusColors.neutral),
                    StatusBadge('Upis potvrđen ${Fmt.date(s.enrolledAt)}', StatusColors.done),
                  ]),
                ],
              ),
            ),
            _number('${s.memorizedAyahs}', 'naučenih ajeta (${Fmt.percent(s.memorizedPercent)})'),
            _number(Fmt.decimal(s.averageGrade30Days), 'prosj. ocjena (30 d)'),
            _number('${s.dailyMinutes} min', 'dnevno · cilj: ${s.goal.label}', tooltip: s.goalNote),
          ],
        ),
      );

  Widget _number(String value, String label, {String? tooltip}) {
    final content = Padding(
      padding: const EdgeInsets.only(left: 32),
      child: Column(children: [
        Text(value, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700)),
        Text(label, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
      ]),
    );
    return tooltip == null ? content : Tooltip(message: tooltip, child: content);
  }
}

/// Rok zadatka mora biti u periodu plana, pa se u istekao plan ne mogu dodavati zadaci.
String? _planEndedReason(Plan plan) => plan.hasEnded ? 'Period plana je istekao. Prvo ga produžite kroz „Uredi plan“.' : null;

class _OverviewTab extends StatefulWidget {
  const _OverviewTab({required this.segments, required this.progress});
  final List<MemorizedSegment> segments;
  final StudentProgress progress;

  @override
  State<_OverviewTab> createState() => _OverviewTabState();
}

class _OverviewTabState extends State<_OverviewTab> {
  String _text = '';

  Future<void> _remove(MemorizedSegment s) async {
    final provider = context.read<MemorizedSegmentProvider>();
    final done = await confirmAction(
      context,
      title: 'Uklanjanje iz naučenog gradiva',
      message: 'Ukloniti ${s.surahName} ${Fmt.ayahRange(s.ayahFrom, s.ayahTo)} iz naučenog gradiva? '
          'Učenik je ovaj dio sam prijavio pri upisu. Poslije uklanjanja ga možete zadati kao novo gradivo.',
      confirmLabel: 'Ukloni',
      danger: true,
      onConfirm: () => provider.delete(s.id),
    );
    if (done && mounted) showSuccess(context, 'Dio je uklonjen iz naučenog gradiva.');
  }

  Widget _segmentActions(MemorizedSegment s) => Wrap(alignment: WrapAlignment.end, spacing: 6, children: [
        ActionButton(label: 'Uredi', small: true, onPressed: () => showDialog<void>(context: context, builder: (_) => SegmentDialog(s))),
        ActionButton(label: 'Ukloni', small: true, style: ActionStyle.danger, onPressed: () => _remove(s)),
      ]);

  @override
  Widget build(BuildContext context) {
    final segments = widget.segments.where((s) => '${s.surahId} ${s.surahName}'.toLowerCase().contains(_text.toLowerCase())).toList();
    final mistakes = widget.progress.mistakesByType.where((m) => m.count > 0).toList();
    final total = mistakes.fold(0, (sum, m) => sum + m.count);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 8,
          child: AppCard(
            title: 'Naučeno gradivo',
            subtitle: 'ukupno ${widget.progress.memorizedAyahs} ajeta · dio koji je učenik sam prijavio možete ispraviti',
            padding: EdgeInsets.zero,
            actions: [SearchBox(hint: 'Pretraži suru...', width: 200, onChanged: (v) => setState(() => _text = v))],
            child: segments.isEmpty
                ? const EmptyState('Nema naučenog gradiva.', icon: Icons.menu_book_outlined)
                : Column(
                    children: [
                      _row('SURA', 'AJETI', 'ZADNJE PONAVLJANJE', const Text('SLJEDEĆE', style: _headerStyle), header: true),
                      for (final s in segments)
                        _row(
                          '${s.surahId} · ${s.surahName}',
                          Fmt.ayahRange(s.ayahFrom, s.ayahTo),
                          Fmt.relativeDay(s.lastRevisedAt),
                          Row(children: [
                            Text(Fmt.relativeDay(s.nextDueDate)),
                            if (s.nextDueDate != null && Fmt.daysFromToday(s.nextDueDate!) < 0) ...[
                              const SizedBox(width: 8),
                              const StatusBadge.late('kasni'),
                            ],
                          ]),
                          actions: s.isSelfReported ? _segmentActions(s) : null,
                        ),
                    ],
                  ),
          ),
        ),
        const SizedBox(width: 18),
        Expanded(
          flex: 5,
          child: AppCard(
            title: 'Greške po tipu',
            subtitle: 'zadnjih 30 dana · $total ${Fmt.plural(total, 'greška', 'greške', 'grešaka')}',
            child: mistakes.isEmpty
                ? const EmptyState('Nema zabilježenih grešaka u zadnjih 30 dana.', icon: Icons.sentiment_satisfied_alt)
                : Column(
                    children: [
                      for (final m in mistakes)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Row(children: [
                            SizedBox(width: 140, child: Text(m.name, style: const TextStyle(fontSize: 13))),
                            Expanded(child: ProgressLine(m.count / mistakes.first.count, color: m.color)),
                            SizedBox(width: 34, child: Text('${m.count}', textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w700))),
                          ]),
                        ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  static const _headerStyle = TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, letterSpacing: 0.4, color: AppColors.faint);

  Widget _row(String surah, String ayahs, String last, Widget next, {bool header = false, Widget? actions}) {
    final style = header ? _headerStyle : const TextStyle();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
      decoration: BoxDecoration(
        color: header ? AppColors.tableHeader : null,
        border: const Border(bottom: BorderSide(color: AppColors.rowLine)),
      ),
      child: Row(children: [
        Expanded(flex: 4, child: Text(surah, style: header ? style : const TextStyle(fontWeight: FontWeight.w600))),
        Expanded(flex: 2, child: Text(ayahs, style: style)),
        Expanded(flex: 3, child: Text(last, style: header ? style : const TextStyle(color: AppColors.muted))),
        Expanded(flex: 3, child: next),
        SizedBox(width: 150, child: actions),
      ]),
    );
  }
}

class _PlanTab extends StatefulWidget {
  const _PlanTab({required this.student, required this.activePlan, required this.archivedPlans, required this.onAddTask});
  final StudentOverview student;
  final Plan? activePlan;
  final List<Plan> archivedPlans;
  final VoidCallback onAddTask;

  @override
  State<_PlanTab> createState() => _PlanTabState();
}

class _PlanTabState extends State<_PlanTab> {
  PlanTaskStatus? _status;
  TaskType? _type;

  /// Odabran raniji plan; null znači aktivan plan.
  int? _archivedId;

  Plan? get _plan => widget.archivedPlans.where((p) => p.id == _archivedId).firstOrNull ?? widget.activePlan;

  Widget _planPicker() => Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: FilterDropdown<int>(
            label: 'Plan',
            allLabel: widget.activePlan == null ? 'nema aktivnog' : 'aktivni',
            width: 380,
            value: _plan?.isArchived ?? false ? _archivedId : null,
            options: {for (final p in widget.archivedPlans) p.id: '${p.title} (arhiviran)'},
            onChanged: (v) => setState(() => _archivedId = v),
          ),
        ),
      );

  void _editPlan([Plan? plan]) => showDialog<void>(
        context: context,
        builder: (_) => PlanDialog(
          studentId: widget.student.id,
          studentName: widget.student.fullName,
          plan: plan,
          hasActivePlan: widget.activePlan != null,
        ),
      );

  Future<void> _openSubmission(PlanTask task) async {
    try {
      final result = await context.read<SubmissionProvider>().get(filter: {'planTaskId': task.id}, pageSize: 1);
      if (mounted) await openDetails(context, SubmissionReviewScreen(submissionId: result.items.first.id));
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _cancel(PlanTask task) async {
    final provider = context.read<PlanTaskProvider>();
    final done = await confirmWithText(
      context,
      title: 'Otkazivanje zadatka',
      message: 'Otkazujete zadatak: ${task.type.label} · ${task.surahName} ${Fmt.ayahRange(task.ayahFrom, task.ayahTo)}. Učenik će dobiti razlog.',
      confirmLabel: 'Otkaži zadatak',
      fieldLabel: 'Razlog otkazivanja',
      onConfirm: (reason) => provider.cancel(task.id, reason),
    );
    if (done && mounted) showSuccess(context, 'Zadatak je otkazan.');
  }

  @override
  Widget build(BuildContext context) {
    final plan = _plan;
    if (plan == null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (widget.archivedPlans.isNotEmpty) _planPicker(),
        AppCard(
          child: EmptyState(
            'Učenik nema aktivan plan. Prvo kreirajte plan, pa dodajte zadatke.',
            icon: Icons.assignment_outlined,
            action: Wrap(spacing: 10, children: [
              ActionButton(label: 'Novi plan', icon: Icons.add, style: ActionStyle.primary, onPressed: _editPlan),
              const ActionButton(label: 'Novi zadatak', icon: Icons.add, onPressed: null, disabledReason: 'Prvo kreirajte plan za učenika.'),
            ]),
          ),
        ),
      ]);
    }

    final provider = context.read<PlanTaskProvider>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.archivedPlans.isNotEmpty) _planPicker(),
        AppCard(
          title: 'Plan: ${plan.title}',
          subtitle: '${Fmt.date(plan.startDate)} – ${Fmt.date(plan.endDate)}',
          actions: plan.isArchived
              ? const [StatusBadge('Arhiviran · samo za čitanje', StatusColors.cancelled)]
              : [
                  ActionButton(label: 'Uredi plan', small: true, onPressed: () => _editPlan(plan)),
                  ActionButton(label: 'Novi plan', small: true, onPressed: _editPlan),
                  ActionButton(label: 'Novi zadatak', icon: Icons.add, small: true, style: ActionStyle.primary, disabledReason: _planEndedReason(plan), onPressed: widget.onAddTask),
                ],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (plan.note != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(plan.note!, style: const TextStyle(color: AppColors.muted))),
              ProgressLine(plan.taskCount == 0 ? 0 : plan.completedTaskCount / plan.taskCount),
              const SizedBox(height: 6),
              Text('Završeno ${plan.completedTaskCount} od ${plan.taskCount} ${Fmt.plural(plan.taskCount, 'zadatka', 'zadatka', 'zadataka')}',
                  style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Wrap(spacing: 10, runSpacing: 10, children: [
          FilterDropdown<PlanTaskStatus>(
            label: 'Status',
            value: _status,
            options: {for (final s in PlanTaskStatus.values) s: s.label},
            onChanged: (v) => setState(() => _status = v),
          ),
          FilterDropdown<TaskType>(
            label: 'Tip',
            value: _type,
            options: {for (final t in TaskType.values) t: t.label},
            onChanged: (v) => setState(() => _type = v),
          ),
        ]),
        const SizedBox(height: 14),
        PagedTable<PlanTask>(
          filter: (plan.id, _status, _type),
          refreshOn: provider,
          load: (page, size) => provider.get(
            filter: {'planId': plan.id, 'status': _status?.apiName, 'type': _type?.apiName, 'newestFirst': true},
            page: page,
            pageSize: size,
          ),
          emptyText: 'Nema zadataka za odabrane filtere.',
          columns: [
            TableColumnDef('Tip', (t) => TaskTypeChip(t.type), width: 170),
            TableColumnDef(
              'Sura i ajeti',
              (t) => Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${t.surahName} ${Fmt.ayahRange(t.ayahFrom, t.ayahTo)}', style: const TextStyle(fontWeight: FontWeight.w600)),
                  if (t.instructions != null) Text(t.instructions!, style: const TextStyle(fontSize: 12, color: AppColors.faint)),
                ],
              ),
              flex: 4,
            ),
            TableColumnDef(
              'Rok',
              (t) => Wrap(spacing: 8, runSpacing: 2, children: [Text(Fmt.date(t.dueDate)), if (t.isOverdue) const StatusBadge.late('rok istekao')]),
              flex: 3,
            ),
            TableColumnDef(
              'Status',
              (t) => t.cancelReason == null
                  ? StatusBadge(t.status.label, t.status.colors)
                  : Tooltip(message: 'Razlog: ${t.cancelReason}', child: StatusBadge(t.status.label, t.status.colors)),
              flex: 2,
            ),
            TableColumnDef('', _taskActions, width: 300),
          ],
        ),
      ],
    );
  }

  Widget _taskActions(PlanTask t) {
    final pending = t.status == PlanTaskStatus.pending;
    final canCancel = pending || t.status == PlanTaskStatus.returned;
    final submissions = ActionButton(
      label: 'Predaje (${t.submissionCount})',
      small: true,
      disabledReason: t.submissionCount == 0 ? 'Učenik nije predao snimak.' : null,
      onPressed: () => _openSubmission(t),
    );
    if (_plan!.isArchived) return submissions;
    return Wrap(spacing: 6, runSpacing: 6, children: [
      submissions,
      ActionButton(
        label: 'Uredi',
        small: true,
        disabledReason: pending ? null : 'Uređuje se samo zadatak koji još nije predan.',
        onPressed: () => showDialog<void>(context: context, builder: (_) => TaskDialog(plan: _plan!, task: t)),
      ),
      ActionButton(
        label: 'Otkaži',
        small: true,
        style: ActionStyle.danger,
        disabledReason: canCancel
            ? null
            : (t.status == PlanTaskStatus.submitted ? 'Predan zadatak se ne može otkazati. Prvo pregledajte predaju.' : 'Zadatak je već zaključen.'),
        onPressed: () => _cancel(t),
      ),
    ]);
  }
}

class _AppointmentsTab extends StatefulWidget {
  const _AppointmentsTab({required this.studentId});
  final int studentId;

  @override
  State<_AppointmentsTab> createState() => _AppointmentsTabState();
}

class _AppointmentsTabState extends State<_AppointmentsTab> {
  AppointmentStatus? _status;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: FilterDropdown<AppointmentStatus>(
              label: 'Status',
              value: _status,
              options: {for (final s in AppointmentStatus.values) s: s.label},
              onChanged: (v) => setState(() => _status = v),
            ),
          ),
          const SizedBox(height: 14),
          _table(context.read<AppointmentProvider>()),
        ],
      );

  Widget _table(AppointmentProvider provider) {
    return PagedTable<Appointment>(
      filter: _status,
      refreshOn: provider,
      load: (page, size) => provider.get(filter: {'studentId': widget.studentId, 'status': _status?.apiName, 'newestFirst': true}, page: page, pageSize: size),
      emptyText: _status == null ? 'Učenik nema zakazanih termina.' : 'Nema termina za odabrani status.',
      columns: [
        TableColumnDef('Datum i vrijeme', (a) => Text(Fmt.dateTime(a.startAt), style: const TextStyle(fontWeight: FontWeight.w600)), flex: 3),
        TableColumnDef('Tip', (a) => Text('${a.typeName} · ${a.minutes} min'), flex: 3),
        TableColumnDef('Status', (a) => StatusBadge(a.status.label, a.status.colors), flex: 2),
        TableColumnDef('Napomena', (a) => Text(a.remark ?? '—', style: const TextStyle(color: AppColors.muted)), flex: 4),
        TableColumnDef('', (a) => AppointmentActions(a), width: 230),
      ],
    );
  }
}
