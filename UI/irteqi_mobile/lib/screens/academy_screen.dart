import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/reference.dart';
import '../models/user.dart';
import '../providers/process_providers.dart';
import '../providers/reference_providers.dart';
import '../utils/app_theme.dart';
import '../utils/navigation.dart';
import '../widgets/common.dart';
import '../widgets/live_page.dart';
import '../widgets/master_screen.dart';

/// Pregled djelatnosti akademije: program (nivoi), tipovi termina i učitelji. Samo za čitanje.
class AcademyScreen extends StatelessWidget {
  const AcademyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return MasterScreen(
      section: AppSection.home,
      title: 'O akademiji',
      isDetails: true,
      child: LivePage<(List<Level>, List<AppointmentType>, List<Teacher>)>(
        load: () async {
          final levels = context.read<LevelProvider>().getAll();
          final types = context.read<AppointmentTypeProvider>().getAll();
          final teachers = context.read<TeacherProvider>().getAll();
          await Future.wait([levels, types, teachers]);
          return (await levels, await types, await teachers);
        },
        builder: (data) {
          final (levels, types, teachers) = data;
          return [
            const AppCard(
              title: 'Kako učimo',
              child: Text(
                'Svaki učenik ima svog učitelja i individualni plan. Naučeno snimate i predajete kroz aplikaciju, a učitelj '
                'označi greške i ocijeni predaju. Preslušavanja i ispiti se zakazuju u slobodnim terminima učitelja.',
              ),
            ),
            AppCard(
              title: 'Program',
              child: Column(
                children: [
                  for (final l in levels)
                    ListRow(leading: const IconBox(Icons.menu_book_outlined), title: l.name, subtitle: l.description),
                ],
              ),
            ),
            AppCard(
              title: 'Termini',
              child: Column(
                children: [
                  for (final t in types)
                    ListRow(leading: const IconBox(Icons.calendar_today_outlined), title: t.name, subtitle: '${t.defaultMinutes} min'),
                ],
              ),
            ),
            AppCard(
              title: 'Učitelji',
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final t in teachers) _teacher(t)]),
            ),
          ];
        },
      ),
    );
  }

  Widget _teacher(Teacher t) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            UserAvatar(userId: t.id, name: t.fullName, imagePath: t.imagePath, size: 48),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.fullName, style: const TextStyle(fontWeight: FontWeight.w600)),
                  if (t.qualification != null) Text(t.qualification!, style: const TextStyle(fontSize: 12.5, color: AppColors.primary)),
                  if (t.bio != null) Text(t.bio!, style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
                ],
              ),
            ),
          ],
        ),
      );
}
