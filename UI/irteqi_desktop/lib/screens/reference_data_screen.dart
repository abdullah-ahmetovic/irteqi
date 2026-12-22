import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/json_helpers.dart';
import '../models/enums.dart';
import '../models/reference.dart';
import '../providers/api_client.dart';
import '../providers/base_provider.dart';
import '../providers/reference_providers.dart';
import '../utils/app_theme.dart';
import '../utils/navigation.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/form_fields.dart';
import '../widgets/master_screen.dart';
import '../widgets/paged_table.dart';
import '../widgets/quran_text.dart';
import '../widgets/reference_dialog.dart';

/// Referentni podaci: svaki tab ima pretragu, dodavanje, izmjenu i brisanje.
/// Kur'anski tekst je nepromjenjiv: uređuju se samo bosanski naziv i značenje sure.
class ReferenceDataScreen extends StatefulWidget {
  const ReferenceDataScreen({super.key});

  @override
  State<ReferenceDataScreen> createState() => _ReferenceDataScreenState();
}

class _ReferenceDataScreenState extends State<ReferenceDataScreen> with SingleTickerProviderStateMixin {
  static const _titles = ['Tipovi grešaka', 'Nivoi', 'Tipovi termina', 'Raspored termina', 'Gradovi', 'Države', 'Sure'];
  late final _tabs = TabController(length: _titles.length, vsync: this);

  @override
  void initState() {
    super.initState();
    _tabs.addListener(() {
      if (!_tabs.indexIsChanging) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MasterScreen(
      section: AppSection.reference,
      title: 'Referentni podaci',
      subtitle: 'Podaci koji se biraju iz padajućih lista u obje aplikacije',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TabBar(controller: _tabs, isScrollable: true, tabAlignment: TabAlignment.start, tabs: [for (final t in _titles) Tab(text: t)]),
          const SizedBox(height: 16),
          KeyedSubtree(key: ValueKey(_tabs.index), child: _tab(_tabs.index)),
        ],
      ),
    );
  }

  Widget _tab(int index) => switch (index) {
        0 => _CrudTab<MistakeType>(
            provider: context.read<MistakeTypeProvider>(),
            newTitle: 'Novi tip greške',
            idOf: (t) => t.id,
            nameOf: (t) => t.name,
            columns: [
              TableColumnDef(
                'Naziv',
                (t) => Row(children: [
                  Icon(Icons.square_rounded, size: 16, color: t.color),
                  const SizedBox(width: 10),
                  Expanded(child: Text(t.name, style: _bold)),
                ]),
                flex: 3,
              ),
              TableColumnDef('Opis', (t) => Text(t.description ?? '—', style: _muted), flex: 6),
            ],
            fields: (t) async => [
              FieldSpec('name', 'Naziv', initial: t?.name, max: 50),
              FieldSpec('description', 'Opis', kind: FieldKind.multiline, initial: t?.description, required: false, min: 0, max: 300),
              FieldSpec('colorHex', 'Boja', kind: FieldKind.color, initial: t?.colorHex),
            ],
          ),
        1 => _CrudTab<Level>(
            provider: context.read<LevelProvider>(),
            newTitle: 'Novi nivo',
            idOf: (l) => l.id,
            nameOf: (l) => l.name,
            columns: [
              TableColumnDef('Naziv', (l) => Text(l.name, style: _bold), flex: 3),
              TableColumnDef('Opis', (l) => Text(l.description ?? '—', style: _muted), flex: 6),
            ],
            fields: (l) async => [
              FieldSpec('name', 'Naziv', initial: l?.name, max: 50),
              FieldSpec('description', 'Opis', kind: FieldKind.multiline, initial: l?.description, required: false, min: 0, max: 300),
            ],
          ),
        2 => _CrudTab<AppointmentType>(
            provider: context.read<AppointmentTypeProvider>(),
            newTitle: 'Novi tip termina',
            idOf: (t) => t.id,
            nameOf: (t) => t.name,
            columns: [
              TableColumnDef('Naziv', (t) => Text(t.name, style: _bold), flex: 4),
              TableColumnDef('Uobičajeno trajanje', (t) => Text('${t.defaultMinutes} min'), flex: 4),
            ],
            fields: (t) async => [
              FieldSpec('name', 'Naziv', initial: t?.name, max: 50),
              FieldSpec('defaultMinutes', 'Trajanje (min)', kind: FieldKind.integer, initial: t?.defaultMinutes, min: 10, max: 120),
            ],
          ),
        3 => _CrudTab<ScheduleSlot>(
            provider: context.read<ScheduleSlotProvider>(),
            newTitle: 'Novi blok rasporeda',
            choice: ('Dan', 'dayOfWeek', {for (final d in WeekDay.values) d.apiName: d.label}),
            idOf: (s) => s.id,
            nameOf: (s) => '${s.day.label} ${s.startTime}–${s.endTime}',
            columns: [
              TableColumnDef('Dan', (s) => Text(s.day.label, style: _bold), flex: 3),
              TableColumnDef('Vrijeme', (s) => Text('${s.startTime}–${s.endTime}'), flex: 3),
              TableColumnDef('Trajanje termina', (s) => Text('${s.slotMinutes} min'), flex: 3),
            ],
            fields: (s) async => [
              FieldSpec('dayOfWeek', 'Dan', kind: FieldKind.select, initial: s?.day.apiName, options: {for (final d in WeekDay.values) d.apiName: d.label}),
              FieldSpec('startTime', 'Od', kind: FieldKind.time, initial: s?.startTime),
              FieldSpec('endTime', 'Do', kind: FieldKind.time, initial: s?.endTime),
              FieldSpec('slotMinutes', 'Trajanje termina', kind: FieldKind.select, initial: s?.slotMinutes, options: const {15: '15 min', 20: '20 min', 30: '30 min'}),
            ],
          ),
        4 => _CrudTab<City>(
            provider: context.read<CityProvider>(),
            newTitle: 'Novi grad',
            idOf: (c) => c.id,
            nameOf: (c) => c.name,
            columns: [
              TableColumnDef('Naziv', (c) => Text(c.name, style: _bold), flex: 4),
              TableColumnDef('Država', (c) => Text(c.countryName), flex: 4),
            ],
            fields: (c) => cityFields(context, c),
          ),
        5 => _CrudTab<Country>(
            provider: context.read<CountryProvider>(),
            newTitle: 'Nova država',
            idOf: (c) => c.id,
            nameOf: (c) => c.name,
            columns: [TableColumnDef('Naziv', (c) => Text(c.name, style: _bold))],
            fields: (c) async => [FieldSpec('name', 'Naziv', initial: c?.name)],
          ),
        _ => const _SurahTab(),
      };
}

const _bold = TextStyle(fontWeight: FontWeight.w600);
const _muted = TextStyle(color: AppColors.muted);

/// Polja forme za grad; koristi ih i dugme „+“ na formi korisnika.
Future<List<FieldSpec>> cityFields(BuildContext context, [City? city]) async {
  final countries = await context.read<CountryProvider>().getAll();
  if (countries.isEmpty) throw ApiException('Prvo dodajte državu, pa onda grad.');
  return [
    FieldSpec('name', 'Naziv', initial: city?.name),
    FieldSpec('countryId', 'Država', kind: FieldKind.select, initial: city?.countryId, options: {for (final c in countries) c.id: c.name}),
  ];
}

/// Generički tab: tabela + pretraga + dodavanje, izmjena i brisanje preko providera.
class _CrudTab<T> extends StatefulWidget {
  const _CrudTab({
    super.key,
    required this.provider,
    required this.newTitle,
    required this.idOf,
    required this.nameOf,
    required this.columns,
    required this.fields,
    this.choice,
  });

  final BaseCrudProvider<T> provider;
  final String newTitle;
  final int Function(T) idOf;
  final String Function(T) nameOf;
  final List<TableColumnDef<T>> columns;
  final Future<List<FieldSpec>> Function(T? item) fields;

  /// Filter iz padajuće liste umjesto pretrage po nazivu: oznaka, parametar API-ja i vrijednosti.
  final (String label, String parameter, Map<String, String> options)? choice;

  @override
  State<_CrudTab<T>> createState() => _CrudTabState<T>();
}

class _CrudTabState<T> extends State<_CrudTab<T>> {
  String _text = '';
  String? _selected;
  bool _opening = false;

  Future<void> _edit([T? item]) async {
    // Forma se otvara tek kad stignu podaci za padajuće liste, pa dvostruki klik ne smije otvoriti dvije.
    if (_opening) return;
    _opening = true;
    try {
      final fields = await widget.fields(item);
      if (!mounted) return;
      final saved = await showDialog<bool>(
        context: context,
        builder: (_) => ReferenceDialog(
          title: item == null ? widget.newTitle : 'Izmjena: ${widget.nameOf(item)}',
          fields: fields,
          onSave: (values) => item == null ? widget.provider.insert(values) : widget.provider.update(widget.idOf(item), values),
        ),
      );
      if (saved == true && mounted) showSuccess(context, 'Podatak je sačuvan.');
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      _opening = false;
    }
  }

  Future<void> _delete(T item) async {
    final done = await confirmAction(
      context,
      title: 'Brisanje',
      message: 'Obrisati „${widget.nameOf(item)}“? Podatak koji se koristi u drugim zapisima ne može se obrisati.',
      confirmLabel: 'Obriši',
      danger: true,
      onConfirm: () => widget.provider.delete(widget.idOf(item)),
    );
    if (done && mounted) showSuccess(context, 'Podatak je obrisan.');
  }

  @override
  Widget build(BuildContext context) {
    final choice = widget.choice;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          if (choice == null)
            SearchBox(hint: 'Pretraži po nazivu...', onChanged: (v) => setState(() => _text = v))
          else
            FilterDropdown<String>(label: choice.$1, value: _selected, options: choice.$3, onChanged: (v) => setState(() => _selected = v)),
          const Spacer(),
          ActionButton(label: widget.newTitle, icon: Icons.add, style: ActionStyle.primary, onPressed: _edit),
        ]),
        const SizedBox(height: 14),
        PagedTable<T>(
          filter: (_text, _selected),
          refreshOn: widget.provider,
          load: (page, size) => widget.provider.get(
            filter: {if (choice == null) 'name': _text else choice.$2: _selected, 'newestFirst': true},
            page: page,
            pageSize: size,
          ),
          emptyText: 'Nema podataka.',
          columns: [
            ...widget.columns,
            TableColumnDef(
              '',
              (item) => Wrap(spacing: 6, children: [
                ActionButton(label: 'Uredi', small: true, onPressed: () => _edit(item)),
                ActionButton(label: 'Obriši', small: true, style: ActionStyle.danger, onPressed: () => _delete(item)),
              ]),
              width: 180,
            ),
          ],
        ),
      ],
    );
  }
}

class _SurahTab extends StatefulWidget {
  const _SurahTab();

  @override
  State<_SurahTab> createState() => _SurahTabState();
}

class _SurahTabState extends State<_SurahTab> {
  String _text = '';

  Future<void> _edit(Surah s) async {
    final provider = context.read<SurahProvider>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => ReferenceDialog(
        title: 'Izmjena sure ${s.id} · ${s.nameBosnian}',
        fields: [
          FieldSpec('nameBosnian', 'Bosanski naziv', initial: s.nameBosnian, max: 50),
          FieldSpec('meaning', 'Značenje naziva', initial: s.meaning, max: 100),
        ],
        onSave: (values) => provider.update(s.id, values),
      ),
    );
    if (saved == true && mounted) showSuccess(context, 'Sura je izmijenjena.');
  }

  void _showText(Surah s) => showDialog<void>(context: context, builder: (_) => _SurahTextDialog(s));

  @override
  Widget build(BuildContext context) {
    final provider = context.read<SurahProvider>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          SearchBox(hint: 'Pretraži po nazivu ili broju...', onChanged: (v) => setState(() => _text = v)),
          const SizedBox(width: 16),
          const Expanded(
            child: Text("Kur'anski tekst je provjeren i ne mijenja se; uređuju se samo bosanski naziv i značenje.", style: _muted),
          ),
        ]),
        const SizedBox(height: 14),
        PagedTable<Surah>(
          filter: _text,
          refreshOn: provider,
          load: (page, size) => provider.get(filter: {'text': _text}, page: page, pageSize: size),
          columns: [
            TableColumnDef('Broj', (s) => Text('${s.id}'), width: 70),
            TableColumnDef('Naziv', (s) => Text(s.nameBosnian, style: _bold), flex: 3),
            TableColumnDef('Arapski naziv', (s) => Text(s.nameArabic, textDirection: TextDirection.rtl, style: quranStyle.copyWith(fontSize: 21, height: 1.3)), flex: 3),
            TableColumnDef('Značenje', (s) => Text(s.meaning), flex: 4),
            TableColumnDef('Ajeta', (s) => Text('${s.ayahCount}'), width: 80),
            TableColumnDef(
              '',
              (s) => Wrap(spacing: 6, children: [
                ActionButton(label: 'Tekst', small: true, onPressed: () => _showText(s)),
                ActionButton(label: 'Uredi', small: true, onPressed: () => _edit(s)),
              ]),
              width: 180,
            ),
          ],
        ),
      ],
    );
  }
}

/// Pregled ajeta sure (samo za čitanje), po 10 ajeta.
class _SurahTextDialog extends StatefulWidget {
  const _SurahTextDialog(this.surah);
  final Surah surah;

  @override
  State<_SurahTextDialog> createState() => _SurahTextDialogState();
}

class _SurahTextDialogState extends State<_SurahTextDialog> {
  static const _step = 10;
  int _from = 1;
  late Future<List<Ayah>> _ayahs = _load();

  int get _to => (_from + _step - 1).clamp(1, widget.surah.ayahCount);

  Future<List<Ayah>> _load() => context.read<AyahProvider>().getRange(widget.surah.id, _from, _to);

  void _move(int from) => setState(() {
        _from = from;
        _ayahs = _load();
      });

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: '${widget.surah.id} · ${widget.surah.nameBosnian} — ajeti $_from–$_to od ${widget.surah.ayahCount}',
      width: 760,
      actions: [
        ActionButton(label: 'Prethodni', disabledReason: _from == 1 ? 'Ovo je početak sure.' : null, onPressed: () => _move(_from - _step)),
        ActionButton(label: 'Sljedeći', disabledReason: _to == widget.surah.ayahCount ? 'Ovo je kraj sure.' : null, onPressed: () => _move(_from + _step)),
        FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Zatvori')),
      ],
      child: FutureView(future: _ayahs, onRetry: () => _move(_from), builder: (ayahs) => QuranWords(ayahs: ayahs)),
    );
  }
}
