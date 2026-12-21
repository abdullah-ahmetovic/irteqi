import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/appointment.dart';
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

/// Termini učenika: nadolazeći i prošli, otkazivanje i dugme za novi termin.
class AppointmentsScreen extends StatefulWidget {
  const AppointmentsScreen({super.key});

  @override
  State<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends State<AppointmentsScreen> {
  late final Future<List<ScheduleSlot>> _schedule = context.read<ScheduleSlotProvider>().getAll();

  @override
  Widget build(BuildContext context) {
    return MasterScreen(
      section: AppSection.appointments,
      title: 'Termini',
      child: DefaultTabController(
        length: 2,
        child: Column(
          children: [
            const Material(color: Colors.white, child: TabBar(tabs: [Tab(text: 'Nadolazeći'), Tab(text: 'Prošli')])),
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
                future: _schedule,
                builder: (context, snapshot) => WideButton(
                  label: 'Zakaži termin',
                  icon: Icons.add,
                  disabledReason: snapshot.hasError
                      ? snapshot.error.toString()
                      : snapshot.data?.isEmpty ?? false
                          ? 'Raspored termina još nije objavljen.'
                          : null,
                  onPressed: snapshot.hasData
                      ? () => openDetails<void>(context, NewAppointmentScreen(days: {for (final s in snapshot.data!) s.day}))
                      : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _list({required bool upcoming, required String emptyText}) {
    final provider = context.read<AppointmentProvider>();
    return PagedList<Appointment>(
      load: (page) => provider.get(filter: {'upcoming': upcoming}, page: page),
      refreshOn: [provider, context.read<NotificationProvider>()],
      emptyText: emptyText,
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
              const IconBox(Icons.calendar_today_outlined),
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
              StatusBadge(a.status.label, a.status.colors),
            ],
          ),
          if (a.studentNote != null) _note('Preslušava se', a.studentNote!),
          if (a.teacherNote != null) _note('Napomena učitelja', a.teacherNote!),
          if (a.cancelReason != null) _note('Razlog', a.cancelReason!),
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
