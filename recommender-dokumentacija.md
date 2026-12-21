# Sistem preporuke: „Preporučeno za ponavljanje“

Irteqi preporučuje **koje ranije naučene dijelove Kur'ana učenik treba ponoviti** i za svaku preporuku **objašnjava zašto**.
Pristup je **ponderisano bodovanje prioriteta** (zbir tri faktora sa težinama) uz algoritam **razmaknutog ponavljanja SM-2**
za razmak do sljedećeg ponavljanja.

Preporuke vide učitelj (desktop: profil učenika i desni panel pri dodavanju zadatka, dugme „Dodaj u plan“) i učenik
(mobilna: početna stranica). Preporuka je informativna: ponavljanje se radi kroz zadatke koje zadaje učitelj.

Kod: `Irteqi.Services/Recommender/RecommendationService.cs` (bodovanje i objašnjenja), `Irteqi.Services/Recommender/Sm2.cs`
(razmak), `Irteqi.Services/MemorizedSegmentService.cs` (ažuriranje nakon ocjene). Endpointi: `GET /Recommendations?studentId=`
(učitelj) i `GET /Recommendations/my` (učenik).

## 1. Jedinica preporuke

Jedinica je **naučeni segment** (`MemorizedSegments`): sura + raspon ajeta koje je učenik naučio, sa SM-2 stanjem
(`EaseFactor`, `IntervalDays`, `LastRevisedAt`, `NextDueDate`).

Segmenti nastaju na dva načina:
- **pri odobrenju upisa**: gradivo koje je učenik prijavio u upitniku (`Source = SelfReported`, bez ponavljanja, `LastRevisedAt = null`);
- **pri odobrenom zadatku novog gradiva**: raspon zadatka se dodaje u naučeno (`Source = Task`). Ako se preklapa ili nastavlja
  na postojeći segment iste sure, segmenti se spajaju (npr. 1–5 i 6–10 → 1–10). Novi ili prošireni segment dobija
  `LastRevisedAt = sada` i razmak 1 dan (upravo je proučen učitelju, a novi dio treba učvrstiti).

## 2. Signali (svi se stvarno upisuju i svi ulaze u bodovanje)

| Signal | Izvor | Kada se upisuje |
|---|---|---|
| Dani od posljednjeg ponavljanja i preporučeni razmak | `MemorizedSegments.LastRevisedAt`, `IntervalDays` | učitelj ocijeni zadatak ponavljanja (SM-2) ili odobri novo gradivo |
| Broj grešaka u posljednje 3 predaje koje pokrivaju segment | `SubmissionMistakes` (+ `Reviews`, `Submissions`, `PlanTasks`) | učitelj označi grešku na riječi pri pregledu predaje |
| Posljednja ocjena učitelja za segment | `Reviews.Grade` | učitelj ocijeni predaju |

Predaja „pokriva“ segment ako je njen zadatak iz iste sure i raspon zadatka se preklapa sa rasponom segmenta.
Kod grešaka se broje samo greške na ajetima tog segmenta.

## 3. Bodovanje

Svaki faktor je broj od 0 do 1:

```
zakašnjenje = min( (danas − LastRevisedAt) / IntervalDays , 3 ) / 3      (nema ponavljanja → 1)
greške      = min( broj grešaka u posljednje 3 predaje / 5 , 1 )
slabaOcjena = (5 − posljednja ocjena) / 4                                   (nema ocjene → 0,5)

prioritet   = 0,45 · zakašnjenje + 0,35 · greške + 0,20 · slabaOcjena
```

- Zakašnjenje je 1 kada je od posljednjeg ponavljanja prošlo 3 ili više preporučenih razmaka.
- Pet i više grešaka u posljednje tri predaje daje faktor grešaka 1.
- Ocjena 5 daje 0, ocjena 1 daje 1.

Vraća se **najviše 5** segmenata sa **prioritetom ≥ 0,35**, sortirano od najvećeg prioriteta. Kod jednakog prioriteta prednost
ima ranije naučen segment. Segment koji je već u **otvorenom zadatku ponavljanja** (na čekanju, predan ili vraćen) se ne preporučuje.

## 4. Objašnjenje

Za svaki faktor čiji doprinos (težina · faktor) iznosi **najmanje 0,08** dodaje se jedna rečenica:

| Faktor | Rečenica |
|---|---|
| zakašnjenje | „Prošlo je 12 dana od posljednjeg ponavljanja (preporučeni razmak: 7 dana).“ ili, bez ponavljanja, „Još nema evidentiranih ponavljanja za ovaj dio.“ |
| greške | „4 greške u posljednje 3 predaje (najčešće: Hareket).“ |
| slaba ocjena | „Posljednja ocjena učitelja: 3/5.“ ili, bez ocjene, „Još nema ocjene učitelja za ovaj dio.“ |

## 5. SM-2: razmak do sljedećeg ponavljanja

Nakon što učitelj **ocijeni zadatak ponavljanja**, za segment iz zadatka (ili za sve segmente koje raspon zadatka pokriva)
primjenjuje se pojednostavljeni SM-2, gdje je `q` ocjena učitelja (1–5):

- ako je `q ≥ 3`: razmak ide **1 → 3 → zaokruženo(razmak · EF)** (prvo ponavljanje segmenta bez ranijeg ponavljanja daje 1 dan);
- ako je `q < 3`: razmak je **1** (ponoviti sutra);
- u oba slučaja: `EF = max(1,3; EF + 0,1 − (5 − q) · (0,08 + (5 − q) · 0,02))`, početni EF je 2,5;
- `NextDueDate = danas + razmak`; kod odobrenog zadatka i `LastRevisedAt = sada`.

Ako je zadatak **vraćen** sa ocjenom manjom od 3, razmak se vraća na 1 dan i EF se smanjuje, ali `LastRevisedAt` ostaje isti jer
ponavljanje još nije uspješno završeno. Zadatak vraćen sa ocjenom 3 ili više ne mijenja razmak dok ne bude odobren.

Primjer: EF 2,5 i ocjena 3 → EF = 2,5 + 0,1 − 2 · (0,08 + 0,04) = **2,36**. Sljedeća uspješna ponavljanja daju razmak 3,
pa 3 · 2,36 ≈ 7 dana, i tako dalje.

## 6. Cold start

Novi učenik ima samo samoprijavljeno gradivo, bez ponavljanja i bez ocjena. Tada je za svaki segment zakašnjenje 1 i slaba ocjena 0,5,
pa je prioritet 0,45 + 0,10 = **0,55**. Sistem preporučuje do 5 segmenata redoslijedom kojim su naučeni, uz objašnjenja
„Još nema evidentiranih ponavljanja za ovaj dio.“ i „Još nema ocjene učitelja za ovaj dio.“

Ako učenik nema nikakvo naučeno gradivo, umjesto liste se prikazuje poruka:
„Preporuke će se pojaviti nakon prvog odobrenog zadatka.“

## 7. Primjer

Učenik je u upitniku prijavio En-Nas 1–6. Učitelj je zadao ponavljanje En-Nasa, a učenik je predao snimak.
Učitelj je odobrio zadatak ocjenom 3 i označio 4 greške (3× Tedžvid, 1× Izostavljena riječ). Isti dan:

- zakašnjenje = 0 (ponovljeno danas) → 0,45 · 0 = 0
- greške = min(4 / 5, 1) = 0,8 → 0,35 · 0,8 = 0,28
- slaba ocjena = (5 − 3) / 4 = 0,5 → 0,20 · 0,5 = 0,10
- **prioritet = 0,38** (≥ 0,35, pa je segment preporučen)

Objašnjenje: „4 greške u posljednje 3 predaje (najčešće: Tedžvid).“ i „Posljednja ocjena učitelja: 3/5.“
SM-2: razmak 1 dan, EF 2,36, sljedeće ponavljanje sutra.

Ovaj primjer je i automatski test (`test_phase4.py`, provjere „SM-2“ i „ponovljeni segment sa greškama“).
