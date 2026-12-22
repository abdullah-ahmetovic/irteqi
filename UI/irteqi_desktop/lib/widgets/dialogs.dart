import 'package:material_ui/material_ui.dart';

import '../providers/api_client.dart';
import '../utils/app_theme.dart';
import '../utils/validators.dart';
import 'form_fields.dart';

/// Izgled svih modala: naslov, „X“ gore desno, sadržaj koji se pomjera i dugmad na dnu.
class AppDialog extends StatelessWidget {
  const AppDialog({super.key, required this.title, this.width = 520, required this.child, required this.actions, this.error});

  final String title;
  final double width;
  final Widget child;
  final List<Widget> actions;

  /// Greška sa API-ja; prikazuje se u modalu, pa unos ostaje sačuvan.
  final String? error;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width, maxHeight: MediaQuery.sizeOf(context).height * 0.9),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 10, 12),
              child: Row(
                children: [
                  Expanded(child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
                  IconButton(tooltip: 'Zatvori', onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close, size: 20)),
                ],
              ),
            ),
            const Divider(),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (error != null) ...[ErrorBox(error!), const SizedBox(height: 14)],
                    child,
                  ],
                ),
              ),
            ),
            const Divider(),
            Container(
              color: AppColors.tableHeader,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [for (final a in actions) Padding(padding: const EdgeInsets.only(left: 10), child: a)],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ErrorBox extends StatelessWidget {
  const ErrorBox(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: AppColors.danger50, borderRadius: BorderRadius.circular(8)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.error_outline, size: 18, color: AppColors.danger),
            const SizedBox(width: 8),
            Expanded(child: Text(message, style: const TextStyle(color: AppColors.danger, fontSize: 13))),
          ],
        ),
      );
}

/// Dugme koje pokazuje da je zahtjev u toku i ne dozvoljava dvostruki klik.
class SubmitButton extends StatelessWidget {
  const SubmitButton({super.key, required this.label, required this.busy, required this.onPressed, this.danger = false});
  final String label;
  final bool busy, danger;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => FilledButton(
        onPressed: busy ? null : onPressed,
        style: danger ? FilledButton.styleFrom(backgroundColor: AppColors.danger) : null,
        child: busy
            ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
            : Text(label),
      );
}

/// Dijalog potvrde. Radnja se izvrši u dijalogu; ako API vrati grešku, poruka ostaje u dijalogu.
/// Vraća true kad je radnja uspjela.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  required Future<void> Function() onConfirm,
  bool danger = false,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (_) => _ActionDialog(
        title: title,
        message: message,
        confirmLabel: confirmLabel,
        danger: danger,
        onConfirm: (_) => onConfirm(),
      ),
    ) ??
    false;

/// Dijalog potvrde sa tekstom (razlog odbijanja ili otkazivanja, napomena o održanom terminu).
Future<bool> confirmWithText(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  required String fieldLabel,
  required Future<void> Function(String text) onConfirm,
  bool required = true,
  bool danger = true,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (_) => _ActionDialog(
        title: title,
        message: message,
        confirmLabel: confirmLabel,
        danger: danger,
        fieldLabel: fieldLabel,
        fieldRequired: required,
        onConfirm: onConfirm,
      ),
    ) ??
    false;

class _ActionDialog extends StatefulWidget {
  const _ActionDialog({
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.onConfirm,
    required this.danger,
    this.fieldLabel,
    this.fieldRequired = false,
  });

  final String title, message, confirmLabel;
  final String? fieldLabel;
  final bool danger, fieldRequired;
  final Future<void> Function(String text) onConfirm;

  @override
  State<_ActionDialog> createState() => _ActionDialogState();
}

class _ActionDialogState extends State<_ActionDialog> {
  final _formKey = GlobalKey<FormState>();
  final _text = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onConfirm(_text.text.trim());
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = errorText(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: widget.title,
      width: 460,
      error: _error,
      actions: [
        OutlinedButton(onPressed: () => Navigator.pop(context, false), child: const Text('Odustani')),
        SubmitButton(label: widget.confirmLabel, busy: _busy, danger: widget.danger, onPressed: _confirm),
      ],
      child: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteractionIfError,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.message),
            if (widget.fieldLabel != null) ...[
              const SizedBox(height: 16),
              LabeledField(
                label: widget.fieldLabel!,
                required: widget.fieldRequired,
                child: TextFormField(
                  controller: _text,
                  autofocus: true,
                  maxLines: 3,
                  maxLength: 500,
                  validator: (v) => Validators.length(v, widget.fieldLabel!,
                      min: widget.fieldRequired ? 10 : 0, max: 500, required: widget.fieldRequired),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Zajedničko za sve forme: provjera polja, slanje i greška sa API-ja.
/// Greška koja se odnosi na polje ([errorFields]) stoji ispod njega, a ostale iznad forme.
mixin FormSubmit<T extends StatefulWidget> on State<T> {
  final formKey = GlobalKey<FormState>();
  bool busy = false;
  String? error;
  ApiException? _fieldError;

  /// Polja ispod kojih ekran prikazuje grešku sa API-ja.
  Set<String> get errorFields => const {};

  String? fieldError(String field) => _fieldError?.field == field ? _fieldError!.message : null;

  /// Vraća true kad je unos ispravan i radnja uspjela.
  Future<bool> submit(Future<void> Function() action, {bool validate = true}) async {
    if (busy || (validate && !formKey.currentState!.validate())) return false;
    setState(() {
      busy = true;
      error = _fieldError = null;
    });
    try {
      await action();
      return true;
    } catch (e) {
      if (mounted) {
        setState(() => e is ApiException && errorFields.contains(e.field) ? _fieldError = e : error = errorText(e));
      }
      return false;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }
}

void showSuccess(BuildContext context, String message) => _showSnack(context, message, AppColors.primaryDark, Icons.check_circle_outline);

void showError(BuildContext context, Object error) => _showSnack(context, errorText(error), AppColors.danger, Icons.error_outline);

void showInfo(BuildContext context, String message) => _showSnack(context, message, AppColors.primaryDark, Icons.info_outline);

void _showSnack(BuildContext context, String message, Color color, IconData icon) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      width: 440,
      backgroundColor: color,
      content: Row(children: [Icon(icon, color: Colors.white, size: 18), const SizedBox(width: 10), Expanded(child: Text(message))]),
    ));
}
