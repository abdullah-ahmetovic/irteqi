import 'package:material_ui/material_ui.dart';

import '../models/reference.dart';
import '../models/submission.dart';
import '../utils/app_theme.dart';

const quranStyle = TextStyle(fontFamily: AppTheme.arabicFontFamily, fontSize: 34, height: 1.75, color: AppColors.text);

/// Broj ajeta u ukrasnim zagradama, arapskim ciframa: ﴿٢﴾
String ayahMark(int number) =>
    '﴿${number.toString().split('').map((d) => String.fromCharCode(0x0660 + int.parse(d))).join()}﴾';

/// Kur'anski tekst u okviru koji uvijek prikazuje cijele redove: duži tekst se pomjera red po red,
/// pa nijedan red nije presječen na pola.
class QuranTextBox extends StatefulWidget {
  const QuranTextBox({super.key, required this.ayahs, required this.maxLines, this.mistakes = const [], this.onWordTap});

  final List<Ayah> ayahs;
  final int maxLines;
  final List<Mistake> mistakes;
  final void Function(Ayah ayah, int wordIndex)? onWordTap;

  @override
  State<QuranTextBox> createState() => _QuranTextBoxState();
}

class _QuranTextBoxState extends State<QuranTextBox> {
  final _scroll = ScrollController();

  @override
  void didUpdateWidget(QuranTextBox old) {
    super.didUpdateWidget(old);
    // Novi raspon ajeta se prikazuje od početka.
    if (old.ayahs.firstOrNull?.id != widget.ayahs.firstOrNull?.id && _scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: widget.maxLines * QuranWords.lineHeight),
        child: Scrollbar(
          controller: _scroll,
          thumbVisibility: true,
          child: SingleChildScrollView(
            controller: _scroll,
            physics: const _WholeLinePhysics(),
            padding: const EdgeInsets.only(right: 14),
            child: QuranWords(ayahs: widget.ayahs, mistakes: widget.mistakes, onWordTap: widget.onWordTap),
          ),
        ),
      );
}

/// Pomjeranje se uvijek zaustavlja na početku reda.
class _WholeLinePhysics extends ScrollPhysics {
  const _WholeLinePhysics({super.parent});

  @override
  _WholeLinePhysics applyTo(ScrollPhysics? ancestor) => _WholeLinePhysics(parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(ScrollMetrics position, double velocity) {
    final tolerance = toleranceFor(position);
    final line = (position.pixels / QuranWords.lineHeight).round();
    final target = (line * QuranWords.lineHeight).clamp(position.minScrollExtent, position.maxScrollExtent);
    if ((target - position.pixels).abs() < tolerance.distance) return null;
    return ScrollSpringSimulation(spring, position.pixels, target, velocity, tolerance: tolerance);
  }
}

/// Kur'anski tekst po riječima (zdesna nalijevo). Klik na riječ poziva [onWordTap];
/// riječi sa greškom su obojene bojom tipa greške.
class QuranWords extends StatelessWidget {
  const QuranWords({super.key, required this.ayahs, this.mistakes = const [], this.onWordTap});

  /// Svi redovi su iste visine (riječi, oznake ajeta i Bismilla).
  static const lineHeight = 72.0;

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
            children: [
              for (final ayah in ayahs) ...[
                for (var i = ayah.basmalaLength; i < ayah.words.length - 1; i++) _word(ayah, i),
                // Oznaka ajeta ostaje uz posljednju riječ, da ne prelazi sama u novi red.
                Row(mainAxisSize: MainAxisSize.min, children: [
                  _word(ayah, ayah.words.length - 1),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(ayahMark(ayah.number), style: quranStyle.copyWith(color: AppColors.accent, fontSize: 28)),
                  ),
                ]),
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
    final word = Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Material(
        color: color?.withValues(alpha: 0.14) ?? Colors.transparent,
        borderRadius: BorderRadius.circular(5),
        child: InkWell(
          borderRadius: BorderRadius.circular(5),
          onTap: onWordTap == null ? null : () => onWordTap!(ayah, index),
          child: Container(
            height: lineHeight - 2,
            // Znakovi iznad slova trebaju više mjesta nego oni ispod, pa je tekst malo spušten.
            padding: const EdgeInsets.fromLTRB(6, 7, 6, 0),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(width: 3, color: color ?? Colors.transparent))),
            child: Text(ayah.words[index], textDirection: TextDirection.rtl, style: quranStyle),
          ),
        ),
      ),
    );
    if (marked.isEmpty) return word;
    return Tooltip(message: marked.map((m) => m.comment == null ? m.typeName : '${m.typeName}: ${m.comment}').join('\n'), child: word);
  }
}
