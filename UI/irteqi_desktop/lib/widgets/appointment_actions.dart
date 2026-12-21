import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/appointment.dart';
import '../models/enums.dart';
import '../providers/auth_provider.dart';
import '../providers/notification_provider.dart';
import '../providers/process_providers.dart';
import '../utils/formatters.dart';
import 'common.dart';
import 'dialogs.dart';

/// Dugmad za termin, zavisno od statusa. Koristi ih početni ekran i ekran „Termini“.
/// Dozvoljene prelaze provjerava i API (state machine); ovdje se nedozvoljene radnje ne nude.
class AppointmentActions extends StatelessWidget {
  const AppointmentActions(this.appointment, {super.key});
  final Appointment appointment;

  String get _description =>
      '${appointment.studentName}, ${Fmt.date(appointment.startAt)} u ${Fmt.time(appointment.startAt)} (${appointment.typeName})';

  Future<void> _run(BuildContext context, Future<bool> dialog, String success) async {
    final counters = context.read<NotificationProvider>();
    if (!await dialog) return;
    if (context.mounted) showSuccess(context, success);
    await counters.refreshCounters();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.read<AppointmentProvider>();
    final a = appointment;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      alignment: WrapAlignment.end,
      children: switch (a.status) {
        // Administrator samo otkazuje; potvrđuje, odbija i označava održanim učitelj.
        AppointmentStatus.pending || AppointmentStatus.confirmed when context.read<AuthProvider>().isAdmin => [_cancelButton(context)],
        AppointmentStatus.pending => [
            ActionButton(
              label: 'Potvrdi',
              small: true,
              style: ActionStyle.primary,
              disabledReason: a.hasStarted ? 'Termin je već počeo, pa se ne može potvrditi.' : null,
              onPressed: () => _run(
                context,
                confirmAction(
                  context,
                  title: 'Potvrda termina',
                  message: 'Potvrditi termin: $_description?',
                  confirmLabel: 'Potvrdi termin',
                  onConfirm: () => provider.confirm(a.id),
                ),
                'Termin je potvrđen.',
              ),
            ),
            ActionButton(
              label: 'Odbij',
              small: true,
              style: ActionStyle.danger,
              onPressed: () => _run(
                context,
                confirmWithText(
                  context,
                  title: 'Odbijanje termina',
                  message: 'Odbijate termin: $_description. Učenik će dobiti razlog.',
                  confirmLabel: 'Odbij termin',
                  fieldLabel: 'Razlog odbijanja',
                  onConfirm: (reason) => provider.reject(a.id, reason),
                ),
                'Termin je odbijen.',
              ),
            ),
          ],
        AppointmentStatus.confirmed => [
            ActionButton(
              label: 'Označi održan',
              small: true,
              disabledReason: a.hasStarted ? null : 'Termin još nije počeo. „Održan“ se može označiti nakon ${Fmt.time(a.startAt)}.',
              onPressed: () => _run(
                context,
                confirmWithText(
                  context,
                  title: 'Održan termin',
                  message: 'Termin je održan: $_description.',
                  confirmLabel: 'Označi održan',
                  fieldLabel: 'Napomena',
                  required: false,
                  danger: false,
                  onConfirm: (note) => provider.complete(a.id, note.isEmpty ? null : note),
                ),
                'Termin je označen kao održan.',
              ),
            ),
            _cancelButton(context),
          ],
        _ => const [],
      },
    );
  }

  Widget _cancelButton(BuildContext context) {
    final isAdmin = context.read<AuthProvider>().isAdmin;
    return ActionButton(
      label: 'Otkaži',
      small: true,
      style: ActionStyle.danger,
      onPressed: () => _run(
        context,
        confirmWithText(
          context,
          title: 'Otkazivanje termina',
          message: 'Otkazujete termin: $_description. ${isAdmin ? 'Učenik i učitelj će dobiti razlog.' : 'Učenik će dobiti razlog.'}',
          confirmLabel: 'Otkaži termin',
          fieldLabel: 'Razlog otkazivanja',
          onConfirm: (reason) => context.read<AppointmentProvider>().cancel(appointment.id, reason),
        ),
        'Termin je otkazan.',
      ),
    );
  }
}
