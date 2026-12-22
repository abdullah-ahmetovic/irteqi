import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/json_helpers.dart';
import '../models/enrollment.dart';
import '../models/enums.dart';
import '../models/user.dart';
import '../providers/notification_provider.dart';
import '../providers/process_providers.dart';
import '../utils/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/navigation.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/form_fields.dart';
import '../widgets/master_screen.dart';
import '../widgets/paged_table.dart';

/// Zahtjevi za upis: lista lijevo, detalji i odluka desno.
class EnrollmentsScreen extends StatefulWidget {
  const EnrollmentsScreen({super.key, this.selected});

  /// Zahtjev koji se odmah otvara (klik na notifikaciju).
  final Enrollment? selected;

  @override
  State<EnrollmentsScreen> createState() => _EnrollmentsScreenState();
}

class _EnrollmentsScreenState extends State<EnrollmentsScreen> {
  String _text = '';
  EnrollmentStatus? _status;
  DateTime? _from, _to;
  late Enrollment? _selected = widget.selected;

  @override
  Widget build(BuildContext context) {
    final provider = context.read<EnrollmentProvider>();
    final pending = context.watch<NotificationProvider>().pendingEnrollments;
    return MasterScreen(
      section: AppSection.enrollments,
      title: 'Zahtjevi za upis',
      subtitle: pending == 0
          ? 'Nema zahtjeva koji čekaju odluku'
          : '$pending ${Fmt.plural(pending, 'zahtjev čeka', 'zahtjeva čekaju', 'zahtjeva čeka')} odluku',
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 7,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(spacing: 10, runSpacing: 10, children: [
                  SearchBox(hint: 'Pretraži po imenu...', width: 230, onChanged: (v) => setState(() => _text = v)),
                  FilterDropdown<EnrollmentStatus>(
                    label: 'Status',
                    value: _status,
                    options: {for (final s in EnrollmentStatus.values) s: s.label},
                    onChanged: (v) => setState(() => _status = v),
                  ),
                  DateFilter(label: 'Od', value: _from, onChanged: (v) => setState(() => _from = v)),
                  DateFilter(label: 'Do', value: _to, onChanged: (v) => setState(() => _to = v)),
                ]),
                const SizedBox(height: 14),
                PagedTable<Enrollment>(
                  filter: (_text, _status, _from, _to),
                  refreshOn: provider,
                  load: (page, size) => provider.get(
                    filter: {
                      'text': _text,
                      'status': _status?.apiName,
                      'from': Fmt.apiDateOrNull(_from),
                      'to': Fmt.apiDateOrNull(_to),
                    },
                    page: page,
                    pageSize: size,
                  ),
                  onRowTap: (e) => setState(() => _selected = e),
                  isSelected: (e) => e.id == _selected?.id,
                  emptyText: 'Nema zahtjeva za odabrane filtere.',
                  columns: [
                    TableColumnDef('Učenik', (e) => UserCell(userId: e.studentId, name: e.studentName, imagePath: e.studentImagePath), flex: 5),
                    TableColumnDef('Datum', (e) => Text(Fmt.date(e.createdAt)), flex: 3),
                    TableColumnDef('Nivo', (e) => Text(e.profile?.levelName ?? '—'), flex: 3),
                    TableColumnDef('Cilj', (e) => Text(e.profile?.goal.label ?? '—'), flex: 3),
                    TableColumnDef('Status', (e) => StatusBadge(e.status.label, e.status.colors), flex: 3),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            flex: 5,
            child: _selected == null
                ? const AppCard(child: EmptyState('Odaberite zahtjev da vidite detalje.', icon: Icons.touch_app_outlined))
                : _EnrollmentDetails(
                    key: ValueKey((_selected!.id, _selected!.status)),
                    enrollment: _selected!,
                    onChanged: (e) => setState(() => _selected = e),
                  ),
          ),
        ],
      ),
    );
  }
}

class _EnrollmentDetails extends StatefulWidget {
  const _EnrollmentDetails({super.key, required this.enrollment, required this.onChanged});
  final Enrollment enrollment;
  final ValueChanged<Enrollment> onChanged;

  @override
  State<_EnrollmentDetails> createState() => _EnrollmentDetailsState();
}

class _EnrollmentDetailsState extends State<_EnrollmentDetails> {
  final _formKey = GlobalKey<FormState>();
  late final _provider = context.read<EnrollmentProvider>();
  List<Teacher> _teachers = [];
  int? _teacherId;

  Enrollment get _enrollment => widget.enrollment;

  @override
  void initState() {
    super.initState();
    if (_enrollment.status == EnrollmentStatus.pending) _loadTeachers();
  }

  Future<void> _loadTeachers() async {
    try {
      final teachers = await context.read<TeacherProvider>().getAll();
      if (mounted) setState(() => _teachers = teachers);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _finish(Future<bool> dialog, String success) async {
    final counters = context.read<NotificationProvider>();
    if (!await dialog || !mounted) return;
    showSuccess(context, success);
    final updated = await _provider.getById(_enrollment.id);
    await counters.refreshCounters();
    if (mounted) widget.onChanged(updated);
  }

  Future<void> _approve() async {
    if (!_formKey.currentState!.validate()) return;
    final teacher = _teachers.firstWhere((t) => t.id == _teacherId);
    await _finish(
      confirmAction(
        context,
        title: 'Odobravanje upisa',
        message: 'Odobriti upis: ${_enrollment.studentName}, učitelj ${teacher.fullName}?\n\nUčitelj se poslije odobrenja ne može promijeniti.',
        confirmLabel: 'Odobri i dodijeli',
        onConfirm: () => _provider.approve(_enrollment.id, teacher.id),
      ),
      'Upis je odobren, učitelj je dodijeljen.',
    );
  }

  Future<void> _reject() => _finish(
        confirmWithText(
          context,
          title: 'Odbijanje zahtjeva',
          message: 'Odbijate zahtjev za upis: ${_enrollment.studentName}. Učenik će dobiti razlog.',
          confirmLabel: 'Odbij zahtjev',
          fieldLabel: 'Razlog odbijanja',
          onConfirm: (reason) => _provider.reject(_enrollment.id, reason),
        ),
        'Zahtjev je odbijen.',
      );

  Future<void> _complete() => _finish(
        confirmWithText(
          context,
          title: 'Završetak članstva',
          message: 'Završavate članstvo: ${_enrollment.studentName}. Aktivni plan se arhivira, a nepredani zadaci i budući termini se otkazuju.',
          confirmLabel: 'Završi članstvo',
          fieldLabel: 'Razlog završetka',
          onConfirm: (reason) => _provider.complete(_enrollment.id, reason),
        ),
        'Članstvo je završeno.',
      );

  @override
  Widget build(BuildContext context) {
    final e = _enrollment;
    final p = e.profile;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(
              child: UserCell(
                userId: e.studentId,
                name: e.studentName,
                imagePath: e.studentImagePath,
                subtitle: [
                  'zahtjev od ${Fmt.date(e.createdAt)}',
                  if (p != null) Fmt.age(p.dateOfBirth),
                  if (e.cityName != null) e.cityName!,
                ].join(' · '),
                size: 44,
              ),
            ),
            StatusBadge(e.status.label, e.status.colors),
          ]),
          const Padding(padding: EdgeInsets.symmetric(vertical: 14), child: Divider()),
          if (p != null) ...[
            FieldRow(InfoField('Nivo', p.levelName), InfoField('Cilj', p.goal.label)),
            const SizedBox(height: 12),
            FieldRow(InfoField('Vrijeme dnevno', '${p.dailyMinutes} min'), InfoField('E-mail', e.studentEmail)),
            const SizedBox(height: 12),
            InfoField('Datum rođenja', Fmt.date(p.dateOfBirth)),
            if (p.goalNote != null) ...[const SizedBox(height: 12), InfoField('Opis cilja', p.goalNote!)],
            const SizedBox(height: 12),
          ],
          const Text('Prethodno naučeno gradivo', style: TextStyle(fontSize: 12, color: AppColors.faint)),
          const SizedBox(height: 6),
          if (e.priorSegments.isEmpty)
            const Text('Učenik nije prijavio naučeno gradivo.')
          else
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final s in e.priorSegments)
                StatusBadge('${s.surahId} · ${s.surahName} ${Fmt.ayahRange(s.ayahFrom, s.ayahTo)}', StatusColors.neutral),
            ]),
          if (e.note != null) ...[const SizedBox(height: 12), InfoField('Napomena učenika', '„${e.note}“')],
          const Padding(padding: EdgeInsets.symmetric(vertical: 14), child: Divider()),
          switch (e.status) {
            EnrollmentStatus.pending => _decision(),
            EnrollmentStatus.confirmed => _confirmed(),
            _ => _closed(),
          },
        ],
      ),
    );
  }

  Widget _decision() => Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteractionIfError,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LabeledField(
              label: 'Dodijeli učitelja',
              required: true,
              child: SearchSelect<int>(
                key: ValueKey(_teachers.length),
                initialValue: _teacherId,
                hint: 'Odaberite učitelja',
                options: [
                  for (final t in _teachers)
                    SelectOption(
                      t.id,
                      t.fullName,
                      leading: UserAvatar(userId: t.id, name: t.fullName, imagePath: t.imagePath, size: 26),
                      enabled: !t.isFull,
                      trailing: t.isFull ? 'popunjen kapacitet (${t.activeStudents}/${t.maxStudents})' : '${t.activeStudents}/${t.maxStudents}',
                    ),
                ],
                validator: (v) => v == null ? 'Odaberite učitelja.' : null,
                onChanged: (v) => _teacherId = v,
              ),
            ),
            const SizedBox(height: 18),
            Wrap(alignment: WrapAlignment.end, spacing: 10, runSpacing: 10, children: [
              ActionButton(label: 'Odbij zahtjev', icon: Icons.close, style: ActionStyle.danger, onPressed: _reject),
              ActionButton(label: 'Odobri i dodijeli', icon: Icons.check, style: ActionStyle.primary, onPressed: _approve),
            ]),
          ],
        ),
      );

  Widget _confirmed() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FieldRow(
            InfoField('Učitelj', _enrollment.assignedTeacherName ?? '—'),
            InfoField('Odobreno', '${Fmt.date(_enrollment.decidedAt)} · ${_enrollment.decidedByName ?? '—'}'),
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerRight,
            child: ActionButton(label: 'Završi članstvo', style: ActionStyle.warning, onPressed: _complete),
          ),
        ],
      );

  Widget _closed() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_enrollment.decidedAt != null)
            InfoField('Odluka', '${Fmt.date(_enrollment.decidedAt)} · ${_enrollment.decidedByName ?? '—'}'),
          if (_enrollment.rejectionReason != null) ...[const SizedBox(height: 12), InfoField('Razlog', _enrollment.rejectionReason!)],
          if (_enrollment.decidedAt == null) const Text('Učenik je povukao zahtjev.'),
        ],
      );
}
