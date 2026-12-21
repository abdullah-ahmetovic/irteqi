import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/user.dart';
import '../providers/auth_provider.dart';
import '../providers/process_providers.dart';
import '../utils/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/image_picker.dart';
import '../utils/navigation.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/master_screen.dart';
import 'academy_screen.dart';
import 'change_password_screen.dart';
import 'profile_edit_screen.dart';

/// Profil: slika i podaci učenika, podaci o upisu, promjena lozinke i odjava.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.isDetails = false});

  /// Dok učenik nije upisan nema donjeg menija, pa se profil otvara kao podekran.
  final bool isDetails;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _uploading = false;

  Future<void> _changeImage() async {
    final auth = context.read<AuthProvider>();
    try {
      final image = await ImagePickerHelper.pick();
      if (image == null || !mounted) return;
      setState(() => _uploading = true);
      await auth.updateImage(image);
      if (mounted) showSuccess(context, 'Slika je sačuvana.');
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _logout() async {
    final auth = context.read<AuthProvider>();
    final confirmed = await confirmAction(
      context,
      title: 'Odjava',
      message: 'Da li se želite odjaviti?',
      confirmLabel: 'Odjavi se',
      onConfirm: () async {},
    );
    // Odjava zamjenjuje ekran, pa se izvršava tek kad je dijalog zatvoren.
    if (confirmed) await auth.logout();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    if (user == null) return const SizedBox.shrink();
    return MasterScreen(
      section: AppSection.profile,
      title: 'Profil',
      isDetails: widget.isDetails,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
        children: [
          _userCard(user),
          _studyCard(),
          AppCard(
            child: Column(
              children: [
                _menuRow(Icons.edit_outlined, 'Uredi podatke', () => openDetails<void>(context, const ProfileEditScreen())),
                _menuRow(Icons.lock_outline, 'Promijeni lozinku', () => openDetails<void>(context, const ChangePasswordScreen())),
                _menuRow(Icons.menu_book_outlined, 'O akademiji', () => openDetails<void>(context, const AcademyScreen())),
              ],
            ),
          ),
          WideButton(label: 'Odjavi se', icon: Icons.logout, outlined: true, onPressed: _logout),
        ],
      ),
    );
  }

  Widget _userCard(User user) => AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                UserAvatar(userId: user.id, name: user.fullName, imagePath: user.imagePath, size: 68),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user.fullName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                      Text('@${user.username}', style: const TextStyle(fontSize: 13, color: AppColors.muted)),
                      TextButton.icon(
                        style: TextButton.styleFrom(padding: EdgeInsets.zero, textStyle: const TextStyle(fontSize: 13)),
                        onPressed: _uploading ? null : _changeImage,
                        icon: const Icon(Icons.photo_camera_outlined, size: 17),
                        label: Text(_uploading ? 'Šaljem sliku…' : 'Promijeni sliku'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Text('JPG, PNG ili WebP, do 2 MB', style: TextStyle(fontSize: 12, color: AppColors.faint)),
            const Divider(height: 22),
            InfoRow('E-mail', user.email),
            InfoRow('Telefon', user.phone ?? '—'),
            InfoRow('Grad', user.cityName ?? '—'),
          ],
        ),
      );

  Widget _studyCard() {
    final enrollment = context.watch<EnrollmentProvider>().mine;
    final profile = enrollment?.profile;
    if (enrollment == null || profile == null) return const SizedBox.shrink();
    return AppCard(
      title: 'Učenje',
      child: Column(
        children: [
          InfoRow('Upis', enrollment.status.label),
          if (enrollment.teacherName != null) InfoRow('Učitelj', enrollment.teacherName!),
          InfoRow('Nivo', profile.levelName),
          InfoRow('Cilj', profile.goalNote == null ? profile.goal.label : '${profile.goal.label}: ${profile.goalNote}'),
          InfoRow('Vrijeme za učenje', '${profile.dailyMinutes} min dnevno'),
          InfoRow('Datum rođenja', Fmt.date(profile.dateOfBirth)),
        ],
      ),
    );
  }

  Widget _menuRow(IconData icon, String title, VoidCallback onTap) => ListRow(
        leading: IconBox(icon),
        title: title,
        trailing: const [Icon(Icons.chevron_right, color: AppColors.faint)],
        onTap: onTap,
      );
}
