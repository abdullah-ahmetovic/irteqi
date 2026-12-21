/// Podešavanja aplikacije. Adresa API-ja se može promijeniti bez izmjene koda:
/// flutter run -d windows --dart-define=API_BASE_URL=http://192.168.1.10:5000
class Config {
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://localhost:5000');

  static const academyName = 'Akademija hifza · Mostar';
}
