# Irteqi — desktop aplikacija

Flutter (Windows) aplikacija za učitelje i administratore akademije.

```
flutter pub get
flutter run -d windows --dart-define=API_BASE_URL=http://localhost:5000
```

Ako se `API_BASE_URL` ne navede, koristi se `http://localhost:5000`.

- `lib/models` — modeli odgovora API-ja
- `lib/providers` — po jedan provider za svaki kontroler (naslijeđeno iz `BaseProvider`)
- `lib/screens` — ekrani
- `lib/widgets` — zajedničke komponente (tabela sa stranicama, dijalozi, polja forme)
- `lib/utils` — tema, formatiranje, validacija, navigacija
