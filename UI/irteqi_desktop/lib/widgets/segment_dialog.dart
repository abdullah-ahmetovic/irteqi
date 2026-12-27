import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/reference.dart';
import '../models/student.dart';
import '../providers/api_client.dart';
import '../providers/process_providers.dart';
import '../providers/reference_providers.dart';
import '../utils/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/validators.dart';
import 'dialogs.dart';
import 'form_fields.dart';

/// Učitelj ispravlja dio koji je učenik sam prijavio pri upisu (npr. prijavio je više nego što zna).
class SegmentDialog extends StatefulWidget {
  const SegmentDialog(this.segment, {super.key});
  final MemorizedSegment segment;

  @override
  State<SegmentDialog> createState() => _SegmentDialogState();
}

class _SegmentDialogState extends State<SegmentDialog> with FormSubmit {
  late final _from = TextEditingController(text: '${widget.segment.ayahFrom}');
  late final _to = TextEditingController(text: '${widget.segment.ayahTo}');
  late int? _surahId = widget.segment.surahId;
  List<Surah> _surahs = [];

  Surah? get _surah => _surahs.where((s) => s.id == _surahId).firstOrNull;

  @override
  void initState() {
    super.initState();
    _loadSurahs();
  }

  @override
  void dispose() {
    _from.dispose();
    _to.dispose();
    super.dispose();
  }

  Future<void> _loadSurahs() async {
    try {
      final surahs = await context.read<SurahProvider>().getCached();
      if (mounted) setState(() => _surahs = surahs);
    } catch (e) {
      if (mounted) setState(() => error = errorText(e));
    }
  }

  Future<void> _save() async {
    final provider = context.read<MemorizedSegmentProvider>();
    final saved = await submit(() => provider.update(widget.segment.id, {
          'surahId': _surahId,
          'ayahFrom': int.parse(_from.text.trim()),
          'ayahTo': int.parse(_to.text.trim()),
        }));
    if (!saved || !mounted) return;
    showSuccess(context, 'Naučeno gradivo je ispravljeno.');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => AppDialog(
        title: 'Ispravka naučenog gradiva',
        error: error,
        actions: [
          OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Odustani')),
          SubmitButton(label: 'Spremi ispravku', busy: busy, onPressed: _save),
        ],
        child: Form(
          key: formKey,
          autovalidateMode: AutovalidateMode.onUserInteractionIfError,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Upišite dio koji učenik zaista zna. Učenik će dobiti notifikaciju o ispravci.', style: TextStyle(color: AppColors.muted)),
              const SizedBox(height: 14),
              LabeledField(
                label: 'Sura',
                required: true,
                child: SearchSelect<int>(
                  key: ValueKey(_surahs.length),
                  initialValue: _surahId,
                  hint: 'Pretraži po nazivu ili broju sure',
                  options: [
                    for (final s in _surahs)
                      SelectOption(s.id, '${s.id} · ${s.nameBosnian}', trailing: '${s.ayahCount} ${Fmt.plural(s.ayahCount, 'ajet', 'ajeta', 'ajeta')}'),
                  ],
                  validator: (v) => v == null ? 'Odaberite suru.' : null,
                  onChanged: (v) => setState(() => _surahId = v),
                ),
              ),
              const SizedBox(height: 14),
              FieldRow(
                LabeledField(label: 'Od ajeta', required: true, child: _ayahField(_from, isEnd: false)),
                LabeledField(label: 'Do ajeta', required: true, child: _ayahField(_to, isEnd: true)),
              ),
            ],
          ),
        ),
      );

  Widget _ayahField(TextEditingController controller, {required bool isEnd}) => TextFormField(
        controller: controller,
        keyboardType: TextInputType.number,
        validator: (v) => Validators.ayah(v, _surah, from: isEnd ? int.tryParse(_from.text) : null),
      );
}
