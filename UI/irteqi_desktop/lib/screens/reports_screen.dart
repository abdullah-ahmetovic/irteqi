import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../providers/api_client.dart';
import '../providers/auth_provider.dart';
import '../providers/process_providers.dart';
import '../utils/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/navigation.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/form_fields.dart';
import '../widgets/master_screen.dart';

enum _ReportType {
  studentProgress('Izvještaj o napretku učenika', 'Napredak'),
  teacherWork('Izvještaj o radu učitelja / grupe', 'RadUcitelja');

  const _ReportType(this.label, this.filePrefix);
  final String label, filePrefix;
}

/// PDF izvještaji: parametri lijevo, pregled desno, preuzimanje i ispis. PDF pravi API.
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  final _formKey = GlobalKey<FormState>();
  late final bool _isAdmin = context.read<AuthProvider>().isAdmin;
  _ReportType _type = _ReportType.studentProgress;
  Map<int, String> _students = {}, _teachers = {};
  int? _studentId, _teacherId;
  DateTime _from = DateTime.now().subtract(const Duration(days: 30));
  DateTime _to = DateTime.now();
  Uint8List? _pdf;
  String _fileName = '';
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadLists();
  }

  Future<void> _loadLists() async {
    try {
      final students = await context.read<StudentProvider>().getAll();
      if (!mounted) return;
      final teachers = _isAdmin ? await context.read<TeacherProvider>().getAll() : const [];
      if (!mounted) return;
      setState(() {
        _students = {for (final s in students) s.id: s.fullName};
        _teachers = {for (final t in teachers) t.id: t.fullName};
      });
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    }
  }

  Future<void> _generate() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final reports = context.read<ReportProvider>();
    try {
      final isStudent = _type == _ReportType.studentProgress;
      final pdf = isStudent ? await reports.studentProgress(_studentId!, _from, _to) : await reports.teacherWork(_teacherId, _from, _to);
      final name = isStudent ? _students[_studentId] : (_teachers[_teacherId] ?? (mounted ? context.read<AuthProvider>().user?.fullName : null));
      if (!mounted) return;
      setState(() {
        _pdf = pdf;
        _fileName = '${_type.filePrefix}_${Fmt.fileName(name ?? '')}_${Fmt.apiDate(_from)}_${Fmt.apiDate(_to)}.pdf';
      });
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _download() async {
    try {
      final saved = await FilePicker.saveFile(fileName: _fileName, bytes: _pdf!, mimeType: 'application/pdf', dialogTitle: 'Sačuvaj izvještaj');
      if (saved != null && mounted) showSuccess(context, 'Izvještaj je sačuvan.');
    } catch (e) {
      debugPrint('Spremanje izvještaja: $e');
      if (mounted) showError(context, 'Izvještaj nije sačuvan. Provjerite da li je fajl sa istim nazivom otvoren u drugom programu.');
    }
  }

  Future<void> _print() async {
    try {
      await Printing.layoutPdf(onLayout: (_) => _pdf!, name: _fileName);
    } catch (e) {
      debugPrint('Štampanje: $e');
      if (mounted) showError(context, 'Štampanje nije pokrenuto. Provjerite da li je štampač povezan.');
    }
  }

  /// Promjena parametara briše stari pregled, da se ne bi preuzeo pogrešan izvještaj.
  void _change(VoidCallback change) => setState(() {
        change();
        _pdf = null;
      });

  @override
  Widget build(BuildContext context) {
    return MasterScreen(
      section: AppSection.reports,
      title: 'Izvještaji',
      subtitle: 'PDF izvještaji za preuzimanje i ispis',
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 390, child: AppCard(title: 'Parametri izvještaja', child: Form(key: _formKey, autovalidateMode: AutovalidateMode.onUserInteractionIfError, child: _parameters()))),
          const SizedBox(width: 18),
          Expanded(child: _preview()),
        ],
      ),
    );
  }

  Widget _parameters() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error != null) ...[ErrorBox(_error!), const SizedBox(height: 14)],
          LabeledField(
            label: 'Vrsta izvještaja',
            required: true,
            child: Column(children: [for (final t in _ReportType.values) _typeTile(t)]),
          ),
          const SizedBox(height: 10),
          if (_type == _ReportType.studentProgress)
            _person('Učenik', 'Odaberite učenika.', _students, _studentId, (v) => _change(() => _studentId = v))
          else if (_isAdmin)
            _person('Učitelj', 'Odaberite učitelja.', _teachers, _teacherId, (v) => _change(() => _teacherId = v))
          else
            const Text('Izvještaj obuhvata vaš rad i vaše učenike.', style: TextStyle(color: AppColors.muted)),
          const SizedBox(height: 14),
          FieldRow(
            LabeledField(
              label: 'Od',
              required: true,
              child: DateField(initialValue: _from, lastDate: DateTime.now(), onChanged: (v) => _change(() => _from = v)),
            ),
            LabeledField(
              label: 'Do',
              required: true,
              child: DateField(
                initialValue: _to,
                lastDate: DateTime.now(),
                onChanged: (v) => _change(() => _to = v),
                validator: (v) => v != null && v.isBefore(DateTime(_from.year, _from.month, _from.day)) ? 'Mora biti poslije početka.' : null,
              ),
            ),
          ),
          const SizedBox(height: 18),
          SubmitButton(label: 'Generiši pregled', busy: _busy, onPressed: _generate),
        ],
      );

  Widget _person(String label, String error, Map<int, String> options, int? value, ValueChanged<int?> onChanged) => LabeledField(
        label: label,
        required: true,
        child: SearchSelect<int>(
          key: ValueKey((label, options.length)),
          initialValue: value,
          options: [for (final o in options.entries) SelectOption(o.key, o.value)],
          validator: (v) => v == null ? error : null,
          onChanged: onChanged,
        ),
      );

  Widget _typeTile(_ReportType type) {
    final selected = type == _type;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: selected ? AppColors.primary50 : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: selected ? AppColors.primary : AppColors.borderStrong),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => _change(() => _type = type),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Icon(selected ? Icons.check_circle : Icons.circle_outlined, size: 18, color: selected ? AppColors.primary : AppColors.borderStrong),
              const SizedBox(width: 10),
              Expanded(child: Text(type.label, style: TextStyle(fontWeight: selected ? FontWeight.w600 : FontWeight.w400))),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _preview() {
    final pdf = _pdf;
    return AppCard(
      title: 'Pregled',
      subtitle: pdf == null ? null : _fileName,
      padding: EdgeInsets.zero,
      actions: [
        ActionButton(label: 'Ispiši', icon: Icons.print_outlined, disabledReason: pdf == null ? 'Prvo generišite pregled.' : null, onPressed: _print),
        ActionButton(
            label: 'Preuzmi PDF',
            icon: Icons.download_outlined,
            style: ActionStyle.primary,
            disabledReason: pdf == null ? 'Prvo generišite pregled.' : null,
            onPressed: _download),
      ],
      child: SizedBox(
        height: 700,
        child: pdf == null
            ? const EmptyState('Odaberite parametre i kliknite „Generiši pregled“.', icon: Icons.picture_as_pdf_outlined)
            : PdfPreview(key: ValueKey(pdf.hashCode), build: (_) => pdf, useActions: false, maxPageWidth: 640, pdfFileName: _fileName, scrollViewDecoration: const BoxDecoration(color: AppColors.background)),
      ),
    );
  }
}
