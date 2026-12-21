/// Podešavanja aplikacije. Adresa 10.0.2.2 je računar na kojem radi emulator; za pravi telefon:
/// flutter run --dart-define=API_BASE_URL=http://192.168.1.10:5000
class Config {
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://10.0.2.2:5000');

  static const academyName = 'Akademija hifza · Mostar';
}
