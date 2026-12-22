import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/reference.dart';
import '../providers/api_client.dart';
import '../providers/auth_provider.dart';
import '../providers/reference_providers.dart';
import '../utils/app_theme.dart';
import '../utils/image_picker.dart';
import '../utils/validators.dart';
import 'common.dart';
import 'dialogs.dart';
import 'form_fields.dart';

/// Profil prijavljenog korisnika: lični podaci, slika i promjena lozinke (stara lozinka je obavezna).
class ProfileDialog extends StatefulWidget {
  const ProfileDialog({super.key});

  @override
  State<ProfileDialog> createState() => _ProfileDialogState();
}

class _ProfileDialogState extends State<ProfileDialog> with FormSubmit {
  late final AuthProvider _auth = context.read<AuthProvider>();
  late final _firstName = TextEditingController(text: _auth.user!.firstName);
  late final _lastName = TextEditingController(text: _auth.user!.lastName);
  late final _email = TextEditingController(text: _auth.user!.email);
  late final _phone = TextEditingController(text: _auth.user!.phone);
  final _oldPassword = TextEditingController();
  final _newPassword = TextEditingController();
  final _confirm = TextEditingController();
  late int? _cityId = _auth.user!.cityId;
  List<City> _cities = [];
  bool _changePassword = false;

  @override
  Set<String> get errorFields => const {'email', 'phone', 'oldPassword', 'newPassword'};

  @override
  void initState() {
    super.initState();
    _loadCities();
  }

  @override
  void dispose() {
    for (final c in [_firstName, _lastName, _email, _phone, _oldPassword, _newPassword, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadCities() async {
    try {
      final cities = await context.read<CityProvider>().getAll();
      if (mounted) setState(() => _cities = cities);
    } catch (e) {
      if (mounted) setState(() => error = errorText(e));
    }
  }

  Future<void> _pickImage() async {
    try {
      final image = await ImagePickerHelper.pick();
      if (image == null) return;
      await _auth.updateImage(image);
      if (mounted) setState(() => error = null);
    } catch (e) {
      if (mounted) setState(() => error = errorText(e));
    }
  }

  Future<void> _save() async {
    final saved = await submit(() async {
      await _auth.updateProfile({
        'firstName': _firstName.text.trim(),
        'lastName': _lastName.text.trim(),
        'email': _email.text.trim(),
        'phone': _phone.text.trim().isEmpty ? null : _phone.text.trim(),
        'cityId': _cityId,
      });
      // Lozinka na kraju: ako stara nije tačna, dovoljno je ispraviti je i ponovo spremiti.
      if (_changePassword) await _auth.changePassword(_oldPassword.text, _newPassword.text, _confirm.text);
    });
    if (!saved || !mounted) return;
    showSuccess(context, 'Profil je sačuvan.');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    if (user == null) return const SizedBox.shrink();
    return AppDialog(
      title: 'Moj profil',
      width: 640,
      error: error,
      actions: [
        OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Odustani')),
        SubmitButton(label: 'Spremi izmjene', busy: busy, onPressed: _save),
      ],
      child: Form(
        key: formKey,
        autovalidateMode: AutovalidateMode.onUserInteractionIfError,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                UserAvatar(userId: user.id, name: user.fullName, imagePath: user.imagePath, size: 64),
                const SizedBox(width: 16),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('@${user.username}', style: const TextStyle(color: AppColors.muted)),
                    const SizedBox(height: 6),
                    ActionButton(label: 'Promijeni sliku', icon: Icons.upload_outlined, small: true, onPressed: _pickImage),
                    const SizedBox(height: 4),
                    const Text('JPG, PNG ili WebP, do 2 MB', style: TextStyle(fontSize: 12, color: AppColors.faint)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 18),
            FieldRow(
              LabeledField(
                label: 'Ime',
                required: true,
                child: TextFormField(controller: _firstName, validator: (v) => Validators.length(v, 'Ime', min: 2, max: 50)),
              ),
              LabeledField(
                label: 'Prezime',
                required: true,
                child: TextFormField(controller: _lastName, validator: (v) => Validators.length(v, 'Prezime', min: 2, max: 50)),
              ),
            ),
            const SizedBox(height: 14),
            FieldRow(
              LabeledField(
                label: 'E-mail',
                required: true,
                error: fieldError('email'),
                child: TextFormField(controller: _email, validator: Validators.email),
              ),
              LabeledField(
                label: 'Telefon',
                error: fieldError('phone'),
                child: TextFormField(
                  controller: _phone,
                  validator: Validators.phone,
                  decoration: const InputDecoration(helperText: 'npr. 061 222 333'),
                ),
              ),
            ),
            const SizedBox(height: 14),
            LabeledField(
              label: 'Grad',
              child: SearchSelect<int>(
                key: ValueKey(_cities.length),
                initialValue: _cityId,
                options: [for (final c in _cities) SelectOption(c.id, c.name, trailing: c.countryName)],
                onChanged: (v) => _cityId = v,
              ),
            ),
            const SizedBox(height: 10),
            CheckboxListTile(
              value: _changePassword,
              onChanged: (v) => setState(() => _changePassword = v ?? false),
              title: const Text('Promijeni lozinku', style: TextStyle(fontWeight: FontWeight.w600)),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
            ),
            if (_changePassword) ...[
              LabeledField(
                label: 'Stara lozinka',
                error: fieldError('oldPassword'),
                required: true,
                child: TextFormField(
                  controller: _oldPassword,
                  obscureText: true,
                  validator: (v) => Validators.required(v, 'Stara lozinka je obavezna.'),
                ),
              ),
              const SizedBox(height: 14),
              FieldRow(
                LabeledField(
                  label: 'Nova lozinka',
                  error: fieldError('newPassword'),
                  required: true,
                  child: TextFormField(controller: _newPassword, obscureText: true, validator: Validators.password),
                ),
                LabeledField(
                  label: 'Potvrda nove lozinke',
                  required: true,
                  child: TextFormField(
                    controller: _confirm,
                    obscureText: true,
                    validator: (v) => Validators.passwordConfirm(v, _newPassword.text),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
