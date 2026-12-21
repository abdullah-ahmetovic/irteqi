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
        children: [Expanded(child: left), const SizedBox(width: 16), Expanded(child: right)],
      );
}

/// Datum se bira iz kalendara (bez ručnog kucanja).
class DateField extends FormField<DateTime> {
  DateField({
    super.key,
    super.initialValue,
    super.validator,
    required ValueChanged<DateTime> onChanged,
    DateTime? firstDate,
    DateTime? lastDate,
    String hint = 'Odaberite datum',
  }) : super(
          autovalidateMode: AutovalidateMode.onUserInteractionIfError,
          builder: (state) => InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () async {
              final picked = await pickDate(state.context, state.value, firstDate: firstDate, lastDate: lastDate);
              if (picked == null) return;
              state.didChange(picked);
              onChanged(picked);
            },
            child: InputDecorator(
              isEmpty: state.value == null,
              decoration: InputDecoration(
                hintText: hint,
                hintMaxLines: 1,
                errorText: state.errorText,
                prefixIcon: const Icon(Icons.calendar_today_outlined, size: 17, color: AppColors.muted),
                prefixIconConstraints: const BoxConstraints(minWidth: 40),
              ),
              child: state.value == null ? null : Text(Fmt.date(state.value)),
            ),
          ),
        );
}

Future<DateTime?> pickDate(BuildContext context, DateTime? current, {DateTime? firstDate, DateTime? lastDate}) {
  final first = firstDate ?? DateTime(2020);
  final last = lastDate ?? DateTime(DateTime.now().year + 3, 12, 31);
  var initial = current ?? DateTime.now();
  if (initial.isBefore(first)) initial = first;
  if (initial.isAfter(last)) initial = last;
  return showDatePicker(context: context, initialDate: initial, firstDate: first, lastDate: last);
}

/// Datum u filteru liste, sa „x“ za brisanje.
class DateFilter extends StatelessWidget {
  const DateFilter({super.key, required this.label, required this.value, required this.onChanged});
  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 200,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () async {
            final picked = await pickDate(context, value);
            if (picked != null) onChanged(picked);
          },
          child: InputDecorator(
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.calendar_today_outlined, size: 16, color: AppColors.muted),
              prefixIconConstraints: const BoxConstraints(minWidth: 36),
              suffixIcon: value == null
                  ? null
                  : IconButton(tooltip: 'Ukloni datum', icon: const Icon(Icons.close, size: 15), onPressed: () => onChanged(null)),
              suffixIconConstraints: const BoxConstraints(minWidth: 34, maxHeight: 34),
            ),
            child: Text(value == null ? '$label: —' : '$label: ${Fmt.date(value)}', overflow: TextOverflow.ellipsis),
          ),
        ),
      );
}

/// Pretraga: poziva onChanged tek kad korisnik zastane sa kucanjem.
class SearchBox extends StatefulWidget {
  const SearchBox({super.key, required this.hint, required this.onChanged, this.width = 300});
  final String hint;
  final ValueChanged<String> onChanged;
  final double width;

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
  Widget build(BuildContext context) => SizedBox(
        width: widget.width,
        child: TextField(
          controller: _controller,
          onChanged: _changed,
          decoration: InputDecoration(
            hintText: widget.hint,
            prefixIcon: const Icon(Icons.search, size: 18, color: AppColors.faint),
            prefixIconConstraints: const BoxConstraints(minWidth: 38),
          ),
        ),
      );
}

/// Padajuća lista za filter, npr. „Status: Svi“. Vrijednost null znači „svi“.
class FilterDropdown<T> extends StatelessWidget {
  const FilterDropdown({super.key, required this.label, this.allLabel = 'Svi', required this.value, required this.options, required this.onChanged, this.width = 200});

  final String label, allLabel;
  final T? value;
  final Map<T, String> options;
  final ValueChanged<T?> onChanged;
  final double width;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        child: DropdownButtonFormField<T?>(
          key: ValueKey(value),
          initialValue: value,
          isExpanded: true,
          onChanged: onChanged,
          selectedItemBuilder: (_) => [
            Text('$label: $allLabel', overflow: TextOverflow.ellipsis),
            for (final text in options.values) Text('$label: $text', overflow: TextOverflow.ellipsis),
          ],
          items: [
            DropdownMenuItem(value: null, child: Text(allLabel)),
            for (final e in options.entries) DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis)),
          ],
        ),
      );
}

/// Stavka pretražive padajuće liste; onemogućena stavka ima objašnjenje desno.
class SelectOption<T> {
  const SelectOption(this.value, this.label, {this.trailing, this.enabled = true});
  final T value;
  final String label;
  final String? trailing;
  final bool enabled;
}

/// Padajuća lista sa pretragom (sure, učenici, učitelji). Pretraga ne razlikuje š/s, č/ć/c, ž/z, đ/d.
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
                  enabled: o.enabled,
                  trailingIcon: o.trailing == null
                      ? null
                      : Text(o.trailing!, style: TextStyle(fontSize: 12, color: o.enabled ? AppColors.faint : AppColors.danger)),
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
