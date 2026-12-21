import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/news.dart';
import '../providers/notification_provider.dart';
import '../providers/process_providers.dart';
import '../utils/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/navigation.dart';
import '../widgets/common.dart';
import '../widgets/live_page.dart';
import '../widgets/master_screen.dart';

/// Sve obavijesti akademije; dodir otvara cijeli tekst.
class NewsScreen extends StatelessWidget {
  const NewsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return MasterScreen(
      section: AppSection.home,
      title: 'Obavijesti',
      isDetails: true,
      child: PagedList<News>(
        load: (page) => context.read<NewsProvider>().get(page: page),
        refreshOn: [context.read<NotificationProvider>()],
        emptyText: 'Trenutno nema obavijesti.',
        itemBuilder: (n) => AppCard(child: NewsRow(n)),
      ),
    );
  }
}

/// Slika, naslov i datum obavijesti (početna i lista obavijesti).
class NewsRow extends StatelessWidget {
  const NewsRow(this.news, {super.key});
  final News news;

  @override
  Widget build(BuildContext context) => ListRow(
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(9),
          child: SizedBox(width: 64, height: 48, child: NewsImage(news)),
        ),
        title: news.title,
        subtitle: Fmt.date(news.publishedAt),
        trailing: const [Icon(Icons.chevron_right, color: AppColors.faint)],
        onTap: () => openDetails<void>(context, NewsDetailsScreen(newsId: news.id)),
      );
}

class NewsImage extends StatelessWidget {
  const NewsImage(this.news, {super.key});
  final News news;

  @override
  Widget build(BuildContext context) => ApiImage(
        'News/${news.id}/image',
        version: '${news.publishedAt.millisecondsSinceEpoch}',
        fallback: const ColoredBox(color: AppColors.primary50, child: Icon(Icons.campaign_outlined, color: AppColors.primary)),
      );
}

class NewsDetailsScreen extends StatelessWidget {
  const NewsDetailsScreen({super.key, required this.newsId});
  final int newsId;

  @override
  Widget build(BuildContext context) {
    return MasterScreen(
      section: AppSection.home,
      title: 'Obavijest',
      isDetails: true,
      child: LivePage<News>(
        load: () => context.read<NewsProvider>().getById(newsId),
        builder: (n) => [
          ClipRRect(borderRadius: BorderRadius.circular(14), child: AspectRatio(aspectRatio: 16 / 9, child: NewsImage(n))),
          const SizedBox(height: 14),
          Text(n.title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          Text('${Fmt.date(n.publishedAt)} · ${n.authorName}', style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
          const SizedBox(height: 12),
          Text(n.content, style: const TextStyle(fontSize: 14.5, height: 1.5)),
        ],
      ),
    );
  }
}
