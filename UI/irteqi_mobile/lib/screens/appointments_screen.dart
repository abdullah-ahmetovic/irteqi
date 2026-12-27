import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/appointment.dart';
import '../models/enums.dart';
import '../models/json_helpers.dart';
import '../models/reference.dart';
import '../providers/notification_provider.dart';
import '../providers/process_providers.dart';
import '../providers/reference_providers.dart';
import '../utils/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/navigation.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/live_page.dart';
import '../widgets/master_screen.dart';
import 'new_appointment_screen.dart';

/// Termini učenika: nadolazeći i prošli sa filterom po statusu, otkazivanje i dugme za novi termin.
class AppointmentsScreen extends StatefulWidget {
  const AppointmentsScreen({super.key, this.showPast = false});

  /// Otvara karticu „Prošli“ (notifikacija o terminu koji je prošao).
  final bool showPast;

  @override
  State<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends State<AppointmentsScreen> {
  /// Najviše zakazanih termina unaprijed (isto pravilo provjerava i API).
  static const _maxActive = 2;

  late final _appointments = context.read<AppointmentProvider>();
  late final _changes = Listenable.merge([_appointments, context.read<NotificationProvider>()]);
  late Future<(List<ScheduleSlot>, int)> _booking = _loadBooking();

  /// Filter po statusu za obje kartice; null znači svi.
  AppointmentStatus? _status;
  final _filterScroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _changes.addListener(_refresh);
  }

  @override
  void dispose() {
    _changes.removeListener(_refresh);
    _filterScroll.dispose();
    super.dispose();
  }

  // Vitičaste zagrade: setState ne smije vratiti Future, inače se ekran u debug načinu ne osvježi.
  void _refresh() => setState(() {
        _booking = _loadBooking();
      });

  /// Raspored akademije i broj termina koje učenik već ima zakazane.
  Future<(List<ScheduleSlot>, int)> _loadBooking() async {
    final schedule = context.read<ScheduleSlotProvider>().getAll();
    final upcoming = _appointments.getAll(filter: {'upcoming': true, 'onlyActive': true});
    await Future.wait([schedule, upcoming]);
    return (await schedule, (await upcoming).where((a) => a.startAt.isAfter(DateTime.now())).length);
  }

  /// Zakazani termin se odmah vidi, i kad je učenik gledao prošle ili drugi status.
  Future<void> _book(BuildContext context, Set<WeekDay> days) async {
    final booked = await openDetails<bool>(context, NewAppointmentScreen(days: days));
    if (booked != true || !context.mounted) return;
    setState(() => _status = null);
    _filterScroll.jumpTo(0);
    DefaultTabController.of(context).animateTo(0);
  }

  String? _blockedReason(AsyncSnapshot<(List<ScheduleSlot>, int)> snapshot) => switch (snapshot) {
        AsyncSnapshot(data: ([], _)) => 'Raspored termina još nije objavljen.',
        AsyncSnapshot(data: (_, >= _maxActive)) =>
          'Već imate $_maxActive zakazana termina. Novi možete zakazati kad jedan prođe ili ga otkažete.',
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    return MasterScreen(
      section: AppSection.appointments,
      title: 'Termini',
      child: DefaultTabController(
        length: 2,
        initialIndex: widget.showPast ? 1 : 0,
        child: Column(
          children: [
            const Material(color: Colors.white, child: TabBar(tabs: [Tab(text: 'Nadolazeći'), Tab(text: 'Prošli')])),
            _statusFilter(),
            Expanded(
              child: TabBarView(
                children: [
                  _list(upcoming: true, emptyText: 'Nemate zakazanih termina.'),
                  _list(upcoming: false, emptyText: 'Još nemate prošlih termina.'),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: FutureBuilder(
                future: _booking,
                builder: (context, snapshot) => snapshot.hasError
                    ? WideButton(label: 'Osvježi', icon: Icons.refresh, outlined: true, onPressed: _refresh)
                    : WideButton(
                        label: 'Zakaži termin',
                        icon: Icons.add,
                        disabledReason: _blockedReason(snapshot),
                        onPressed: snapshot.hasData ? () => _book(context, {for (final s in snapshot.data!.$1) s.day}) : null,
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusFilter() => SingleChildScrollView(
        controller: _filterScroll,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        child: Row(
          children: [
            for (final status in [null, ...AppointmentStatus.values])
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(status?.label ?? 'Svi'),
                  selected: _status == status,
                  onSelected: (_) => setState(() => _status = status),
                ),
              ),
          ],
        ),
      );

  Widget _list({required bool upcoming, required String emptyText}) {
    final status = _status;
    return PagedList<Appointment>(
      filter: status,
      load: (page) => _appointments.get(filter: {'upcoming': upcoming, 'status': status?.apiName}, page: page),
      refreshOn: [_changes],
      emptyText: status == null ? emptyText : 'Nema termina sa statusom „${status.label}“.',
      itemBuilder: _AppointmentCard.new,
    );
  }
}

class _AppointmentCard extends StatelessWidget {
  const _AppointmentCard(this.appointment);
  final Appointment appointment;

  Future<void> _cancel(BuildContext context) async {
    final a = appointment;
    final done = await confirmWithText(
      context,
      title: 'Otkazivanje termina',
      message: '${a.typeName}, ${Fmt.dateTime(a.startAt)}. Učitelj će dobiti obavijest i razlog.',
      confirmLabel: 'Otkaži termin',
      fieldLabel: 'Razlog otkazivanja',
      onConfirm: (reason) => context.read<AppointmentProvider>().cancel(a.id, reason),
    );
    if (done && context.mounted) showSuccess(context, 'Termin je otkazan.');
  }

  @override
  Widget build(BuildContext context) {
    final a = appointment;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              UserAvatar(userId: a.teacherId, name: a.teacherName, imagePath: a.teacherImagePath, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${Fmt.capitalize(Fmt.shortDay(a.startAt))} ${Fmt.date(a.startAt)} u ${Fmt.time(a.startAt)}',
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text('${a.typeName} · ${a.minutes} min · ${a.teacherName}',
                        style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(a.status.label, a.status.colors),
            ],
          ),
          if (a.studentNote != null) _note('Preslušava se', a.studentNote!),
          if (a.teacherNote != null) _note('Napomena učitelja', a.teacherNote!),
          if (a.cancelReason != null) _note(a.reasonLabel, a.cancelReason!),
          if (a.isActive && a.startAt.isAfter(DateTime.now())) ...[
            const SizedBox(height: 12),
            WideButton(
              label: 'Otkaži termin',
              outlined: true,
              disabledReason: a.canCancel ? null : 'Termin se može otkazati najkasnije 2 sata prije početka.',
              onPressed: () => _cancel(context),
            ),
          ],
        ],
      ),
    );
  }

  Widget _note(String label, String text) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text('$label: $text', style: const TextStyle(fontSize: 13)),
      );
}
