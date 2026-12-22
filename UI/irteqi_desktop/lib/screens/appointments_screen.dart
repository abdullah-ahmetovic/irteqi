import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/appointment.dart';
import '../models/enums.dart';
import '../models/json_helpers.dart';
import '../models/reference.dart';
import '../models/user.dart';
import '../providers/auth_provider.dart';
import '../providers/process_providers.dart';
import '../providers/reference_providers.dart';
import '../utils/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/navigation.dart';
import '../widgets/appointment_actions.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/form_fields.dart';
import '../widgets/master_screen.dart';

/// Termini učitelja grupisani po danima i fiksni raspored akademije (samo za čitanje).
/// Administrator ga otvara sa početne stranice: vidi termine svih učitelja i može ih otkazati.
class AppointmentsScreen extends StatefulWidget {
  const AppointmentsScreen({super.key, this.selected});

  /// Termin iz notifikacije: prikazuje se njegov dan, a red je istaknut.
  final Appointment? selected;

  @override
  State<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends State<AppointmentsScreen> {
  static const _pageSize = 15;

  late final _provider = context.read<AppointmentProvider>();
  late final _isAdmin = context.read<AuthProvider>().isAdmin;
  Map<int, String> _students = {}, _teachers = {}, _types = {};
  List<ScheduleSlot> _schedule = [];
  AppointmentStatus? _status;
  int? _typeId, _studentId, _teacherId;
  DateTime? _from = DateTime.now(), _to;
  int _page = 0;
  late Future<SearchResult<Appointment>> _data;

  @override
  void initState() {
    super.initState();
    if (widget.selected != null) {
      _from = _to = widget.selected!.startAt;
    } else if (_isAdmin) {
      // Početna stranica administratora prikazuje broj termina u tekućoj sedmici (ponedjeljak–nedjelja).
      final now = DateTime.now();
      _from = DateTime(now.year, now.month, now.day - now.weekday + 1);
      _to = DateTime(now.year, now.month, now.day - now.weekday + 7);
    }
    _data = _load();
    _provider.addListener(_refresh);
    _loadLists();
  }

  @override
  void dispose() {
    _provider.removeListener(_refresh);
    super.dispose();
  }

  /// Kad zadnji termin sa stranice ispadne iz filtera (npr. poslije potvrde), prikazuje se prethodna stranica.
  Future<SearchResult<Appointment>> _load() async {
    final result = await _loadPage();
    if (result.items.isNotEmpty || _page == 0) return result;
    _page--;
    return _load();
  }

  Future<SearchResult<Appointment>> _loadPage() => _provider.get(
        filter: {
          'status': _status?.apiName,
          'appointmentTypeId': _typeId,
          'studentId': _studentId,
          'teacherId': _teacherId,
          'from': Fmt.apiDateOrNull(_from),
          'to': Fmt.apiDateOrNull(_to),
        },
        page: _page,
        pageSize: _pageSize,
      );

  void _refresh() => setState(() {
        _data = _load();
      });

  void _filter(VoidCallback change) {
    change();
    _page = 0;
    _refresh();
  }

  Future<void> _loadLists() async {
    try {
      final loadingStudents = context.read<StudentProvider>().getAll();
      final loadingTypes = context.read<AppointmentTypeProvider>().getAll();
      final loadingSchedule = context.read<ScheduleSlotProvider>().getAll();
      final loadingTeachers = _isAdmin ? context.read<TeacherProvider>().getAll() : Future.value(const <Teacher>[]);
      await Future.wait([loadingStudents, loadingTypes, loadingSchedule, loadingTeachers]);
      final students = await loadingStudents, types = await loadingTypes, schedule = await loadingSchedule, teachers = await loadingTeachers;
      if (!mounted) return;
      setState(() {
        _students = {for (final s in students) s.id: s.fullName};
        _teachers = {for (final t in teachers) t.id: t.fullName};
        _types = {for (final t in types) t.id: t.name};
        _schedule = schedule;
      });
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MasterScreen(
      section: _isAdmin ? AppSection.home : AppSection.appointments,
      title: 'Termini',
      subtitle: 'Zakazana preslušavanja i ispiti',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_isAdmin) const BackRow(children: [Text('Termini svih učitelja', style: TextStyle(fontWeight: FontWeight.w600))]),
          Wrap(spacing: 10, runSpacing: 10, children: [
            FilterDropdown<AppointmentStatus>(
              label: 'Status',
              value: _status,
              options: {for (final s in AppointmentStatus.values) s: s.label},
              onChanged: (v) => _filter(() => _status = v),
            ),
            FilterDropdown<int>(label: 'Tip', value: _typeId, options: _types, onChanged: (v) => _filter(() => _typeId = v)),
            FilterDropdown<int>(
                label: 'Učenik', width: 240, value: _studentId, options: _students, onChanged: (v) => _filter(() => _studentId = v)),
            if (_isAdmin)
              FilterDropdown<int>(
                  label: 'Učitelj', width: 240, value: _teacherId, options: _teachers, onChanged: (v) => _filter(() => _teacherId = v)),
            DateFilter(label: 'Od', value: _from, onChanged: (v) => _filter(() => _from = v)),
            DateFilter(label: 'Do', value: _to, onChanged: (v) => _filter(() => _to = v)),
          ]),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 13,
                child: AppCard(
                  padding: EdgeInsets.zero,
                  child: FutureView(
                    future: _data,
                    onRetry: _refresh,
                    builder: (result) => result.items.isEmpty
                        ? const EmptyState('Nema termina za odabrane filtere.', icon: Icons.event_busy_outlined)
                        : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _days(result)),
                  ),
                ),
              ),
              const SizedBox(width: 18),
              Expanded(flex: 7, child: _scheduleCard()),
            ],
          ),
        ],
      ),
    );
  }

  /// Termini stižu poredani po vremenu, pa se novi dan prepoznaje po promjeni datuma.
  List<Widget> _days(SearchResult<Appointment> result) {
    final widgets = <Widget>[];
    String? day;
    for (final a in result.items) {
      final date = Fmt.date(a.startAt);
      if (date != day) {
        day = date;
        widgets.add(Container(
          color: AppColors.tableHeader,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
          child: Row(children: [
            Text('${Fmt.capitalize(Fmt.dayName(a.startAt))}, $date', style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(width: 10),
            Text(Fmt.relativeDay(a.startAt), style: const TextStyle(fontSize: 12, color: AppColors.faint)),
          ]),
        ));
      }
      widgets.add(_row(a));
    }
    final pages = (result.count / _pageSize).ceil();
    widgets.add(Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      child: Row(children: [
        Expanded(
          child: Text('Prikazano ${result.items.length} od ${result.count}', style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
        ),
        if (pages > 1) ...[
          IconButton(tooltip: 'Prethodna stranica', onPressed: _page == 0 ? null : () => _goTo(_page - 1), icon: const Icon(Icons.chevron_left)),
          Text('${_page + 1} / $pages'),
          IconButton(tooltip: 'Sljedeća stranica', onPressed: _page + 1 >= pages ? null : () => _goTo(_page + 1), icon: const Icon(Icons.chevron_right)),
        ],
      ]),
    ));
    return widgets;
  }

  void _goTo(int page) {
    _page = page;
    _refresh();
  }

  Widget _row(Appointment a) {
    final note = a.remark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      decoration: BoxDecoration(
        color: a.id == widget.selected?.id ? AppColors.primary50 : null,
        border: const Border(bottom: BorderSide(color: AppColors.rowLine)),
      ),
      child: Row(children: [
        SizedBox(width: 60, child: Text(Fmt.time(a.startAt), style: const TextStyle(fontWeight: FontWeight.w700))),
        Expanded(
          flex: 5,
          child: UserCell(
            userId: a.studentId,
            name: a.studentName,
            imagePath: a.studentImagePath,
            subtitle: '${a.typeName} · ${a.minutes} min',
            size: 30,
          ),
        ),
        if (_isAdmin)
          Expanded(
            flex: 4,
            child: UserCell(userId: a.teacherId, name: a.teacherName, imagePath: a.teacherImagePath, subtitle: 'učitelj', size: 26),
          ),
        const SizedBox(width: 12),
        Expanded(
          flex: 5,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            StatusBadge(a.status.label, a.status.colors),
            if (note != null)
              Padding(padding: const EdgeInsets.only(top: 3), child: Text(note, style: const TextStyle(fontSize: 12, color: AppColors.muted))),
          ]),
        ),
        SizedBox(width: 200, child: Align(alignment: Alignment.centerRight, child: AppointmentActions(a))),
      ]),
    );
  }

  Widget _scheduleCard() => AppCard(
        title: 'Raspored termina akademije',
        subtitle: 'fiksni',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final s in _schedule)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(children: [
                  Expanded(flex: 4, child: Text(s.day.label, style: const TextStyle(fontWeight: FontWeight.w600))),
                  Expanded(flex: 4, child: Text('${s.startTime}–${s.endTime}')),
                  Text('po ${s.slotMinutes} min', style: const TextStyle(color: AppColors.muted)),
                ]),
              ),
            const SizedBox(height: 10),
            const Text('Raspored je isti za sve učitelje. Uređuje ga administrator u referentnim podacima.',
                style: TextStyle(fontSize: 12.5, color: AppColors.faint)),
          ],
        ),
      );
}
