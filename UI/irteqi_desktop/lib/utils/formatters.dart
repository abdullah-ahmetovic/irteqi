import 'package:intl/intl.dart';

/// Zapisi datuma, vremena i brojeva po bosanskom formatu (dd.MM.yyyy., decimalni zarez).
class Fmt {
  static final _date = DateFormat('dd.MM.yyyy.');
  static final _shortDate = DateFormat('dd.MM.');
  static final _time = DateFormat('HH:mm');

  static const _days = ['ponedjeljak', 'utorak', 'srijeda', 'četvrtak', 'petak', 'subota', 'nedjelja'];

  static String date(DateTime? value) => value == null ? '—' : _date.format(value);

  static String shortDate(DateTime value) => _shortDate.format(value);

  static String time(DateTime value) => _time.format(value);

  static String dateTime(DateTime? value) => value == null ? '—' : '${_date.format(value)} u ${_time.format(value)}';

  /// Datum za API (DateOnly), npr. 2026-10-17.
  static String apiDate(DateTime value) => DateFormat('yyyy-MM-dd').format(value);

  static String? apiDateOrNull(DateTime? value) => value == null ? null : apiDate(value);

  static String dayName(DateTime value) => _days[value.weekday - 1];

  static String capitalize(String text) => text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);

  /// 83 sekunde → „01:23“.
  static String duration(int seconds) =>
      '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';

  static String decimal(num? value, {int digits = 1}) =>
      value == null ? '—' : value.toStringAsFixed(digits).replaceAll('.', ',');

  static String percent(num value) => '${value.toStringAsFixed(value < 10 && value > 0 ? 1 : 0).replaceAll('.', ',')}%';

  /// Broj dana između datuma (bez vremena): danas = 0, jučer = -1.
  static int daysFromToday(DateTime value) {
    final now = DateTime.now();
    return DateTime.utc(value.year, value.month, value.day).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
  }

  static String relativeDay(DateTime? value) {
    if (value == null) return '—';
    final days = daysFromToday(value);
    return switch (days) {
      0 => 'danas',
      -1 => 'jučer',
      1 => 'sutra',
      < 0 => 'prije ${-days} dana',
      _ => 'za $days dana',
    };
  }

  /// Oblik imenice uz broj: 1 zadatak, 2 zadatka, 5 zadataka (21 zadatak, 12 zadataka).
  static String plural(int count, String one, String few, String many) {
    final last = count % 10, lastTwo = count % 100;
    if (last == 1 && lastTwo != 11) return one;
    if (last >= 2 && last <= 4 && (lastTwo < 12 || lastTwo > 14)) return few;
    return many;
  }

  /// „14 godina“ na osnovu datuma rođenja.
  static String age(DateTime birth) {
    final now = DateTime.now();
    final hadBirthday = now.month > birth.month || (now.month == birth.month && now.day >= birth.day);
    final years = now.year - birth.year - (hadBirthday ? 0 : 1);
    return '$years ${plural(years, 'godina', 'godine', 'godina')}';
  }

  /// Tekst bez kvačica i razmaka, za naziv datoteke: „Ajla Husić“ → „AjlaHusic“.
  static String fileName(String text) {
    const letters = {'č': 'c', 'ć': 'c', 'š': 's', 'ž': 'z', 'đ': 'dj', 'Č': 'C', 'Ć': 'C', 'Š': 'S', 'Ž': 'Z', 'Đ': 'Dj', ' ': ''};
    return text.split('').map((c) => letters[c] ?? c).join();
  }

  static String ayahRange(int from, int to) => from == to ? '$from' : '$from–$to';
}
