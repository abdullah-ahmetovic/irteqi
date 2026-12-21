# Irteqi

Sistem za planiranje i praćenje hifza (učenja Kur'ana napamet): administrator vodi akademiju, učitelj zadaje
i pregleda gradivo, a učenik snima učenje, dobija ocjenu i preporuke šta da ponovi.

Seminarski rad iz predmeta **Razvoj softvera II**, FIT Mostar — Abdullah Ahmetović, IB220284.

| Dio | Tehnologija | Folder |
|---|---|---|
| API | ASP.NET Core (.NET 10), EF Core, SignalR, QuestPDF | `Irteqi.API`, `Irteqi.Services`, `Irteqi.Model` |
| Pomoćni servis (e-mail) | .NET Worker, RabbitMQ, MailKit | `Irteqi.Worker` |
| Desktop aplikacija (administrator, učitelj) | Flutter, Windows | `UI/irteqi_desktop` |
| Mobilna aplikacija (učenik) | Flutter, Android | `UI/irteqi_mobile` |
| Baza | SQL Server 2022, baza `220284` | kontejner `irteqi-sql` |

Sistem preporuke je opisan u [recommender-dokumentacija.md](recommender-dokumentacija.md).

## 1. Pokretanje servera

Potreban je **Docker Desktop**.

1. Raspakovati `.env-tajne.zip` u ovaj folder, tako da fajl `.env` stoji pored `docker-compose.yml`.
2. U ovom folderu pokrenuti:

```
docker compose up -d --build
```

Baza se kreira i puni testnim podacima pri prvom pokretanju, pa API bude spreman za jednu do dvije minute.

| Servis | Adresa |
|---|---|
| API (Swagger) | http://localhost:5000/swagger |
| Poslani e-mailovi (smtp4dev) | http://localhost:5080 |
| RabbitMQ | http://localhost:15672 (korisnik i lozinka su u `.env`) |

## 2. Pokretanje aplikacija

Gotove verzije su u GitHub release-u (`fit-build-….zip`):

- **Desktop:** `Release/irteqi_desktop.exe` (cijeli folder `Release` mora ostati zajedno).
- **Mobilna:** `app-release.apk` se prevuče na pokrenut Android emulator (Android 7.0 ili noviji).

Pokretanje iz koda (Flutter 3.50.3):

```
cd UI/irteqi_desktop
flutter run -d windows
```

```
cd UI/irteqi_mobile
flutter run
```

Desktop koristi API na `http://localhost:5000`, a mobilna na `http://10.0.2.2:5000` (računar viđen iz emulatora).
Druga adresa se zadaje pri pokretanju, npr. `flutter run --dart-define=API_BASE_URL=http://192.168.1.10:5000`.

## 3. Testni nalozi

Lozinka za sve naloge je `test`.

| Korisničko ime | Uloga | Aplikacija |
|---|---|---|
| `desktop` | administrator | desktop |
| `ucitelj` | učitelj | desktop |
| `mobile` | učenik | mobilna |

Novi učenik se registruje u mobilnoj aplikaciji, a zatim administrator odobrava njegov zahtjev za upis.

## 4. Kako provjeriti cijeli tok

1. **Mobilna:** *Napravi novi nalog* → popuniti zahtjev za upis.
2. **Desktop, `desktop`:** *Zahtjevi za upis* → odobriti i dodijeliti učitelja. Učenik dobija notifikaciju i e-mail.
3. **Desktop, dodijeljeni učitelj:** napraviti plan i dodati zadatak.
4. **Mobilna:** otvoriti zadatak, snimiti učenje, preslušati i predati.
5. **Desktop, učitelj:** *Predaje na čekanju* → preslušati snimak, označiti greške na riječima, ocijeniti i odobriti ili vratiti.
6. **Mobilna:** rezultat sa označenim greškama, napredak i nove preporuke za ponavljanje.

Tabele `RevokedTokens` (odjavljeni tokeni) i `PasswordResetTokens` (kodovi za novu lozinku) su pomoćne, sigurnosne tabele.

Slika profila, audio snimci i kur'anski tekst dolaze sa API-ja i dostupni su samo prijavljenim korisnicima.

## Izvor kur'anskog teksta

Tanzil Quran Text (Uthmani, v1.1), Copyright (C) 2007–2026 Tanzil Project, licenca Creative Commons Attribution 3.0 — https://tanzil.net
Tekst je korišten bez izmjena.

Fontovi Inter i Amiri: SIL Open Font License 1.1 (tekst licence je u `assets/fonts`).
