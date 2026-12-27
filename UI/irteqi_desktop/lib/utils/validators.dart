import '../models/reference.dart';
import 'formatters.dart';

/// Validacija na klijentu — ista pravila kao na API-ju. Poruka se prikazuje ispod polja.
class Validators {
  /// Broj ajeta u odabranoj suri; kraj raspona ([from] je početak) ne može biti prije početka.
  static String? ayah(String? value, Surah? surah, {int? from}) {
    final number = int.tryParse(value?.trim() ?? '');
    if (surah == null) return number == null ? 'Unesite broj ajeta.' : null;
    if (number == null || number < 1 || number > surah.ayahCount) {
      return 'Sura ${surah.nameBosnian} ima ${surah.ayahCount} ${Fmt.plural(surah.ayahCount, 'ajet', 'ajeta', 'ajeta')}. '
          'Unesite broj od 1 do ${surah.ayahCount}.';
    }
    return from != null && number < from ? 'Mora biti veći ili jednak početnom ajetu.' : null;
  }

  static final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$');
  static final _phone = RegExp(r'^(\+387|00387|0)6\d{7,8}$');
  static final _username = RegExp(r'^[a-zA-Z0-9._]{3,50}$');

  static String? required(String? value, String message) => value == null || value.trim().isEmpty ? message : null;

  static String? length(String? value, String field, {int min = 0, int max = 500, bool required = true}) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return required ? '$field je obavezno polje.' : null;
    if (text.length < min) return '$field: najmanje $min znakova.';
    if (text.length > max) return '$field: najviše $max znakova.';
    return null;
  }

  static String? email(String? value) {
    if (value == null || value.trim().isEmpty) return 'E-mail je obavezan.';
    return _email.hasMatch(value.trim()) ? null : 'Unesite e-mail u formatu ime@domena.ba';
  }

  /// Razmaci nisu bitni; API broj uvijek sačuva kao „+387 6X XXX XXX“.
  static String? phone(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    return _phone.hasMatch(value.replaceAll(RegExp(r'[\s/-]'), ''))
        ? null
        : 'Unesite ispravan broj, npr. 061 222 333.';
  }

  static String? username(String? value) {
    if (value == null || value.trim().isEmpty) return 'Korisničko ime je obavezno.';
    return _username.hasMatch(value.trim()) ? null : '3–50 znakova: slova, brojevi, tačka i donja crta.';
  }

  static String? password(String? value) {
    if (value == null || value.isEmpty) return 'Lozinka je obavezna.';
    return value.length < 8 || value.length > 100 ? 'Lozinka mora imati od 8 do 100 znakova.' : null;
  }

  static String? passwordConfirm(String? value, String password) {
    if (value == null || value.isEmpty) return 'Potvrda lozinke je obavezna.';
    return value == password ? null : 'Lozinke se ne podudaraju.';
  }

  static String? intRange(String? value, int min, int max, String message) {
    final number = int.tryParse(value?.trim() ?? '');
    return number == null || number < min || number > max ? message : null;
  }
}
