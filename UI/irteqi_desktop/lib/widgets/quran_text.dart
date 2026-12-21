import 'package:material_ui/material_ui.dart';

import '../models/reference.dart';
import '../models/submission.dart';
import '../utils/app_theme.dart';

const quranStyle = TextStyle(fontFamily: AppTheme.arabicFontFamily, fontSize: 30, height: 1.7, color: AppColors.text);

/// Broj ajeta u ukrasnim zagradama, arapskim ciframa: ﴿٢﴾
String ayahMark(int number) =>
    '﴿${number.toString().split('').map((d) => String.fromCharCode(0x0660 + int.parse(d))).join()}﴾';

/// Kur'anski tekst po riječima (zdesna nalijevo). Klik na riječ poziva [onWordTap];
/// riječi sa greškom su obojene bojom tipa greške.
class QuranWords extends StatelessWidget {
  const QuranWords({super.key, required this.ayahs, this.mistakes = const [], this.onWordTap});

  final List<Ayah> ayahs;
  final List<Mistake> mistakes;
  final void Function(Ayah ayah, int wordIndex)? onWordTap;

  @override
  Widget build(BuildContext context) {
    final first = ayahs.firstOrNull;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (first != null && first.basmalaLength > 0)
            Wrap(alignment: WrapAlignment.center, spacing: 4, children: [for (var i = 0; i < first.basmalaLength; i++) _word(first, i)]),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              for (final ayah in ayahs) ...[
                for (var i = ayah.basmalaLength; i < ayah.words.length; i++) _word(ayah, i),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(ayahMark(ayah.number), style: quranStyle.copyWith(color: AppColors.accent, fontSize: 26)),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _word(Ayah ayah, int index) {
    final marked = mistakes.where((m) => m.ayahId == ayah.id && m.wordIndex == index).toList();
    final color = marked.firstOrNull?.color;
    final word = Material(
      color: color?.withValues(alpha: 0.14) ?? Colors.transparent,
      borderRadius: BorderRadius.circular(5),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onWordTap == null ? null : () => onWordTap!(ayah, index),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(width: 3, color: color ?? Colors.transparent))),
          child: Text(ayah.words[index], textDirection: TextDirection.rtl, style: quranStyle),
        ),
      ),
    );
    if (marked.isEmpty) return word;
    return Tooltip(message: marked.map((m) => m.comment == null ? m.typeName : '${m.typeName}: ${m.comment}').join('\n'), child: word);
  }
}
