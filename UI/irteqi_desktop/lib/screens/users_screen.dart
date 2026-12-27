import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/enums.dart';
import '../models/reference.dart';
import '../models/user.dart';
import '../providers/api_client.dart';
import '../providers/auth_provider.dart';
import '../providers/process_providers.dart';
import '../providers/reference_providers.dart';
import '../utils/app_theme.dart';
import '../utils/image_picker.dart';
import '../utils/navigation.dart';
import '../utils/validators.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/form_fields.dart';
import '../widgets/master_screen.dart';
import '../widgets/paged_table.dart';
import '../widgets/reference_dialog.dart';
import 'reference_data_screen.dart';

/// Status naloga u filteru.
enum _UserStatus {
  active('Aktivan', isActive: true, isBlocked: false),
  blocked('Blokiran', isActive: true, isBlocked: true),
  deactivated('Deaktiviran', isActive: false);

  const _UserStatus(this.label, {required this.isActive, this.isBlocked});
  final String label;
  final bool isActive;
  final bool? isBlocked;
}

/// Korisnici: dodavanje i uređivanje učitelja i administratora, blokiranje, brisanje i ponovno aktiviranje.
class UsersScreen extends StatefulWidget {
  const UsersScreen({super.key});

  @override
  State<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends State<UsersScreen> {
  late final _provider = context.read<UserProvider>();
  String _text = '';
  String? _role;
  _UserStatus? _status;

  Future<void> _edit([User? user]) async {
    final message = await showDialog<String>(context: context, builder: (_) => _UserDialog(user));
    if (message != null && mounted) showSuccess(context, message);
  }

  Future<void> _toggleBlocked(User user) async {
    final block = !user.isBlocked;
    final done = await confirmAction(
      context,
      title: block ? 'Blokiranje korisnika' : 'Deblokiranje korisnika',
      message: block
          ? 'Blokirati korisnika ${user.fullName}? Odmah će biti odjavljen i neće se moći prijaviti.${_studentsWarning(user)}'
          : 'Deblokirati korisnika ${user.fullName}? Ponovo će se moći prijaviti.',
      confirmLabel: block ? 'Blokiraj' : 'Deblokiraj',
      danger: block,
      onConfirm: () => _provider.setBlocked(user.id, block),
    );
    if (done && mounted) showSuccess(context, block ? 'Korisnik je blokiran.' : 'Korisnik je deblokiran.');
  }

  /// Upozorenje administratoru: učenici blokiranog učitelja nemaju ko da im pregleda predaje.
  String _studentsWarning(User user) {
    final count = user.teacherProfile?.activeStudents ?? 0;
    if (count == 0) return '';
    return '\n\nPažnja: ovaj učitelj ima aktivnih učenika: $count. Dok je blokiran, njihove predaje i zahtjevi za termin ostaju bez odgovora.';
  }

  Future<void> _activate(User user) async {
    final done = await confirmAction(
      context,
      title: 'Aktiviranje korisnika',
      message: 'Ponovo aktivirati korisnika ${user.fullName}? Prijavljivat će se postojećim korisničkim imenom i lozinkom.'
          '${user.roles.contains(Roles.student) ? ' Ranije članstvo ostaje završeno, pa učenik šalje novi zahtjev za upis.' : ''}'
          '${user.isBlocked ? '\n\nNalog je i blokiran, pa ga za prijavu treba i deblokirati.' : ''}',
      confirmLabel: 'Aktiviraj',
      onConfirm: () => _provider.activate(user.id),
    );
    if (done && mounted) showSuccess(context, 'Korisnik je ponovo aktivan.');
  }

  Future<void> _delete(User user) async {
    var message = '';
    final done = await confirmAction(
      context,
      title: 'Brisanje korisnika',
      message: 'Obrisati korisnika ${user.fullName}? Ako korisnik ima povezane zapise, bit će deaktiviran umjesto brisanja.'
          '${user.roles.contains(Roles.student) ? ' Aktivnom učeniku se tada završava članstvo: plan se arhivira, a nepredani zadaci i budući termini se otkazuju.' : ''}',
      confirmLabel: 'Obriši',
      danger: true,
      onConfirm: () async => message = await _provider.remove(user.id),
    );
    if (done && mounted) showSuccess(context, message);
  }

  @override
  Widget build(BuildContext context) {
    final myId = context.read<AuthProvider>().user?.id;
    return MasterScreen(
      section: AppSection.users,
      title: 'Korisnici',
      subtitle: 'Učitelji, administratori i učenici',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(
              child: Wrap(spacing: 10, runSpacing: 10, children: [
                SearchBox(hint: 'Pretraži korisnike...', onChanged: (v) => setState(() => _text = v)),
                FilterDropdown<String>(
                  label: 'Uloga',
                  allLabel: 'Sve',
                  value: _role,
                  options: {for (final r in [Roles.admin, Roles.teacher, Roles.student]) r: Roles.label(r)},
                  onChanged: (v) => setState(() => _role = v),
                ),
                FilterDropdown<_UserStatus>(
                  label: 'Status',
                  value: _status,
                  options: {for (final s in _UserStatus.values) s: s.label},
                  onChanged: (v) => setState(() => _status = v),
                ),
              ]),
            ),
            ActionButton(label: 'Novi korisnik', icon: Icons.add, style: ActionStyle.primary, onPressed: _edit),
          ]),
          const SizedBox(height: 14),
          PagedTable<User>(
            filter: (_text, _role, _status),
            refreshOn: _provider,
            load: (page, size) => _provider.get(
              filter: {'text': _text, 'role': _role, 'isActive': _status?.isActive, 'isBlocked': _status?.isBlocked, 'newestFirst': true},
              page: page,
              pageSize: size,
            ),
            emptyText: 'Nema korisnika za odabrane filtere.',
            columns: [
              TableColumnDef(
                'Korisnik',
                (u) => UserCell(userId: u.id, name: u.fullName, imagePath: u.imagePath, subtitle: '@${u.username}'),
                flex: 5,
              ),
              TableColumnDef('E-mail', (u) => Text(u.email, overflow: TextOverflow.ellipsis), flex: 5),
              TableColumnDef('Uloga', (u) => Text(u.roles.map(Roles.label).join(', ')), flex: 3),
              TableColumnDef(
                'Status',
                (u) => !u.isActive
                    ? const StatusBadge('Deaktiviran', StatusColors.cancelled)
                    : (u.isBlocked ? const StatusBadge('Blokiran', StatusColors.rejected) : const StatusBadge('Aktivan', StatusColors.done)),
                flex: 2,
              ),
              TableColumnDef(
                'Blokiran',
                (u) => Tooltip(
                  message: u.id == myId ? 'Ne možete blokirati vlastiti nalog.' : (u.isBlocked ? 'Deblokiraj' : 'Blokiraj'),
                  child: Switch(
                    value: u.isBlocked,
                    activeTrackColor: AppColors.danger,
                    onChanged: u.id == myId ? null : (_) => _toggleBlocked(u),
                  ),
                ),
                width: 110,
              ),
              TableColumnDef(
                '',
                (u) => Wrap(spacing: 6, children: [
                  ActionButton(
                    label: 'Uredi',
                    small: true,
                    disabledReason: u.roles.contains(Roles.student) ? 'Podatke učenika mijenja sam učenik u mobilnoj aplikaciji.' : null,
                    onPressed: () => _edit(u),
                  ),
                  if (u.isActive)
                    ActionButton(
                      label: 'Obriši',
                      small: true,
                      style: ActionStyle.danger,
                      disabledReason: u.id == myId ? 'Ne možete obrisati vlastiti nalog.' : null,
                      onPressed: () => _delete(u),
                    )
                  else
                    ActionButton(label: 'Aktiviraj', small: true, onPressed: () => _activate(u)),
                ]),
                width: 190,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Novi korisnik ili izmjena. Kod izmjene lozinka se mijenja samo ako je označeno „Izmijeni lozinku“.
class _UserDialog extends StatefulWidget {
  const _UserDialog(this.user);
  final User? user;

  @override
  State<_UserDialog> createState() => _UserDialogState();
}

class _UserDialogState extends State<_UserDialog> with FormSubmit {
  late final _firstName = TextEditingController(text: widget.user?.firstName);
  late final _lastName = TextEditingController(text: widget.user?.lastName);
  late final _username = TextEditingController(text: widget.user?.username);
  late final _email = TextEditingController(text: widget.user?.email);
  late final _phone = TextEditingController(text: widget.user?.phone);
  late final _capacity = TextEditingController(text: '${widget.user?.teacherProfile?.maxStudents ?? 10}');
  late final _qualification = TextEditingController(text: widget.user?.teacherProfile?.qualification);
  late final _bio = TextEditingController(text: widget.user?.teacherProfile?.bio);
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  late String _role = widget.user?.roles.first ?? Roles.teacher;
  late int? _cityId = widget.user?.cityId;
  late bool _changePassword = _isNew;
  List<City> _cities = [];
  UploadFile? _image;

  @override
  Set<String> get errorFields => const {'username', 'email', 'phone', 'password', 'maxStudents'};

  bool get _isNew => widget.user == null;
  bool get _isTeacher => _role == Roles.teacher;

  @override
  void initState() {
    super.initState();
    _loadCities();
  }

  @override
  void dispose() {
    for (final c in [_firstName, _lastName, _username, _email, _phone, _capacity, _qualification, _bio, _password, _confirm]) {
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

  /// Novi grad bez napuštanja forme; poslije spremanja je odmah odabran.
  Future<void> _addCity() async {
    final provider = context.read<CityProvider>();
    try {
      final fields = await cityFields(context);
      if (!mounted) return;
      City? city;
      await showDialog<bool>(
        context: context,
        builder: (_) => ReferenceDialog(title: 'Novi grad', fields: fields, onSave: (values) async => city = await provider.insert(values)),
      );
      if (city == null) return;
      _cityId = city!.id;
      await _loadCities();
    } catch (e) {
      if (mounted) setState(() => error = errorText(e));
    }
  }

  Future<void> _pickImage() async {
    try {
      final image = await ImagePickerHelper.pick();
      if (image != null && mounted) {
        setState(() {
          _image = image;
          error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = errorText(e));
    }
  }

  static String? _textOrNull(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _save() async {
    final provider = context.read<UserProvider>();
    String? imageError;
    final saved = await submit(() async {
      final user = _isNew
          ? await provider.insert({..._request(), 'username': _username.text.trim(), 'role': _role})
          : await provider.update(widget.user!.id, {..._request(), 'changePassword': _changePassword});
      if (_image == null) return;
      try {
        await provider.setImage(user.id, _image!);
      } catch (e) {
        if (!_isNew) rethrow;
        // Nalog je već dodan, pa se forma zatvara: ponovno spremanje bi javilo da je korisničko ime zauzeto.
        imageError = errorText(e);
      }
    });
    if (!saved || !mounted) return;
    Navigator.pop(context, imageError == null ? 'Korisnik je sačuvan.' : 'Korisnik je dodan, ali bez slike: $imageError Sliku dodajte kroz „Uredi“.');
  }

  Map<String, dynamic> _request() => {
        'firstName': _firstName.text.trim(),
        'lastName': _lastName.text.trim(),
        'email': _email.text.trim(),
        'phone': _textOrNull(_phone),
        'cityId': _cityId,
        if (_changePassword) ...{'password': _password.text, 'passwordConfirm': _confirm.text},
        if (_isTeacher)
          'teacherProfile': {
            'maxStudents': int.parse(_capacity.text.trim()),
            'qualification': _textOrNull(_qualification),
            'bio': _textOrNull(_bio),
          },
      };

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: _isNew ? 'Novi korisnik' : 'Uređivanje korisnika — ${widget.user!.fullName}',
      width: 780,
      error: error,
      actions: [
        OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Odustani')),
        SubmitButton(label: _isNew ? 'Dodaj korisnika' : 'Spremi izmjene', busy: busy, onPressed: _save),
      ],
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 150, child: _imageColumn()),
          const SizedBox(width: 20),
          Expanded(child: Form(key: formKey, autovalidateMode: AutovalidateMode.onUserInteractionIfError, child: _fields())),
        ],
      ),
    );
  }

  Widget _imageColumn() => Column(
        children: [
          if (_image != null)
            ClipOval(child: Image.memory(_image!.bytes, width: 72, height: 72, fit: BoxFit.cover))
          else
            UserAvatar(
              userId: widget.user?.id ?? 0,
              name: widget.user?.fullName ?? '+',
              imagePath: widget.user?.imagePath,
              size: 72,
            ),
          const SizedBox(height: 12),
          ActionButton(label: _isNew ? 'Odaberi sliku' : 'Promijeni sliku', icon: Icons.upload_outlined, small: true, onPressed: _pickImage),
          const SizedBox(height: 6),
          const Text('JPG, PNG ili WebP, do 2 MB', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: AppColors.faint)),
        ],
      );

  Widget _fields() {
    const gap = SizedBox(height: 14);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldRow(
          LabeledField(label: 'Ime', required: true, child: TextFormField(controller: _firstName, validator: (v) => Validators.length(v, 'Ime', min: 2, max: 50))),
          LabeledField(label: 'Prezime', required: true, child: TextFormField(controller: _lastName, validator: (v) => Validators.length(v, 'Prezime', min: 2, max: 50))),
        ),
        gap,
        FieldRow(
          LabeledField(
            label: 'Korisničko ime',
            error: fieldError('username'),
            required: _isNew,
            child: TextFormField(
              controller: _username,
              enabled: _isNew,
              validator: _isNew ? Validators.username : null,
              decoration: InputDecoration(helperText: _isNew ? null : 'Korisničko ime se ne može mijenjati.'),
            ),
          ),
          LabeledField(
            label: 'E-mail',
            required: true,
            error: fieldError('email'),
            child: TextFormField(controller: _email, validator: Validators.email),
          ),
        ),
        gap,
        FieldRow(
          LabeledField(
            label: 'Telefon',
            error: fieldError('phone'),
            child: TextFormField(controller: _phone, validator: Validators.phone, decoration: const InputDecoration(helperText: 'npr. 061 222 333')),
          ),
          LabeledField(
            label: 'Grad',
            child: Row(children: [
              Expanded(
                child: SearchSelect<int>(
                  key: ValueKey((_cities.length, _cityId)),
                  initialValue: _cityId,
                  options: [for (final c in _cities) SelectOption(c.id, c.name, trailing: c.countryName)],
                  onChanged: (v) => _cityId = v,
                ),
              ),
              const SizedBox(width: 6),
              IconButton.outlined(tooltip: 'Dodaj novi grad', onPressed: _addCity, icon: const Icon(Icons.add, size: 18)),
            ]),
          ),
        ),
        gap,
        FieldRow(
          LabeledField(
            label: 'Uloga',
            required: true,
            child: DropdownButtonFormField<String>(
              initialValue: _role,
              items: [for (final r in [Roles.teacher, Roles.admin]) DropdownMenuItem(value: r, child: Text(Roles.label(r)))],
              // Uloga se bira pri dodavanju i poslije se ne mijenja.
              onChanged: _isNew ? (v) => setState(() => _role = v!) : null,
            ),
          ),
          _isTeacher
              ? LabeledField(
                  label: 'Kapacitet učenika',
                  error: fieldError('maxStudents'),
                  required: true,
                  child: TextFormField(
                    controller: _capacity,
                    validator: (v) => Validators.intRange(v, 1, 50, 'Unesite broj od 1 do 50.'),
                    decoration: const InputDecoration(helperText: 'Od 1 do 50'),
                  ),
                )
              : const SizedBox.shrink(),
        ),
        if (_isTeacher) ...[
          gap,
          LabeledField(
            label: 'Kvalifikacija',
            child: TextFormField(controller: _qualification, validator: (v) => Validators.length(v, 'Kvalifikacija', max: 200, required: false)),
          ),
          gap,
          LabeledField(
            label: 'Kratka biografija',
            child: TextFormField(controller: _bio, maxLines: 2, maxLength: 500),
          ),
        ],
        if (!_isNew)
          CheckboxListTile(
            value: _changePassword,
            onChanged: (v) => setState(() => _changePassword = v ?? false),
            title: const Text('Izmijeni lozinku', style: TextStyle(fontWeight: FontWeight.w600)),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
          )
        else
          gap,
        if (_changePassword)
          FieldRow(
            LabeledField(
              label: _isNew ? 'Lozinka' : 'Nova lozinka',
              error: fieldError('password'),
              required: true,
              child: TextFormField(
                controller: _password,
                obscureText: true,
                validator: Validators.password,
                decoration: const InputDecoration(helperText: 'Od 8 do 100 znakova'),
              ),
            ),
            LabeledField(
              label: 'Potvrda lozinke',
              required: true,
              child: TextFormField(controller: _confirm, obscureText: true, validator: (v) => Validators.passwordConfirm(v, _password.text)),
            ),
          ),
      ],
    );
  }
}
