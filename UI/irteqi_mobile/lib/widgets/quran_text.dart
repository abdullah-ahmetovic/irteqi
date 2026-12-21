import 'package:material_ui/material_ui.dart';

import '../models/reference.dart';
import '../models/submission.dart';
import '../utils/app_theme.dart';

TextStyle quranStyle(double size) =>
    TextStyle(fontFamily: AppTheme.arabicFontFamily, fontSize: size, height: 1.75, color: AppColors.text);

/// Broj ajeta u ukrasnim zagradama, arapskim ciframa: ﴿٢﴾
String ayahMark(int number) =>
    '﴿${number.toString().split('').map((d) => String.fromCharCode(0x0660 + int.parse(d))).join()}﴾';

/// Kur'anski tekst u okviru koji uvijek prikazuje cijele redove: duži tekst se pomjera red po red,
/// pa nijedan red nije presječen na pola.
class QuranTextBox extends StatefulWidget {
  const QuranTextBox({super.key, required this.ayahs, required this.maxLines, this.fontSize = 28, this.mistakes = const []});

  final List<Ayah> ayahs;
  final int maxLines;
  final double fontSize;
  final List<Mistake> mistakes;

  @override
  State<QuranTextBox> createState() => _QuranTextBoxState();
}

class _QuranTextBoxState extends State<QuranTextBox> {
  final _scroll = ScrollController();
  bool _isLonger = false;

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
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: widget.maxLines * QuranWords.lineHeight(widget.fontSize)),
            child: NotificationListener<ScrollMetricsNotification>(
              onNotification: (n) {
                final isLonger = n.metrics.maxScrollExtent > 0;
                if (isLonger != _isLonger) setState(() => _isLonger = isLonger);
                return false;
              },
              child: Scrollbar(
                controller: _scroll,
                thumbVisibility: true,
                child: SingleChildScrollView(
                  controller: _scroll,
                  physics: _WholeLinePhysics(QuranWords.lineHeight(widget.fontSize)),
                  padding: const EdgeInsets.only(right: 8),
                  child: QuranWords(ayahs: widget.ayahs, fontSize: widget.fontSize, mistakes: widget.mistakes),
                ),
              ),
            ),
          ),
          if (_isLonger)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text('Prevucite za cijeli tekst.',
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: AppColors.faint)),
            ),
        ],
      );
}

/// Pomjeranje se uvijek zaustavlja na početku reda.
class _WholeLinePhysics extends ScrollPhysics {
  const _WholeLinePhysics(this.lineHeight, {super.parent});
  final double lineHeight;

  @override
  _WholeLinePhysics applyTo(ScrollPhysics? ancestor) => _WholeLinePhysics(lineHeight, parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(ScrollMetrics position, double velocity) {
    final tolerance = toleranceFor(position);
    final line = (position.pixels / lineHeight).round();
    final target = (line * lineHeight).clamp(position.minScrollExtent, position.maxScrollExtent);
    if ((target - position.pixels).abs() < tolerance.distance) return null;
    return ScrollSpringSimulation(spring, position.pixels, target, velocity, tolerance: tolerance);
  }
}

/// Kur'anski tekst po riječima (zdesna nalijevo). Riječi sa greškom su obojene bojom tipa greške;
/// dodir na takvu riječ pokazuje koja je greška.
class QuranWords extends StatelessWidget {
  const QuranWords({super.key, required this.ayahs, required this.fontSize, this.mistakes = const []});

  /// Svi redovi su iste visine (riječi, oznake ajeta i Bismilla).
  static double lineHeight(double fontSize) => (fontSize * 2.12).roundToDouble();

  final List<Ayah> ayahs;
  final double fontSize;
  final List<Mistake> mistakes;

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
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Text(ayahMark(ayah.number), style: quranStyle(fontSize * 0.82).copyWith(color: AppColors.accent)),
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
    final word = Container(
      height: lineHeight(fontSize) - 2,
      margin: const EdgeInsets.symmetric(vertical: 1),
      // Znakovi iznad slova trebaju više mjesta nego oni ispod, pa je tekst malo spušten.
      padding: EdgeInsets.fromLTRB(4, fontSize * 0.2, 4, 0),
      decoration: BoxDecoration(
        color: color?.withValues(alpha: 0.14),
        border: Border(bottom: BorderSide(width: 3, color: color ?? Colors.transparent)),
      ),
      child: Text(ayah.words[index], textDirection: TextDirection.rtl, style: quranStyle(fontSize)),
    );
    if (marked.isEmpty) return word;
    return Tooltip(
      triggerMode: TooltipTriggerMode.tap,
      showDuration: const Duration(seconds: 4),
      message: marked.map((m) => m.comment == null ? m.typeName : '${m.typeName}: ${m.comment}').join('\n'),
      child: word,
    );
  }
}
