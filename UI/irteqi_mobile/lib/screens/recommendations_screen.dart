import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/recommendation.dart';
import '../models/reference.dart';
import '../providers/notification_provider.dart';
import '../providers/process_providers.dart';
import '../providers/reference_providers.dart';
import '../utils/navigation.dart';
import '../widgets/common.dart';
import '../widgets/live_page.dart';
import '../widgets/master_screen.dart';
import '../widgets/recommendation_card.dart';

/// Svi prijedlozi za ponavljanje, od najhitnijeg. Samo su informacija: ponavljanje zadaje učitelj.
class RecommendationsScreen extends StatelessWidget {
  const RecommendationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return MasterScreen(
      section: AppSection.home,
      title: 'Preporučeno za ponavljanje',
      isDetails: true,
      child: LivePage<(Recommendations, List<Surah>)>(
        load: () async {
          final recommendations = context.read<ProgressProvider>().getRecommendations();
          final surahs = context.read<SurahProvider>().getCached();
          await Future.wait([recommendations, surahs]);
          return (await recommendations, await surahs);
        },
        refreshOn: [context.read<NotificationProvider>()],
        builder: (data) {
          final (recommendations, surahs) = data;
          if (recommendations.items.isEmpty) {
            return [EmptyState(recommendations.message ?? 'Trenutno nema gradiva koje treba ponoviti.', icon: Icons.repeat)];
          }
          return [
            const InfoBox('Ovo gradivo je dobro ponoviti sami. Predaje se samo ono što vam učitelj zada u planu.'),
            const SizedBox(height: 14),
            for (final r in recommendations.items) RecommendationCard(r, surahs),
          ];
        },
      ),
    );
  }
}
