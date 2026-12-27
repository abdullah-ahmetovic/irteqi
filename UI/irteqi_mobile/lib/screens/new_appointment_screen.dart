import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/appointment.dart';
import '../models/enums.dart';
import '../models/reference.dart';
import '../providers/api_client.dart';
import '../providers/process_providers.dart';
import '../providers/reference_providers.dart';
import '../utils/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/navigation.dart';
import '../utils/validators.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/form_fields.dart';
import '../widgets/live_page.dart';
import '../widgets/master_screen.dart';

/// Novi termin: tip → dan → slobodno vrijeme učitelja → napomena.
class NewAppointmentScreen extends StatefulWidget {
  const NewAppointmentScreen({super.key, required this.days});

  /// Dani u sedmici kad akademija ima termine.
  final Set<WeekDay> days;

  @override
  State<NewAppointmentScreen> createState() => _NewAppointmentScreenState();
}

class _NewAppointmentScreenState extends State<NewAppointmentScreen> with FormSubmit {
  /// Termin se zakazuje najviše 30 dana unaprijed.
  static const _maxDaysAhead = 30;

  final _note = TextEditingController();
  late Future<List<AppointmentType>> _types = context.read<AppointmentTypeProvider>().getAll();
  int? _typeId;
  DateTime? _date;
  Future<List<FreeSlot>>? _slots;
  FreeSlot? _slot;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  bool _hasSchedule(DateTime date) => widget.days.contains(WeekDay.values[date.weekday - 1]);

  void _selectDate(DateTime date) => setState(() {
        _date = date;
        _slot = null;
        _slots = context.read<AppointmentProvider>().getFreeSlots(date, _typeId);
      });

  Future<void> _book() async {
    final slot = _slot!;
    if (!formKey.currentState!.validate()) return;
    final confirmed = await confirmAction(
      context,
      title: 'Zakazivanje termina',
      message: 'Da li želite zakazati termin: ${Fmt.dayName(_date!)}, ${Fmt.date(_date)} u ${slot.time}?',
      confirmLabel: 'Zakaži',
      onConfirm: () async {},
    );
    if (!confirmed || !mounted) return;
    final booked = await submit(
        () => context.read<AppointmentProvider>().book(typeId: _typeId!, startAt: slot.startAt, note: _note.text.trim()));
    if (!mounted) return;
    if (booked) {
      showSuccess(context, 'Zahtjev za termin je poslan. Učitelj ga treba potvrditi.');
      Navigator.pop(context, true);
    } else {
      // Termin je možda u međuvremenu zauzet, pa se slobodna vremena učitaju ponovo.
      _selectDate(_date!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final teacher = context.watch<EnrollmentProvider>().mine;
    final slot = _slot;
    final closedDays = WeekDay.values.where((d) => !widget.days.contains(d)).map((d) => d.label.toLowerCase());
    return MasterScreen(
      section: AppSection.appointments,
      title: 'Novi termin',
      isDetails: true,
      child: FormPage(
        formKey: formKey,
        error: error,
        children: [
          if (teacher?.teacherName != null)
            AppCard(
              child: Row(
                children: [
                  UserAvatar(userId: teacher!.teacherId!, name: teacher.teacherName!, imagePath: teacher.teacherImagePath, size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Vaš učitelj', style: TextStyle(fontSize: 12, color: AppColors.muted)),
                        Text(teacher.teacherName!, style: const TextStyle(fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          LabeledField(label: 'Tip termina', required: true, child: _typeField()),
          const SizedBox(height: 14),
          LabeledField(label: 'Datum', required: true, child: _dayStrip()),
          if (closedDays.isNotEmpty) _hint('${Fmt.capitalize(closedDays.join(', '))}: nema termina po rasporedu akademije.'),
          if (_date != null) ...[
            const SizedBox(height: 14),
            LabeledField(
              label: 'Slobodni termini — ${Fmt.dayName(_date!)}, ${Fmt.shortDate(_date!)}',
              required: true,
              child: _slotGrid(),
            ),
            _hint('Zauzeti termini se ne prikazuju.'),
          ],
          const SizedBox(height: 14),
          LabeledField(
            label: 'Šta ćete preslušati?',
            child: TextFormField(
              controller: _note,
              maxLength: 300,
              validator: (v) => Validators.length(v, 'Napomena', max: 300, required: false),
              decoration: const InputDecoration(hintText: 'npr. El-Mulk 1–30', helperText: 'Opcionalno, do 300 znakova.'),
            ),
          ),
          const SizedBox(height: 10),
          const InfoBox('Termin možete otkazati najkasnije 2 sata prije početka.'),
          const SizedBox(height: 16),
          WideButton(
            label: slot == null ? 'Zakaži termin' : 'Zakaži termin · ${Fmt.shortDay(_date!)} ${Fmt.shortDate(_date!)} u ${slot.time}',
            busy: busy,
            disabledReason: slot == null ? 'Odaberite dan i slobodno vrijeme.' : null,
            onPressed: _book,
          ),
        ],
      ),
    );
  }

  Widget _hint(String text) =>
      Padding(padding: const EdgeInsets.only(top: 6), child: Text(text, style: const TextStyle(fontSize: 12, color: AppColors.faint)));

  Widget _typeField() => FutureBuilder(
        future: _types,
        builder: (context, snapshot) => snapshot.hasError
            ? _retry(snapshot.error!, () => setState(() { _types = context.read<AppointmentTypeProvider>().getAll(); }))
            : DropdownButtonFormField<int>(
                key: ValueKey(snapshot.hasData),
                initialValue: _typeId,
                isExpanded: true,
                hint: const Text('Odaberite'),
                items: [
                  for (final t in snapshot.data ?? <AppointmentType>[])
                    DropdownMenuItem(value: t.id, child: Text('${t.name} (${t.defaultMinutes} min)')),
                ],
                onChanged: (v) {
                  _typeId = v;
                  if (_date != null) _selectDate(_date!);
                },
                validator: (v) => v == null ? 'Odaberite tip termina.' : null,
              ),
      );

  /// Naredni dani u jednom redu; dani bez termina se ne mogu odabrati.
  Widget _dayStrip() {
    final now = DateTime.now();
    return SizedBox(
      height: 62,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _maxDaysAhead + 1,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final day = DateTime(now.year, now.month, now.day + i);
          return _Choice(
            width: 62,
            selected: day == _date,
            onTap: _hasSchedule(day) ? () => _selectDate(day) : null,
            label: '${Fmt.shortDay(day).toUpperCase()}\n',
            value: '${day.day}.',
          );
        },
      ),
    );
  }

  Widget _slotGrid() => FutureBuilder(
        future: _slots,
        builder: (context, snapshot) {
          if (snapshot.hasError) return _retry(snapshot.error!, () => _selectDate(_date!));
          if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          final slots = snapshot.data!;
          if (slots.isEmpty) return const Text('Nema slobodnih termina za ovaj dan. Odaberite drugi dan.');
          return LayoutBuilder(
            builder: (_, box) => Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in slots)
                  SizedBox(
                    height: 44,
                    child: _Choice(
                      width: (box.maxWidth - 16) / 3,
                      selected: _slot?.startAt == s.startAt,
                      onTap: () => setState(() => _slot = s),
                      value: s.time,
                    ),
                  ),
              ],
            ),
          );
        },
      );

  Widget _retry(Object error, VoidCallback onRetry) => Row(
        children: [
          Expanded(child: Text(errorText(error), style: const TextStyle(color: AppColors.danger, fontSize: 13))),
          TextButton(onPressed: onRetry, child: const Text('Pokušaj ponovo')),
        ],
      );
}

/// Dan ili vrijeme koje se bira dodirom.
class _Choice extends StatelessWidget {
  const _Choice({required this.width, required this.selected, required this.onTap, this.label, required this.value});

  final double width;
  final bool selected;
  final VoidCallback? onTap;
  final String? label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? Colors.white
        : onTap == null
            ? AppColors.borderStrong
            : AppColors.text;
    return SizedBox(
      width: width,
      child: Material(
        color: selected ? AppColors.primary : (onTap == null ? AppColors.background : Colors.white),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: selected ? AppColors.primary : AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Center(
            child: Text.rich(
              TextSpan(children: [
                if (label != null) TextSpan(text: label, style: const TextStyle(fontSize: 11)),
                TextSpan(text: value, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              ]),
              textAlign: TextAlign.center,
              style: TextStyle(color: color),
            ),
          ),
        ),
      ),
    );
  }
}
