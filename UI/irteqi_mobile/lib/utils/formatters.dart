import 'package:intl/intl.dart';

/// Zapisi datuma, vremena i brojeva po bosanskom formatu (dd.MM.yyyy., decimalni zarez).
class Fmt {
  static final _date = DateFormat('dd.MM.yyyy.');
  static final _shortDate = DateFormat('dd.MM.');
  static final _time = DateFormat('HH:mm');
  static final _number = NumberFormat('#,##0', 'bs');

  static const _days = ['ponedjeljak', 'utorak', 'srijeda', 'četvrtak', 'petak', 'subota', 'nedjelja'];
  static const _months = [
    'januar', 'februar', 'mart', 'april', 'maj', 'juni', 'juli', 'august', 'septembar', 'oktobar', 'novembar', 'decembar', //
  ];

  static String date(DateTime? value) => value == null ? '—' : _date.format(value);

  static String shortDate(DateTime value) => _shortDate.format(value);

  static String time(DateTime value) => _time.format(value);

  static String dateTime(DateTime? value) => value == null ? '—' : '${_date.format(value)} u ${_time.format(value)}';

  /// Datum za API (DateOnly), npr. 2026-10-17.
  static String apiDate(DateTime value) => DateFormat('yyyy-MM-dd').format(value);

  static String dayName(DateTime value) => _days[value.weekday - 1];

  /// Prva tri slova dana: „pon“, „uto“, „sri“.
  static String shortDay(DateTime value) => dayName(value).substring(0, 3);

  /// „Petak, 17. oktobar“
  static String dayAndMonth(DateTime value) => '${capitalize(dayName(value))}, ${value.day}. ${_months[value.month - 1]}';

  static String capitalize(String text) => text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);

  /// 83 sekunde → „01:23“.
  static String duration(int seconds) =>
      '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';

  static String decimal(num? value, {int digits = 1}) =>
      value == null ? '—' : value.toStringAsFixed(digits).replaceAll('.', ',');

  /// Cijeli broj sa tačkom za hiljade: 1312 → „1.312“.
  static String number(int value) => _number.format(value);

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

  static String ayahRange(int from, int to) => from == to ? '$from' : '$from–$to';
}
