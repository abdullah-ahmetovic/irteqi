import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../utils/app_theme.dart';
import '../utils/formatters.dart';

/// Naziv polja iznad unosa; obavezna polja imaju crvenu zvjezdicu.
class LabeledField extends StatelessWidget {
  const LabeledField({super.key, required this.label, this.required = false, required this.child});

  final String label;
  final bool required;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text.rich(
            TextSpan(text: label, children: [
              if (required) const TextSpan(text: ' *', style: TextStyle(color: AppColors.danger)),
            ]),
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
          const SizedBox(height: 6),
          child,
        ],
      );
}

/// Dva polja jedno pored drugog.
class FieldRow extends StatelessWidget {
  const FieldRow(this.left, this.right, {super.key});
  final Widget left, right;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Expanded(child: left), const SizedBox(width: 12), Expanded(child: right)],
      );
}

/// Datum se bira iz kalendara (bez ručnog kucanja).
class DateField extends FormField<DateTime> {
  DateField({
    super.key,
    super.initialValue,
    super.validator,
    required ValueChanged<DateTime> onChanged,
    required DateTime firstDate,
    required DateTime lastDate,
  }) : super(
          autovalidateMode: AutovalidateMode.onUserInteractionIfError,
          builder: (state) => InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () async {
              final picked = await showDatePicker(
                context: state.context,
                initialDate: state.value ?? lastDate,
                firstDate: firstDate,
                lastDate: lastDate,
                initialDatePickerMode: DatePickerMode.year,
              );
              if (picked == null) return;
              state.didChange(picked);
              onChanged(picked);
            },
            child: InputDecorator(
              isEmpty: state.value == null,
              decoration: InputDecoration(
                hintText: 'Odaberite',
                errorText: state.errorText,
                prefixIcon: const Icon(Icons.calendar_today_outlined, size: 17, color: AppColors.muted),
                prefixIconConstraints: const BoxConstraints(minWidth: 40),
              ),
              child: state.value == null ? null : Text(Fmt.date(state.value)),
            ),
          ),
        );
}

/// Pretraga: poziva onChanged tek kad korisnik zastane sa kucanjem.
class SearchBox extends StatefulWidget {
  const SearchBox({super.key, required this.hint, required this.onChanged});
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  State<SearchBox> createState() => _SearchBoxState();
}

class _SearchBoxState extends State<SearchBox> {
  final _controller = TextEditingController();
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _changed(String value) {
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 350), () => widget.onChanged(value.trim()));
  }

  @override
  Widget build(BuildContext context) => TextField(
        controller: _controller,
        onChanged: _changed,
        decoration: InputDecoration(
          hintText: widget.hint,
          prefixIcon: const Icon(Icons.search, size: 18, color: AppColors.faint),
          prefixIconConstraints: const BoxConstraints(minWidth: 38),
        ),
      );
}

/// Stavka pretražive padajuće liste.
class SelectOption<T> {
  const SelectOption(this.value, this.label, {this.trailing});
  final T value;
  final String label;
  final String? trailing;
}

/// Padajuća lista sa pretragom (sure, gradovi). Pretraga ne razlikuje š/s, č/ć/c, ž/z, đ/d.
class SearchSelect<T> extends FormField<T> {
  SearchSelect({
    super.key,
    super.initialValue,
    super.validator,
    super.enabled,
    required List<SelectOption<T>> options,
    required ValueChanged<T?> onChanged,
    String hint = 'Odaberite',
  }) : super(
          autovalidateMode: AutovalidateMode.onUserInteractionIfError,
          builder: (state) => DropdownMenu<T>(
            enabled: enabled,
            initialSelection: state.value,
            expandedInsets: EdgeInsets.zero,
            inputDecorationTheme: Theme.of(state.context).inputDecorationTheme,
            menuHeight: 320,
            hintText: hint,
            errorText: state.errorText,
            enableFilter: true,
            requestFocusOnTap: true,
            filterCallback: (entries, filter) {
              final text = _plain(filter);
              return entries.where((e) => _plain(e.label).contains(text)).toList();
            },
            onSelected: (value) {
              state.didChange(value);
              onChanged(value);
            },
            dropdownMenuEntries: [
              for (final o in options)
                DropdownMenuEntry(
                  value: o.value,
                  label: o.label,
                  trailingIcon: o.trailing == null
                      ? null
                      : Text(o.trailing!, style: const TextStyle(fontSize: 12, color: AppColors.faint)),
                ),
            ],
          ),
        );

  static String _plain(String text) => text
      .toLowerCase()
      .replaceAll(RegExp('[čć]'), 'c')
      .replaceAll('š', 's')
      .replaceAll('ž', 'z')
      .replaceAll('đ', 'd')
      .replaceAll(RegExp("[-'’ ]"), '');
}

/// Polje za lozinku sa dugmetom za prikaz.
class PasswordField extends StatefulWidget {
  const PasswordField({super.key, required this.controller, required this.validator, this.onSubmitted, this.helper});
  final TextEditingController controller;
  final FormFieldValidator<String> validator;
  final VoidCallback? onSubmitted;
  final String? helper;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: widget.controller,
        obscureText: _hidden,
        validator: widget.validator,
        textInputAction: widget.onSubmitted == null ? TextInputAction.next : TextInputAction.done,
        onFieldSubmitted: (_) => widget.onSubmitted?.call(),
        decoration: InputDecoration(
          helperText: widget.helper,
          suffixIcon: IconButton(
            tooltip: _hidden ? 'Prikaži lozinku' : 'Sakrij lozinku',
            onPressed: () => setState(() => _hidden = !_hidden),
            icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 19),
          ),
        ),
      );
}
