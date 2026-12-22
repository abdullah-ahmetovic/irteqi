import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../utils/validators.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/form_fields.dart';
import '../widgets/live_page.dart';
import '../widgets/user_fields.dart';

/// Novi nalog učenika. Poslije registracije učenik je prijavljen i popunjava zahtjev za upis.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> with FormSubmit {
  final _user = UserFormData();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void dispose() {
    _user.dispose();
    _username.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  @override
  Set<String> get errorFields => const {'username', 'email', 'phone', 'password'};

  Future<void> _register() async {
    final registered = await submit(() => context.read<AuthProvider>().register({
          ..._user.toRequest(),
          'username': _username.text.trim(),
          'password': _password.text,
          'passwordConfirm': _confirm.text,
        }));
    if (registered && mounted) showSuccess(context, 'Nalog je napravljen. Sada popunite zahtjev za upis.');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(titleSpacing: 0, title: const Text('Novi nalog')),
      body: SafeArea(
        child: FormPage(
          formKey: formKey,
          error: error,
          children: [
            UserFields(_user, fieldError: fieldError),
            const SizedBox(height: 14),
            LabeledField(
              label: 'Korisničko ime',
              error: fieldError('username'),
              required: true,
              child: TextFormField(
                controller: _username,
                autocorrect: false,
                textInputAction: TextInputAction.next,
                validator: Validators.username,
                decoration: const InputDecoration(helperText: '3–50 znakova: slova, brojevi, tačka i donja crta.'),
              ),
            ),
            const SizedBox(height: 14),
            LabeledField(
              label: 'Lozinka',
              error: fieldError('password'),
              required: true,
              child: PasswordField(controller: _password, validator: Validators.password, helper: 'Od 8 do 100 znakova.'),
            ),
            const SizedBox(height: 14),
            LabeledField(
              label: 'Potvrda lozinke',
              required: true,
              child: PasswordField(
                controller: _confirm,
                validator: (v) => Validators.passwordConfirm(v, _password.text),
                onSubmitted: _register,
              ),
            ),
            const SizedBox(height: 22),
            WideButton(label: 'Napravi nalog', busy: busy, onPressed: _register),
          ],
        ),
      ),
    );
  }
}
