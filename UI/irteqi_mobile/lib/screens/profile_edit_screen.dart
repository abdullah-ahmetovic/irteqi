import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/reference.dart';
import '../providers/api_client.dart';
import '../providers/auth_provider.dart';
import '../providers/reference_providers.dart';
import '../utils/navigation.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/form_fields.dart';
import '../widgets/live_page.dart';
import '../widgets/master_screen.dart';
import '../widgets/user_fields.dart';

/// Izmjena ličnih podataka učenika.
class ProfileEditScreen extends StatefulWidget {
  const ProfileEditScreen({super.key});

  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> with FormSubmit {
  late final _user = UserFormData(context.read<AuthProvider>().user);
  late int? _cityId = context.read<AuthProvider>().user?.cityId;
  List<City> _cities = [];

  @override
  Set<String> get errorFields => const {'email', 'phone'};

  @override
  void initState() {
    super.initState();
    _loadCities();
  }

  @override
  void dispose() {
    _user.dispose();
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

  Future<void> _save() async {
    final saved = await submit(() => context.read<AuthProvider>().updateProfile({..._user.toRequest(), 'cityId': _cityId}));
    if (!saved || !mounted) return;
    showSuccess(context, 'Podaci su sačuvani.');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return MasterScreen(
      section: AppSection.profile,
      title: 'Uredi podatke',
      isDetails: true,
      child: FormPage(
        formKey: formKey,
        error: error,
        children: [
          UserFields(_user, fieldError: fieldError),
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
          const SizedBox(height: 22),
          WideButton(label: 'Spremi izmjene', busy: busy, onPressed: _save),
        ],
      ),
    );
  }
}
