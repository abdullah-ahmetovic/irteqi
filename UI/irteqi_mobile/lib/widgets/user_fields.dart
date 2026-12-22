import 'package:material_ui/material_ui.dart';

import '../models/user.dart';
import '../utils/validators.dart';
import 'form_fields.dart';

/// Lični podaci koji su isti kod registracije i kod izmjene profila.
class UserFormData {
  UserFormData([User? user])
      : firstName = TextEditingController(text: user?.firstName),
        lastName = TextEditingController(text: user?.lastName),
        email = TextEditingController(text: user?.email),
        phone = TextEditingController(text: user?.phone);

  final TextEditingController firstName, lastName, email, phone;

  Map<String, dynamic> toRequest() => {
        'firstName': firstName.text.trim(),
        'lastName': lastName.text.trim(),
        'email': email.text.trim(),
        'phone': phone.text.trim().isEmpty ? null : phone.text.trim(),
      };

  void dispose() {
    for (final c in [firstName, lastName, email, phone]) {
      c.dispose();
    }
  }
}

class UserFields extends StatelessWidget {
  const UserFields(this.data, {super.key, required this.fieldError});
  final UserFormData data;

  /// Greška sa API-ja za polje (npr. e-mail koji već ima nalog).
  final String? Function(String field) fieldError;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FieldRow(
            LabeledField(
              label: 'Ime',
              required: true,
              child: TextFormField(
                controller: data.firstName,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                validator: (v) => Validators.length(v, 'Ime', min: 2, max: 50),
              ),
            ),
            LabeledField(
              label: 'Prezime',
              required: true,
              child: TextFormField(
                controller: data.lastName,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                validator: (v) => Validators.length(v, 'Prezime', min: 2, max: 50),
              ),
            ),
          ),
          const SizedBox(height: 14),
          LabeledField(
            label: 'E-mail',
            error: fieldError('email'),
            required: true,
            child: TextFormField(
              controller: data.email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              validator: Validators.email,
              decoration: const InputDecoration(hintText: 'ime@domena.ba'),
            ),
          ),
          const SizedBox(height: 14),
          LabeledField(
            label: 'Telefon',
            error: fieldError('phone'),
            child: TextFormField(
              controller: data.phone,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
              validator: Validators.phone,
              decoration: const InputDecoration(hintText: '061 222 333'),
            ),
          ),
        ],
      );
}
