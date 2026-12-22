import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../utils/navigation.dart';
import '../utils/validators.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/form_fields.dart';
import '../widgets/live_page.dart';
import '../widgets/master_screen.dart';

/// Promjena lozinke; stara lozinka je obavezna.
class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> with FormSubmit {
  final _old = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  @override
  Set<String> get errorFields => const {'oldPassword', 'newPassword'};

  @override
  void dispose() {
    _old.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final saved = await submit(() => context.read<AuthProvider>().changePassword(_old.text, _password.text, _confirm.text));
    if (!saved || !mounted) return;
    showSuccess(context, 'Lozinka je promijenjena.');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return MasterScreen(
      section: AppSection.profile,
      title: 'Promjena lozinke',
      isDetails: true,
      child: FormPage(
        formKey: formKey,
        error: error,
        children: [
          LabeledField(
            label: 'Stara lozinka',
            error: fieldError('oldPassword'),
            required: true,
            child: PasswordField(controller: _old, validator: (v) => Validators.required(v, 'Stara lozinka je obavezna.')),
          ),
          const SizedBox(height: 14),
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
            child: PasswordField(
              controller: _confirm,
              validator: (v) => Validators.passwordConfirm(v, _password.text),
              onSubmitted: _save,
            ),
          ),
          const SizedBox(height: 22),
          WideButton(label: 'Promijeni lozinku', busy: busy, onPressed: _save),
        ],
      ),
    );
  }
}
