import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../utils/validators.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/form_fields.dart';
import '../widgets/live_page.dart';

/// Zaboravljena lozinka: 1) e-mail → šalje se kod od 6 cifara, 2) kod i nova lozinka.
class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> with FormSubmit {
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _codeSent = false;

  @override
  Set<String> get errorFields => const {'code', 'newPassword'};

  @override
  void dispose() {
    for (final c in [_email, _code, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _sendCode() async {
    final sent = await submit(() => context.read<AuthProvider>().forgotPassword(_email.text.trim()));
    if (sent && mounted) setState(() => _codeSent = true);
  }

  /// Ispravan e-mail je već unesen, pa se šalje bez provjere ostalih polja.
  Future<void> _resendCode() async {
    final sent = await submit(() => context.read<AuthProvider>().forgotPassword(_email.text.trim()), validate: false);
    if (!sent || !mounted) return;
    _code.clear();
    showSuccess(context, 'Novi kod je poslan. Prethodni više ne važi.');
  }

  Future<void> _setPassword() async {
    final changed = await submit(() =>
        context.read<AuthProvider>().resetPassword(_email.text.trim(), _code.text.trim(), _password.text, _confirm.text));
    if (!changed || !mounted) return;
    showSuccess(context, 'Lozinka je promijenjena. Prijavite se novom lozinkom.');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(titleSpacing: 0, title: const Text('Zaboravljena lozinka')),
      body: SafeArea(
        child: FormPage(
          formKey: formKey,
          error: error,
          children: [
            Text(_codeSent
                ? 'Ako nalog sa ovim e-mailom postoji, poslan je kod od 6 cifara. Kod važi 15 minuta.'
                : 'Unesite e-mail svog naloga. Poslat ćemo vam kod za novu lozinku.'),
            const SizedBox(height: 16),
            LabeledField(
              label: 'E-mail',
              required: true,
              child: TextFormField(
                controller: _email,
                enabled: !_codeSent,
                keyboardType: TextInputType.emailAddress,
                validator: Validators.email,
              ),
            ),
            const SizedBox(height: 14),
            if (_codeSent) ...[
              LabeledField(
                label: 'Kod iz e-maila',
                error: fieldError('code'),
                required: true,
                child: TextFormField(
                  controller: _code,
                  maxLength: 6,
                  keyboardType: TextInputType.number,
                  validator: (v) => RegExp(r'^\d{6}$').hasMatch(v?.trim() ?? '') ? null : 'Kod ima tačno 6 cifara.',
                ),
              ),
              LabeledField(
                label: 'Nova lozinka',
                error: fieldError('newPassword'),
                required: true,
                child: PasswordField(controller: _password, validator: Validators.password, helper: 'Od 8 do 100 znakova.'),
              ),
              const SizedBox(height: 14),
              LabeledField(
                label: 'Potvrda nove lozinke',
                required: true,
                child: PasswordField(controller: _confirm, validator: (v) => Validators.passwordConfirm(v, _password.text)),
              ),
              const SizedBox(height: 8),
            ],
            const SizedBox(height: 8),
            WideButton(
              label: _codeSent ? 'Postavi lozinku' : 'Pošalji kod',
              busy: busy,
              onPressed: _codeSent ? _setPassword : _sendCode,
            ),
            if (_codeSent) TextButton(onPressed: busy ? null : _resendCode, child: const Text('Pošalji novi kod')),
          ],
        ),
      ),
    );
  }
}
