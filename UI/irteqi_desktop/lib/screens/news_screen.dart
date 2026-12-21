import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/enums.dart';
import '../models/news.dart';
import '../providers/api_client.dart';
import '../providers/process_providers.dart';
import '../utils/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/image_picker.dart';
import '../utils/navigation.dart';
import '../utils/validators.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/form_fields.dart';
import '../widgets/master_screen.dart';
import '../widgets/paged_table.dart';

/// Obavijesti sa slikom koje učenici vide u mobilnoj aplikaciji.
class NewsScreen extends StatefulWidget {
  const NewsScreen({super.key});

  @override
  State<NewsScreen> createState() => _NewsScreenState();
}

class _NewsScreenState extends State<NewsScreen> {
  late final _provider = context.read<NewsProvider>();
  String _title = '';
  News? _editing;
  bool _formOpen = false;
  int _formNo = 0;

  void _open([News? news]) => setState(() {
        _editing = news;
        _formOpen = true;
        _formNo++;
      });

  void _close() => setState(() {
        _editing = null;
        _formOpen = false;
      });

  Future<void> _delete(News news) async {
    final done = await confirmAction(
      context,
      title: 'Brisanje obavijesti',
      message: 'Obrisati obavijest „${news.title}“? Brišu se tekst i slika.',
      confirmLabel: 'Obriši',
      danger: true,
      onConfirm: () => _provider.delete(news.id),
    );
    if (!done || !mounted) return;
    showSuccess(context, 'Obavijest je obrisana.');
    if (_editing?.id == news.id) _close();
  }

  @override
  Widget build(BuildContext context) {
    return MasterScreen(
      section: AppSection.news,
      title: 'Obavijesti',
      subtitle: 'Vijesti za učenike (prikazuju se u mobilnoj aplikaciji)',
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 6,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: SearchBox(hint: 'Pretraži po naslovu...', onChanged: (v) => setState(() => _title = v)),
                    ),
                  ),
                  ActionButton(label: 'Nova obavijest', icon: Icons.add, style: ActionStyle.primary, onPressed: _open),
                ]),
                const SizedBox(height: 14),
                PagedTable<News>(
                  filter: _title,
                  refreshOn: _provider,
                  load: (page, size) => _provider.get(filter: {'title': _title}, page: page, pageSize: size),
                  onRowTap: _open,
                  isSelected: (n) => n.id == _editing?.id,
                  emptyText: 'Nema obavijesti.',
                  columns: [
                    TableColumnDef(
                      'Obavijest',
                      (n) => Row(children: [
                        ClipRRect(borderRadius: BorderRadius.circular(6), child: SizedBox(width: 64, height: 42, child: _image(n))),
                        const SizedBox(width: 12),
                        Expanded(child: Text(n.title, style: const TextStyle(fontWeight: FontWeight.w600))),
                      ]),
                      flex: 6,
                    ),
                    TableColumnDef('Datum objave', (n) => Text(Fmt.date(n.publishedAt)), flex: 3),
                    TableColumnDef(
                      'Status',
                      (n) => n.isPublished ? const StatusBadge('Objavljeno', StatusColors.done) : const StatusBadge('Skriveno', StatusColors.cancelled),
                      width: 118,
                    ),
                    TableColumnDef('', (n) => ActionButton(label: 'Obriši', small: true, style: ActionStyle.danger, onPressed: () => _delete(n)), width: 105),
                  ],
                ),
              ],
            ),
          ),
          if (_formOpen) ...[
            const SizedBox(width: 18),
            Expanded(flex: 5, child: _NewsForm(key: ValueKey(_formNo), news: _editing, image: _editing == null ? null : _image(_editing!), onClose: _close)),
          ],
        ],
      ),
    );
  }

  Widget _image(News n) => ApiImage(
        'News/${n.id}/image',
        version: '${_provider.imageVersion}',
        fallback: Container(color: AppColors.primary100, child: const Icon(Icons.image_outlined, color: AppColors.primary)),
      );
}

class _NewsForm extends StatefulWidget {
  const _NewsForm({super.key, this.news, this.image, required this.onClose});
  final News? news;
  final Widget? image;
  final VoidCallback onClose;

  @override
  State<_NewsForm> createState() => _NewsFormState();
}

class _NewsFormState extends State<_NewsForm> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.news?.title);
  late final _content = TextEditingController(text: widget.news?.content);
  late DateTime _publishedAt = widget.news?.publishedAt ?? DateTime.now();
  late bool _isPublished = widget.news?.isPublished ?? true;
  UploadFile? _image;
  bool _imageMissing = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _content.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final image = await ImagePickerHelper.pick();
      if (image != null && mounted) {
        setState(() {
          _image = image;
          _imageMissing = false;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _pickPublishedAt() async {
    final date = await pickDate(context, _publishedAt);
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_publishedAt),
      builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true), child: child!),
    );
    if (time == null || !mounted) return;
    setState(() => _publishedAt = DateTime(date.year, date.month, date.day, time.hour, time.minute));
  }

  /// Objavljena obavijest se odmah vidi učenicima, pa datum objave ne može biti u budućnosti.
  bool get _dateInFuture => _isPublished && _publishedAt.isAfter(DateTime.now());

  Future<void> _save() async {
    setState(() => _imageMissing = widget.news == null && _image == null);
    if (!_formKey.currentState!.validate() || _imageMissing || _dateInFuture) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<NewsProvider>().save(
        widget.news?.id,
        {
          'title': _title.text.trim(),
          'content': _content.text.trim(),
          'publishedAt': _publishedAt.toUtc().toIso8601String(),
          'isPublished': '$_isPublished',
        },
        _image,
      );
      if (!mounted) return;
      showSuccess(context, 'Obavijest je sačuvana.');
      widget.onClose();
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
    return AppCard(
      title: widget.news == null ? 'Nova obavijest' : 'Izmjena obavijesti',
      actions: [IconButton(tooltip: 'Zatvori', onPressed: widget.onClose, icon: const Icon(Icons.close, size: 19))],
      child: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteractionIfError,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_error != null) ...[ErrorBox(_error!), const SizedBox(height: 14)],
            LabeledField(
              label: 'Naslov',
              required: true,
              child: TextFormField(controller: _title, maxLength: 150, validator: (v) => Validators.length(v, 'Naslov', min: 3, max: 150)),
            ),
            const SizedBox(height: 8),
            LabeledField(
              label: 'Tekst',
              required: true,
              child: TextFormField(
                controller: _content,
                minLines: 5,
                maxLines: 10,
                maxLength: 5000,
                validator: (v) => Validators.length(v, 'Tekst', min: 10, max: 5000),
              ),
            ),
            const SizedBox(height: 8),
            LabeledField(
              label: 'Slika',
              required: true,
              child: Row(children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    width: 180,
                    height: 108,
                    child: _image != null
                        ? Image.memory(_image!.bytes, fit: BoxFit.cover)
                        : (widget.image ?? Container(color: AppColors.primary50, child: const Icon(Icons.image_outlined, size: 30, color: AppColors.primary))),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    ActionButton(label: 'Odaberi sliku', icon: Icons.upload_outlined, small: true, onPressed: _pickImage),
                    const SizedBox(height: 6),
                    const Text('JPG, PNG ili WebP, najviše 2 MB.', style: TextStyle(fontSize: 12, color: AppColors.faint)),
                    if (_imageMissing) const Text('Odaberite sliku.', style: TextStyle(fontSize: 12, color: AppColors.danger)),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: 14),
            FieldRow(
              LabeledField(
                label: 'Datum objave',
                required: true,
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: _pickPublishedAt,
                  child: InputDecorator(
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.calendar_today_outlined, size: 17),
                      errorText: _dateInFuture ? 'Datum objave ne može biti u budućnosti.' : null,
                      errorMaxLines: 2,
                    ),
                    child: Text('${Fmt.date(_publishedAt)} ${Fmt.time(_publishedAt)}'),
                  ),
                ),
              ),
              LabeledField(
                label: 'Objavljeno',
                child: Row(children: [
                  Switch(value: _isPublished, onChanged: (v) => setState(() => _isPublished = v)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(_isPublished ? 'Vidljivo učenicima' : 'Skriveno')),
                ]),
              ),
            ),
            const SizedBox(height: 18),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              OutlinedButton(onPressed: widget.onClose, child: const Text('Odustani')),
              const SizedBox(width: 10),
              SubmitButton(label: 'Spremi obavijest', busy: _busy, onPressed: _save),
            ]),
          ],
        ),
      ),
    );
  }
}
