import 'package:material_ui/material_ui.dart';

import '../models/recommendation.dart';
import '../models/reference.dart';
import '../utils/app_theme.dart';
import '../utils/formatters.dart';
import 'common.dart';

/// Prijedlog za ponavljanje sa objašnjenjem zašto je predložen.
class RecommendationCard extends StatelessWidget {
  const RecommendationCard(this.item, this.surahs, {super.key});
  final Recommendation item;
  final List<Surah> surahs;

  @override
  Widget build(BuildContext context) {
    final arabicName = surahs.where((s) => s.id == item.surahId).firstOrNull?.nameArabic;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('${item.surahName} ${Fmt.ayahRange(item.ayahFrom, item.ayahTo)}',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              ),
              if (arabicName != null)
                Text(arabicName,
                    textDirection: TextDirection.rtl,
                    style: const TextStyle(fontFamily: AppTheme.arabicFontFamily, fontSize: 20, height: 1.5, color: AppColors.accent)),
            ],
          ),
          const Text('Zašto vam ovo preporučujemo:', style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [for (final e in item.explanations) ReasonChip(e)]),
        ],
      ),
    );
  }
}
