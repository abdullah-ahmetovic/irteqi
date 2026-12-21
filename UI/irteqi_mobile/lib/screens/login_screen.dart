import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../utils/app_theme.dart';
import '../utils/config.dart';
import '../utils/navigation.dart';
import '../utils/validators.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/form_fields.dart';
import '../widgets/live_page.dart';
import 'register_screen.dart';
import 'reset_password_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with FormSubmit {
  final _username = TextEditingController();
  final _password = TextEditingController();

  @override
  void initState() {
    super.initState();
    error = context.read<AuthProvider>().message;
  }

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() => submit(() => context.read<AuthProvider>().login(_username.text.trim(), _password.text));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: AppColors.primaryDark,
            child: const SafeArea(
              bottom: false,
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Column(
                  children: [
                    Text('اِرْتَقِ',
                        textDirection: TextDirection.rtl,
                        style: TextStyle(fontFamily: AppTheme.arabicFontFamily, fontSize: 56, height: 1.6, color: AppColors.accent)),
                    Text('Irteqi', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: Colors.white)),
                    SizedBox(height: 6),
                    Text(Config.academyName, style: TextStyle(fontSize: 13, color: Color(0xFFDCEBE5))),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: FormPage(
              formKey: formKey,
              error: error,
              children: [
                const SizedBox(height: 8),
                const Text('Prijava', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
                const Text('Za učenike akademije.', style: TextStyle(color: AppColors.muted)),
                const SizedBox(height: 18),
                LabeledField(
                  label: 'Korisničko ime',
                  required: true,
                  child: TextFormField(
                    controller: _username,
                    autocorrect: false,
                    textInputAction: TextInputAction.next,
                    validator: (v) => Validators.required(v, 'Unesite korisničko ime.'),
                  ),
                ),
                const SizedBox(height: 14),
                LabeledField(
                  label: 'Lozinka',
                  required: true,
                  child: PasswordField(
                    controller: _password,
                    validator: (v) => Validators.required(v, 'Unesite lozinku.'),
                    onSubmitted: _login,
                  ),
                ),
                const SizedBox(height: 20),
                WideButton(label: 'Prijavi se', busy: busy, onPressed: _login),
                TextButton(
                  onPressed: () => openDetails<void>(context, const ResetPasswordScreen()),
                  child: const Text('Zaboravljena lozinka?'),
                ),
                const SizedBox(height: 10),
                WideButton(
                  label: 'Napravi novi nalog',
                  outlined: true,
                  onPressed: () => openDetails<void>(context, const RegisterScreen()),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
