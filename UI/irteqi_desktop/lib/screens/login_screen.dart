import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../utils/app_theme.dart';
import '../utils/config.dart';
import '../utils/validators.dart';
import '../widgets/dialogs.dart';
import '../widgets/form_fields.dart';
import '../widgets/master_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _hidePassword = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _error = context.read<AuthProvider>().message;
  }

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<AuthProvider>().login(_username.text.trim(), _password.text);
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
    return Scaffold(
      body: Row(
        children: [
          Expanded(
            child: Container(
              color: AppColors.primaryDark,
              padding: const EdgeInsets.all(48),
              child: const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('اِرْتَقِ',
                      textDirection: TextDirection.rtl,
                      style: TextStyle(fontFamily: AppTheme.arabicFontFamily, fontSize: 88, height: 1.6, color: AppColors.accent)),
                  SizedBox(height: 8),
                  Text('Irteqi', style: TextStyle(fontSize: 40, fontWeight: FontWeight.w700, color: Colors.white)),
                  SizedBox(height: 10),
                  Text("Planiranje i praćenje hifza Kur'ana", style: TextStyle(fontSize: 16, color: Color(0xFFDCEBE5))),
                  SizedBox(height: 40),
                  Text(Config.academyName, style: TextStyle(color: Color(0xFF9DBFB3))),
                ],
              ),
            ),
          ),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(32),
                child: SizedBox(width: 380, child: _form()),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _form() => Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteractionIfError,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AppLogo(color: AppColors.primaryDark),
            const SizedBox(height: 22),
            const Text('Prijava', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            const Text('Za učitelje i administratore akademije.', style: TextStyle(color: AppColors.muted)),
            const SizedBox(height: 22),
            if (_error != null) ...[ErrorBox(_error!), const SizedBox(height: 16)],
            LabeledField(
              label: 'Korisničko ime',
              required: true,
              child: TextFormField(
                key: const Key('login-username'),
                controller: _username,
                autofocus: true,
                textInputAction: TextInputAction.next,
                validator: (v) => Validators.required(v, 'Unesite korisničko ime.'),
              ),
            ),
            const SizedBox(height: 16),
            LabeledField(
              label: 'Lozinka',
              required: true,
              child: TextFormField(
                key: const Key('login-password'),
                controller: _password,
                obscureText: _hidePassword,
                onFieldSubmitted: (_) => _login(),
                validator: (v) => Validators.required(v, 'Unesite lozinku.'),
                decoration: InputDecoration(
                  suffixIcon: IconButton(
                    tooltip: _hidePassword ? 'Prikaži lozinku' : 'Sakrij lozinku',
                    onPressed: () => setState(() => _hidePassword = !_hidePassword),
                    icon: Icon(_hidePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 18),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 22),
            SubmitButton(label: 'Prijavi se', busy: _busy, onPressed: _login),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => showDialog(context: context, builder: (_) => const _ResetPasswordDialog()),
              child: const Text('Zaboravljena lozinka?'),
            ),
          ],
        ),
      );
}

/// Zaboravljena lozinka: 1) e-mail → šalje se kod od 6 cifara, 2) kod i nova lozinka.
class _ResetPasswordDialog extends StatefulWidget {
  const _ResetPasswordDialog();

  @override
  State<_ResetPasswordDialog> createState() => _ResetPasswordDialogState();
}

class _ResetPasswordDialogState extends State<_ResetPasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _codeSent = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_email, _code, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = context.read<AuthProvider>();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_codeSent) {
        await auth.resetPassword(_email.text.trim(), _code.text.trim(), _password.text, _confirm.text);
        if (!mounted) return;
        showSuccess(context, 'Lozinka je promijenjena. Prijavite se novom lozinkom.');
        Navigator.pop(context);
      } else {
        await auth.forgotPassword(_email.text.trim());
        if (mounted) setState(() => _codeSent = true);
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: 'Zaboravljena lozinka',
      width: 440,
      error: _error,
      actions: [
        OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Odustani')),
        SubmitButton(label: _codeSent ? 'Postavi lozinku' : 'Pošalji kod', busy: _busy, onPressed: _submit),
      ],
      child: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteractionIfError,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(_codeSent
                ? 'Ako nalog sa ovim e-mailom postoji, poslan je kod od 6 cifara. Kod važi 15 minuta.'
                : 'Unesite e-mail svog naloga. Poslat ćemo vam kod za novu lozinku.'),
            const SizedBox(height: 16),
            LabeledField(
              label: 'E-mail',
              required: true,
              child: TextFormField(controller: _email, enabled: !_codeSent, validator: Validators.email),
            ),
            if (_codeSent) ...[
              const SizedBox(height: 14),
              LabeledField(
                label: 'Kod iz e-maila',
                required: true,
                child: TextFormField(
                  controller: _code,
                  maxLength: 6,
                  validator: (v) => RegExp(r'^\d{6}$').hasMatch(v?.trim() ?? '') ? null : 'Kod ima tačno 6 cifara.',
                ),
              ),
              LabeledField(
                label: 'Nova lozinka',
                required: true,
                child: TextFormField(controller: _password, obscureText: true, validator: Validators.password),
              ),
              const SizedBox(height: 14),
              LabeledField(
                label: 'Potvrda nove lozinke',
                required: true,
                child: TextFormField(
                  controller: _confirm,
                  obscureText: true,
                  validator: (v) => Validators.passwordConfirm(v, _password.text),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
