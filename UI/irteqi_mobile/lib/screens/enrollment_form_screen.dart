import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/enrollment.dart';
import '../models/enums.dart';
import '../models/json_helpers.dart';
import '../models/reference.dart';
import '../models/user.dart';
import '../providers/api_client.dart';
import '../providers/auth_provider.dart';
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
import 'academy_screen.dart';

typedef _Options = ({List<City> cities, List<Level> levels, List<Teacher> teachers, List<Surah> surahs});

/// Zahtjev za upis: upitnik i gradivo koje učenik već zna napamet.
class EnrollmentFormScreen extends StatefulWidget {
  const EnrollmentFormScreen({super.key});

  @override
  State<EnrollmentFormScreen> createState() => _EnrollmentFormScreenState();
}

class _EnrollmentFormScreenState extends State<EnrollmentFormScreen> with FormSubmit {
  final _goalNote = TextEditingController();
  final _note = TextEditingController();
  final _segments = <Segment>[];
  late int? _cityId = context.read<AuthProvider>().user?.cityId;
  late Future<_Options> _options = _load();
  DateTime? _birth;
  int? _levelId;
  StudyGoal? _goal;
  double _minutes = 30;

  @override
  void dispose() {
    _goalNote.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<_Options> _load() async {
    final cities = context.read<CityProvider>().getAll();
    final levels = context.read<LevelProvider>().getAll();
    final teachers = context.read<TeacherProvider>().getAll();
    final surahs = context.read<SurahProvider>().getCached();
    await Future.wait([cities, levels, teachers, surahs]);
    return (cities: await cities, levels: await levels, teachers: await teachers, surahs: await surahs);
  }

  Future<void> _addSegment(List<Surah> surahs) async {
    final segment = await showDialog<Segment>(context: context, builder: (_) => _SegmentDialog(surahs: surahs, existing: _segments));
    if (segment != null) setState(() => _segments.add(segment));
  }

  Future<void> _send() async {
    if (!formKey.currentState!.validate()) return;
    final confirmed = await confirmAction(
      context,
      title: 'Zahtjev za upis',
      message: 'Da li želite poslati zahtjev? Dok je na čekanju, ne može se mijenjati, ali ga možete povući.',
      confirmLabel: 'Pošalji',
      onConfirm: () async {},
    );
    if (!confirmed || !mounted) return;
    final goalNote = _goalNote.text.trim(), note = _note.text.trim();
    final sent = await submit(() => context.read<EnrollmentProvider>().submit({
          'dateOfBirth': Fmt.apiDate(_birth!),
          'cityId': _cityId,
          'levelId': _levelId,
          'goal': _goal!.apiName,
          'goalNote': _goal == StudyGoal.selectedSurahs ? goalNote : null,
          'dailyMinutes': _minutes.round(),
          'note': note.isEmpty ? null : note,
          'priorSegments': [for (final s in _segments) s.toRequest()],
        }));
    if (!sent || !mounted) return;
    showSuccess(context, 'Zahtjev je poslan.');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return MasterScreen(
      section: AppSection.home,
      title: 'Zahtjev za upis',
      isDetails: true,
      child: FutureBuilder(
        future: _options,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return EmptyState(
              errorText(snapshot.error!),
              icon: Icons.cloud_off_outlined,
              action: OutlinedButton(onPressed: () => setState(() { _options = _load(); }), child: const Text('Pokušaj ponovo')),
            );
          }
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          return _form(snapshot.data!);
        },
      ),
    );
  }

  Widget _form(_Options options) {
    final today = DateTime.now();
    return FormPage(
      formKey: formKey,
      error: error,
      children: [
        _academyCard(options.teachers),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FieldRow(
                LabeledField(
                  label: 'Datum rođenja',
                  required: true,
                  child: DateField(
                    initialValue: _birth,
                    firstDate: DateTime(today.year - 100, today.month, today.day),
                    lastDate: DateTime(today.year - 5, today.month, today.day),
                    onChanged: (v) => _birth = v,
                    validator: (v) => v == null ? 'Odaberite datum rođenja.' : null,
                  ),
                ),
                LabeledField(
                  label: 'Grad',
                  required: true,
                  child: _dropdown(
                    value: _cityId,
                    items: {for (final c in options.cities) c.id: c.name},
                    onChanged: (v) => _cityId = v,
                    message: 'Odaberite grad.',
                  ),
                ),
              ),
              const SizedBox(height: 14),
              FieldRow(
                LabeledField(
                  label: 'Nivo',
                  required: true,
                  child: _dropdown(
                    value: _levelId,
                    items: {for (final l in options.levels) l.id: l.name},
                    onChanged: (v) => _levelId = v,
                    message: 'Odaberite nivo.',
                  ),
                ),
                LabeledField(
                  label: 'Cilj',
                  required: true,
                  child: _dropdown(
                    value: _goal,
                    items: {for (final g in StudyGoal.values) g: g.label},
                    onChanged: (v) => setState(() => _goal = v),
                    message: 'Odaberite cilj.',
                  ),
                ),
              ),
              if (_goal == StudyGoal.selectedSurahs) ...[
                const SizedBox(height: 14),
                LabeledField(
                  label: 'Koje sure želite naučiti?',
                  required: true,
                  child: TextFormField(
                    controller: _goalNote,
                    maxLength: 300,
                    decoration: const InputDecoration(hintText: 'npr. Jasin, El-Mulk i Er-Rahman'),
                    validator: (v) => Validators.length(v, 'Opis cilja', min: 3, max: 300),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              LabeledField(
                label: 'Vrijeme za učenje dnevno',
                required: true,
                child: Row(
                  children: [
                    Expanded(
                      child: Slider(
                        min: 10,
                        max: 120,
                        divisions: 22,
                        value: _minutes,
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        onChanged: (v) => setState(() => _minutes = v),
                      ),
                    ),
                    SizedBox(
                      width: 72,
                      child: Text('${_minutes.round()} min',
                          textAlign: TextAlign.right, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        AppCard(
          title: 'Prethodno naučeno gradivo',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_segments.isEmpty)
                const Text('Dodajte sure ili ajete koje već znate napamet. Ako počinjete od početka, ostavite prazno.',
                    style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
              for (final s in _segments)
                ListRow(
                  leading: const IconBox(Icons.check),
                  title: '${s.surahId} · ${s.surahName}',
                  subtitle: 'ajeti ${Fmt.ayahRange(s.ayahFrom, s.ayahTo)}',
                  trailing: [
                    IconButton(
                      tooltip: 'Ukloni',
                      icon: const Icon(Icons.close, size: 19),
                      onPressed: () => setState(() => _segments.remove(s)),
                    ),
                  ],
                ),
              const SizedBox(height: 10),
              WideButton(label: 'Dodaj gradivo', icon: Icons.add, outlined: true, onPressed: () => _addSegment(options.surahs)),
            ],
          ),
        ),
        LabeledField(
          label: 'Napomena',
          child: TextFormField(
            controller: _note,
            maxLines: 2,
            maxLength: 500,
            validator: (v) => Validators.length(v, 'Napomena', max: 500, required: false),
            decoration: const InputDecoration(hintText: 'npr. Želim učiti subotom ujutro.', helperText: 'Opcionalno, do 500 znakova.'),
          ),
        ),
        const SizedBox(height: 14),
        WideButton(label: 'Pošalji zahtjev', busy: busy, onPressed: _send),
      ],
    );
  }

  Widget _academyCard(List<Teacher> teachers) => AppCard(
        color: AppColors.primary50,
        onTap: () => openDetails<void>(context, const AcademyScreen()),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(children: [
              Icon(Icons.menu_book_outlined, size: 18),
              SizedBox(width: 8),
              Text('O akademiji', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
            ]),
            const SizedBox(height: 6),
            const Text('Individualni plan, preslušavanja kod učitelja i praćenje napretka.',
                style: TextStyle(fontSize: 13, color: AppColors.muted)),
            const SizedBox(height: 10),
            Row(children: [
              for (final t in teachers.take(3))
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: UserAvatar(userId: t.id, name: t.fullName, imagePath: t.imagePath, size: 28),
                ),
              Text('${teachers.length} ${Fmt.plural(teachers.length, 'učitelj', 'učitelja', 'učitelja')} · pogledaj',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.primary)),
              const Icon(Icons.chevron_right, size: 18, color: AppColors.primary),
            ]),
          ],
        ),
      );

  Widget _dropdown<T>({
    required T? value,
    required Map<T, String> items,
    required ValueChanged<T?> onChanged,
    required String message,
  }) =>
      DropdownButtonFormField<T>(
        initialValue: value,
        isExpanded: true,
        hint: const Text('Odaberite'),
        items: [
          for (final e in items.entries) DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis)),
        ],
        onChanged: onChanged,
        validator: (v) => v == null ? message : null,
      );
}

/// Sura i raspon ajeta koje učenik već zna.
class _SegmentDialog extends StatefulWidget {
  const _SegmentDialog({required this.surahs, required this.existing});
  final List<Surah> surahs;
  final List<Segment> existing;

  @override
  State<_SegmentDialog> createState() => _SegmentDialogState();
}

class _SegmentDialogState extends State<_SegmentDialog> {
  final _formKey = GlobalKey<FormState>();
  final _from = TextEditingController(text: '1');
  final _to = TextEditingController();
  Surah? _surah;

  int get _ayahCount => _surah?.ayahCount ?? 286;

  @override
  void dispose() {
    _from.dispose();
    _to.dispose();
    super.dispose();
  }

  void _selectSurah(int? id) => setState(() {
        _surah = widget.surahs.where((s) => s.id == id).firstOrNull;
        _from.text = '1';
        _to.text = '${_surah?.ayahCount ?? ''}';
      });

  String? _checkFrom(String? value) {
    final from = int.tryParse(value ?? '');
    return from == null || from < 1 || from > _ayahCount ? 'Od 1 do $_ayahCount.' : null;
  }

  String? _checkTo(String? value) {
    final from = int.tryParse(_from.text) ?? 1, to = int.tryParse(value ?? '');
    if (to == null || to < from || to > _ayahCount) return 'Od $from do $_ayahCount.';
    final overlaps = widget.existing.any((s) => s.surahId == _surah?.id && s.ayahFrom <= to && from <= s.ayahTo);
    return overlaps ? 'Ovi ajeti su već dodani.' : null;
  }

  void _add() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      Segment(surahId: _surah!.id, surahName: _surah!.nameBosnian, ayahFrom: int.parse(_from.text), ayahTo: int.parse(_to.text)),
    );
  }

  @override
  Widget build(BuildContext context) => AppDialog(
        title: 'Naučeno gradivo',
        actions: [
          OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Odustani')),
          FilledButton(onPressed: _add, child: const Text('Dodaj')),
        ],
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteractionIfError,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LabeledField(
                label: 'Sura',
                required: true,
                child: SearchSelect<int>(
                  options: [for (final s in widget.surahs) SelectOption(s.id, '${s.id} · ${s.nameBosnian}', trailing: '${s.ayahCount}')],
                  onChanged: _selectSurah,
                  validator: (v) => v == null ? 'Odaberite suru.' : null,
                ),
              ),
              const SizedBox(height: 14),
              FieldRow(
                LabeledField(
                  label: 'Od ajeta',
                  required: true,
                  child: TextFormField(controller: _from, keyboardType: TextInputType.number, validator: _checkFrom),
                ),
                LabeledField(
                  label: 'Do ajeta',
                  required: true,
                  child: TextFormField(controller: _to, keyboardType: TextInputType.number, validator: _checkTo),
                ),
              ),
            ],
          ),
        ),
      );
}
