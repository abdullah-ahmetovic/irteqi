import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/enums.dart';
import '../models/json_helpers.dart';
import '../models/plan.dart';
import '../models/reference.dart';
import '../models/student.dart';
import '../providers/process_providers.dart';
import '../providers/reference_providers.dart';
import '../utils/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/validators.dart';
import 'common.dart';
import 'dialogs.dart';
import 'form_fields.dart';
import 'quran_text.dart';
import 'recommendation_list.dart';

/// Novi plan ili izmjena postojećeg (naziv, period, napomena).
class PlanDialog extends StatefulWidget {
  const PlanDialog({super.key, required this.studentId, required this.studentName, this.plan, this.hasActivePlan = false});
  final int studentId;
  final String studentName;
  final Plan? plan;
  final bool hasActivePlan;

  @override
  State<PlanDialog> createState() => _PlanDialogState();
}

class _PlanDialogState extends State<PlanDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.plan?.title);
  late final _note = TextEditingController(text: widget.plan?.note);
  late DateTime? _start = widget.plan?.startDate ?? DateTime.now();
  late DateTime? _end = widget.plan?.endDate;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final provider = context.read<PlanProvider>();
    final note = _note.text.trim();
    final request = {
      'title': _title.text.trim(),
      'startDate': Fmt.apiDate(_start!),
      'endDate': Fmt.apiDate(_end!),
      'note': note.isEmpty ? null : note,
    };
    try {
      if (widget.plan == null) {
        await provider.insert({...request, 'studentId': widget.studentId});
      } else {
        await provider.update(widget.plan!.id, request);
      }
      if (!mounted) return;
      showSuccess(context, 'Plan je sačuvan.');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: '${widget.plan == null ? 'Novi plan' : 'Izmjena plana'} — ${widget.studentName}',
      error: _error,
      actions: [
        OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Odustani')),
        SubmitButton(label: 'Spremi plan', busy: _busy, onPressed: _save),
      ],
      child: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteractionIfError,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.plan == null && widget.hasActivePlan)
              const Padding(
                padding: EdgeInsets.only(bottom: 14),
                child: Text('Učenik može imati jedan aktivan plan. Trenutni plan će se arhivirati, a njegovi nepredani zadaci otkazati.', style: TextStyle(color: AppColors.warning)),
              ),
            LabeledField(
              label: 'Naziv plana',
              required: true,
              child: TextFormField(
                controller: _title,
                maxLength: 100,
                decoration: const InputDecoration(hintText: 'npr. Amme džuz — zima 2026'),
                validator: (v) => Validators.length(v, 'Naziv plana', min: 3, max: 100),
              ),
            ),
            const SizedBox(height: 8),
            FieldRow(
              LabeledField(
                label: 'Početak',
                required: true,
                child: DateField(
                  initialValue: _start,
                  onChanged: (v) => _start = v,
                  validator: (v) => v == null ? 'Odaberite početak plana.' : null,
                ),
              ),
              LabeledField(
                label: 'Kraj',
                required: true,
                child: DateField(
                  initialValue: _end,
                  onChanged: (v) => _end = v,
                  validator: (v) => v == null
                      ? 'Odaberite kraj plana.'
                      : (_start != null && v.isBefore(_start!) ? 'Kraj ne može biti prije početka.' : null),
                ),
              ),
            ),
            const SizedBox(height: 14),
            LabeledField(label: 'Napomena', child: TextFormField(controller: _note, maxLines: 3, maxLength: 500)),
          ],
        ),
      ),
    );
  }
}

/// Novi zadatak ili izmjena zadatka na čekanju. Kod novog zadatka desno su prijedlozi za ponavljanje.
class TaskDialog extends StatefulWidget {
  const TaskDialog({super.key, required this.plan, this.task, this.recommendation});
  final Plan plan;
  final PlanTask? task;

  /// Prijedlog kojim se forma unaprijed popuni.
  final Recommendation? recommendation;

  @override
  State<TaskDialog> createState() => _TaskDialogState();
}

class _TaskDialogState extends State<TaskDialog> {
  final _formKey = GlobalKey<FormState>();
  final _from = TextEditingController();
  final _to = TextEditingController();
  final _instructions = TextEditingController();
  late Future<Recommendations>? _recommendations;

  List<Surah> _surahs = [];
  List<Ayah> _preview = [];
  TaskType _type = TaskType.newMaterial;
  int? _surahId;
  int? _segmentId;
  DateTime? _dueDate;
  int _previewRequest = 0;
  bool _busy = false;
  String? _error;

  Surah? get _surah => _surahs.where((s) => s.id == _surahId).firstOrNull;

  @override
  void initState() {
    super.initState();
    final task = widget.task;
    if (task != null) {
      _type = task.type;
      _surahId = task.surahId;
      _segmentId = task.memorizedSegmentId;
      _from.text = '${task.ayahFrom}';
      _to.text = '${task.ayahTo}';
      _dueDate = task.dueDate;
      _instructions.text = task.instructions ?? '';
    } else {
      _dueDate = DateTime.now().add(const Duration(days: 7));
    }
    _recommendations = task == null ? context.read<StudentProvider>().getRecommendations(widget.plan.studentId) : null;
    _init();
  }

  @override
  void dispose() {
    _from.dispose();
    _to.dispose();
    _instructions.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    try {
      final surahs = await context.read<SurahProvider>().getCached();
      if (!mounted) return;
      setState(() => _surahs = surahs);
      if (widget.recommendation != null) {
        _applyRecommendation(widget.recommendation!);
      } else if (widget.task == null) {
        await _suggestNext();
      } else {
        await _loadPreview();
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  /// Za novo gradivo predlaže nastavak od zadnjeg naučenog ajeta.
  Future<void> _suggestNext() async {
    final NextMaterial? next;
    try {
      next = await context.read<PlanTaskProvider>().suggestNext(widget.plan.studentId);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
      return;
    }
    if (!mounted || next == null || _type != TaskType.newMaterial) return;
    final suggestion = next;
    setState(() {
      _surahId = suggestion.surahId;
      _segmentId = null;
      _from.text = '${suggestion.ayahFrom}';
      _to.text = '${(suggestion.ayahFrom + 4).clamp(1, suggestion.ayahCount)}';
    });
    await _loadPreview();
  }

  void _changeType(TaskType type) {
    if (type == _type) return;
    setState(() {
      _type = type;
      if (type == TaskType.newMaterial) _segmentId = null;
    });
    // Poslije ponavljanja na formi ostane već naučen dio, pa se za novo gradivo opet predlaže nastavak.
    if (type == TaskType.newMaterial && widget.task == null) unawaited(_suggestNext());
  }

  void _applyRecommendation(Recommendation r) {
    setState(() {
      _type = TaskType.revision;
      _surahId = r.surahId;
      _segmentId = r.memorizedSegmentId;
      _from.text = '${r.ayahFrom}';
      _to.text = '${r.ayahTo}';
    });
    _loadPreview();
  }

  /// Arapski tekst odabranog raspona, da učitelj provjeri obim.
  Future<void> _loadPreview() async {
    final request = ++_previewRequest;
    final from = int.tryParse(_from.text), to = int.tryParse(_to.text), surah = _surah;
    if (surah == null || from == null || to == null || from < 1 || to < from || to > surah.ayahCount) {
      setState(() => _preview = []);
      return;
    }
    try {
      final ayahs = await context.read<AyahProvider>().getRange(surah.id, from, to);
      if (mounted && request == _previewRequest) setState(() => _preview = ayahs);
    } catch (e) {
      if (mounted && request == _previewRequest) setState(() => _error = e.toString());
    }
  }

  String? _validateAyah(String? value, {required bool isEnd}) {
    final number = int.tryParse(value?.trim() ?? '');
    final surah = _surah;
    if (surah == null) return number == null ? 'Unesite broj ajeta.' : null;
    if (number == null || number < 1 || number > surah.ayahCount) {
      return 'Sura ${surah.nameBosnian} ima ${surah.ayahCount} ${Fmt.plural(surah.ayahCount, 'ajet', 'ajeta', 'ajeta')}. '
          'Unesite broj od 1 do ${surah.ayahCount}.';
    }
    final from = int.tryParse(_from.text);
    return isEnd && from != null && number < from ? 'Mora biti veći ili jednak početnom ajetu.' : null;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final provider = context.read<PlanTaskProvider>();
    final instructions = _instructions.text.trim();
    final request = {
      'planId': widget.plan.id,
      'type': _type.apiName,
      'surahId': _surahId,
      'ayahFrom': int.parse(_from.text),
      'ayahTo': int.parse(_to.text),
      'dueDate': Fmt.apiDate(_dueDate!),
      'instructions': instructions.isEmpty ? null : instructions,
      'memorizedSegmentId': _type == TaskType.revision ? _segmentId : null,
    };
    try {
      if (widget.task == null) {
        await provider.insert(request);
      } else {
        await provider.update(widget.task!.id, request);
      }
      if (!mounted) return;
      showSuccess(context, widget.task == null ? 'Zadatak je dodan u plan.' : 'Zadatak je izmijenjen.');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.task == null;
    return AppDialog(
      title: '${isNew ? 'Novi zadatak' : 'Izmjena zadatka'} — ${widget.plan.studentName}',
      width: isNew ? 980 : 620,
      error: _error,
      actions: [
        OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Odustani')),
        SubmitButton(label: 'Spremi zadatak', busy: _busy, onPressed: _save),
      ],
      child: isNew
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 17, child: _form()),
                const SizedBox(width: 22),
                Expanded(flex: 10, child: _suggestions()),
              ],
            )
          : _form(),
    );
  }

  Widget _suggestions() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Prijedlozi sistema za ponavljanje', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          const Text('Na osnovu grešaka, ocjena i vremena od zadnjeg ponavljanja.', style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
          const SizedBox(height: 12),
          FutureView(
            future: _recommendations!,
            onRetry: () => setState(() {
              _recommendations = context.read<StudentProvider>().getRecommendations(widget.plan.studentId);
            }),
            builder: (data) => RecommendationList(data, onAdd: _applyRecommendation),
          ),
        ],
      );

  Widget _form() {
    final today = DateTime.now();
    return Form(
      key: _formKey,
      autovalidateMode: AutovalidateMode.onUserInteractionIfError,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FieldRow(
            LabeledField(
              label: 'Tip zadatka',
              required: true,
              child: DropdownButtonFormField<TaskType>(
                key: ValueKey(_type),
                initialValue: _type,
                items: [for (final t in TaskType.values) DropdownMenuItem(value: t, child: Text(t.label))],
                onChanged: (v) => _changeType(v!),
              ),
            ),
            LabeledField(
              label: 'Rok',
              required: true,
              child: DateField(
                initialValue: _dueDate,
                firstDate: DateTime(today.year, today.month, today.day),
                onChanged: (v) => _dueDate = v,
                validator: (v) => v == null ? 'Odaberite rok.' : (Fmt.daysFromToday(v) < 0 ? 'Rok ne može biti u prošlosti.' : null),
              ),
            ),
          ),
          const SizedBox(height: 14),
          LabeledField(
            label: 'Sura',
            required: true,
            child: SearchSelect<int>(
              key: ValueKey((_surahs.length, _surahId)),
              initialValue: _surahId,
              hint: 'Pretraži po nazivu ili broju sure',
              options: [
                for (final s in _surahs)
                  SelectOption(s.id, '${s.id} · ${s.nameBosnian}', trailing: '${s.ayahCount} ${Fmt.plural(s.ayahCount, 'ajet', 'ajeta', 'ajeta')}'),
              ],
              validator: (v) => v == null ? 'Odaberite suru.' : null,
              onChanged: (v) {
                setState(() {
                  _surahId = v;
                  _segmentId = null;
                });
                _loadPreview();
              },
            ),
          ),
          const SizedBox(height: 14),
          FieldRow(
            LabeledField(label: 'Od ajeta', required: true, child: _ayahField(_from, isEnd: false)),
            LabeledField(label: 'Do ajeta', required: true, child: _ayahField(_to, isEnd: true)),
          ),
          const SizedBox(height: 14),
          LabeledField(
            label: 'Uputa učeniku',
            child: TextFormField(
              controller: _instructions,
              maxLines: 2,
              maxLength: 500,
              decoration: const InputDecoration(helperText: 'Opcionalno, najviše 500 znakova.'),
            ),
          ),
          if (_preview.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 4, 8),
              decoration: BoxDecoration(
                color: AppColors.tableHeader,
                border: Border.all(color: AppColors.border),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Tekst zadatka: ${_preview.length} ${Fmt.plural(_preview.length, 'ajet', 'ajeta', 'ajeta')}',
                      style: const TextStyle(fontSize: 12, color: AppColors.faint)),
                  const SizedBox(height: 4),
                  QuranTextBox(ayahs: _preview, maxLines: 3),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _ayahField(TextEditingController controller, {required bool isEnd}) => TextFormField(
        controller: controller,
        keyboardType: TextInputType.number,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        validator: (v) => _validateAyah(v, isEnd: isEnd),
        onChanged: (_) => _loadPreview(),
      );
}
