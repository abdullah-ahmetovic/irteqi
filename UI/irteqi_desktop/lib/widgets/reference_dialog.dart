import 'package:material_ui/material_ui.dart';

import '../models/reference.dart';
import '../utils/validators.dart';
import 'dialogs.dart';
import 'form_fields.dart';

enum FieldKind { text, multiline, integer, select, color, time }

/// Opis jednog polja u formi referentnog podatka. Naziv [key] je isti kao na API-ju.
class FieldSpec {
  const FieldSpec(this.key, this.label, {this.kind = FieldKind.text, this.initial, this.required = true, this.min = 2, this.max = 60, this.options = const {}, this.hint});

  final String key, label;
  final FieldKind kind;
  final Object? initial;
  final bool required;

  /// Najmanja i najveća dužina teksta, odnosno vrijednost broja.
  final int min, max;

  /// Stavke padajuće liste (vrijednost za API → tekst).
  final Map<Object, String> options;
  final String? hint;
}

/// Jedna forma za dodavanje i izmjenu svih referentnih podataka; polja su opisana sa [FieldSpec].
/// Vraća true kad je zapis sačuvan.
class ReferenceDialog extends StatefulWidget {
  const ReferenceDialog({super.key, required this.title, required this.fields, required this.onSave});

  final String title;
  final List<FieldSpec> fields;
  final Future<void> Function(Map<String, dynamic> values) onSave;

  @override
  State<ReferenceDialog> createState() => _ReferenceDialogState();
}

class _ReferenceDialogState extends State<ReferenceDialog> {
  static const _colors = [
    '#C0392B', '#D35400', '#8E44AD', '#2980B9', '#16A085', '#7F8C8D', '#C2185B', '#5D4037', '#2E7D32', '#283593', //
  ];

  final _formKey = GlobalKey<FormState>();
  late final Map<String, Object?> _values = {for (final f in widget.fields) f.key: f.initial};
  bool _busy = false;
  String? _error;

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    _formKey.currentState!.save();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSave(Map.of(_values));
      if (mounted) Navigator.pop(context, true);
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
      title: widget.title,
      width: 480,
      error: _error,
      actions: [
        OutlinedButton(onPressed: () => Navigator.pop(context, false), child: const Text('Odustani')),
        SubmitButton(label: 'Spremi', busy: _busy, onPressed: _save),
      ],
      child: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteractionIfError,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final f in widget.fields)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: LabeledField(label: f.label, required: f.required, child: _field(f)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _field(FieldSpec f) => switch (f.kind) {
        FieldKind.text || FieldKind.multiline => TextFormField(
            initialValue: f.initial as String?,
            maxLines: f.kind == FieldKind.multiline ? 3 : 1,
            maxLength: f.max,
            decoration: InputDecoration(hintText: f.hint),
            validator: (v) => Validators.length(v, f.label, min: f.min, max: f.max, required: f.required),
            onSaved: (v) => _values[f.key] = v == null || v.trim().isEmpty ? null : v.trim(),
          ),
        FieldKind.integer => TextFormField(
            initialValue: f.initial?.toString(),
            decoration: InputDecoration(helperText: 'Od ${f.min} do ${f.max}'),
            validator: (v) => Validators.intRange(v, f.min, f.max, '${f.label}: unesite broj od ${f.min} do ${f.max}.'),
            onSaved: (v) => _values[f.key] = int.parse(v!.trim()),
          ),
        FieldKind.select => DropdownButtonFormField<Object>(
            initialValue: f.initial,
            isExpanded: true,
            hint: const Text('Odaberite'),
            items: [for (final o in f.options.entries) DropdownMenuItem(value: o.key, child: Text(o.value))],
            onChanged: (v) => _values[f.key] = v,
            validator: (v) => v == null ? '${f.label} je obavezno polje.' : null,
          ),
        FieldKind.color => _colorField(f),
        FieldKind.time => _timeField(f),
      };

  Widget _colorField(FieldSpec f) => FormField<String>(
        initialValue: f.initial as String?,
        validator: (v) => v == null ? 'Odaberite boju.' : null,
        onSaved: (v) => _values[f.key] = v,
        builder: (state) => InputDecorator(
          decoration: InputDecoration(border: InputBorder.none, enabledBorder: InputBorder.none, errorBorder: InputBorder.none, filled: false, contentPadding: EdgeInsets.zero, errorText: state.errorText),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              // Postojeća boja se nudi i ako nije u paleti.
              for (final hex in {if (f.initial != null) (f.initial as String).toUpperCase(), ..._colors})
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => state.didChange(hex),
                  child: Tooltip(
                    message: hex,
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(color: colorFromHex(hex), borderRadius: BorderRadius.circular(8)),
                      child: state.value?.toUpperCase() == hex ? const Icon(Icons.check, size: 19, color: Colors.white) : null,
                    ),
                  ),
                ),
            ],
          ),
        ),
      );

  Widget _timeField(FieldSpec f) => FormField<String>(
        initialValue: f.initial as String?,
        validator: (v) => v == null ? 'Odaberite vrijeme.' : null,
        onSaved: (v) => _values[f.key] = '$v:00',
        builder: (state) => InkWell(
          onTap: () async {
            final parts = (state.value ?? '17:00').split(':').map(int.parse).toList();
            final picked = await showTimePicker(
              context: context,
              initialTime: TimeOfDay(hour: parts[0], minute: parts[1]),
              builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true), child: child!),
            );
            if (picked == null) return;
            state.didChange('${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}');
          },
          child: InputDecorator(
            isEmpty: state.value == null,
            decoration: InputDecoration(hintText: 'Odaberite vrijeme', errorText: state.errorText, prefixIcon: const Icon(Icons.schedule, size: 17)),
            child: state.value == null ? null : Text(state.value!),
          ),
        ),
      );
}
