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
- **pri odobrenom zadatku novog gradiva**: raspon zadatka postaje novi segment (`Source = Task`) sa `LastRevisedAt = sada` i
  razmakom 1 dan (upravo je proučen učitelju, a novi dio treba učvrstiti).

Susjedni segmenti iste sure se **ne spajaju** (npr. 1–5 i 6–10 ostaju dva segmenta): kad učenik nauči ajete 6–10, ajeti 1–5 taj dan
nisu ponovljeni, pa zadržavaju svoj datum. Segment se može i **podijeliti** kad se ponovi samo njegov dio (poglavlje 5).

Učitelj može ispraviti ili ukloniti samoprijavljeni segment svog učenika. Ako ispravkom raspon obuhvati ajete kojih prije nije bilo,
segment se vraća na početno stanje (bez ponavljanja, razmak 1, EF 2,5), jer za te ajete nema evidentiranog ponavljanja.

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

Kandidat za preporuku je segment koji ispunjava **bar jedan** uslov:
- **došao je dan za ponavljanje**: `NextDueDate ≤ danas` (po SM-2), bez obzira na prioritet;
- **prioritet ≥ 0,35**, i kad dan za ponavljanje još nije došao (npr. mnogo grešaka u zadnjim predajama).

Bez prvog uslova bi dobro naučeno gradivo kasnilo: segment sa razmakom 7 dana, bez grešaka i sa ocjenom 5, na dan ponavljanja ima
prioritet samo 0,45 · 1/3 = 0,15, pa bi se preporučio tek poslije 17 dana.

Vraća se **najviše 5** kandidata, od najvećeg prioriteta, a kod jednakog prioriteta prednost ima ranije naučen segment. Segment koji
je već u **otvorenom zadatku ponavljanja** (na čekanju, predan ili vraćen) se ne preporučuje.

## 4. Objašnjenje

Za svaki faktor čiji doprinos (težina · faktor) iznosi **najmanje 0,08** dodaje se jedna rečenica:

| Faktor | Rečenica |
|---|---|
| zakašnjenje | „Prošlo je 12 dana od posljednjeg ponavljanja (preporučeni razmak: 7 dana).“ ili, bez ponavljanja, „Još nema evidentiranih ponavljanja za ovaj dio.“ |
| greške | „4 greške u posljednje 3 predaje (najčešće: hareket).“ |
| slaba ocjena | „Posljednja ocjena učitelja: 3/5.“ ili, bez ocjene, „Još nema ocjene učitelja za ovaj dio.“ |

## 5. SM-2: razmak do sljedećeg ponavljanja

Nakon što učitelj **ocijeni zadatak ponavljanja**, za ponovljene ajete se primjenjuje pojednostavljeni SM-2, gdje je `q` ocjena
učitelja (1–5). Granica uspješnog ponavljanja je `q ≥ 3` i ista je kao **najmanja ocjena za odobravanje zadatka**
(`Sm2.PassingGrade`), pa odobren zadatak uvijek znači uspješno ponavljanje.

- **odobren** (`q ≥ 3`): razmak ide **1 → 3 → zaokruženo(razmak · EF)** (prvo ponavljanje segmenta bez ranijeg ponavljanja daje
  1 dan), a `LastRevisedAt = sada`;
- **vraćen uz `q < 3`**: razmak je **1** (ponoviti sutra), a `LastRevisedAt` ostaje isti jer ponavljanje još nije uspješno završeno;
- **vraćen uz `q ≥ 3`**: ništa se ne mijenja dok zadatak ne bude odobren;
- u prva dva slučaja: `EF = max(1,3; EF + 0,1 − (5 − q) · (0,08 + (5 − q) · 0,02))`, početni EF je 2,5, i `NextDueDate = danas + razmak`.

### Ponavljanje dijela segmenta

Novi datum dobijaju **samo ajeti iz zadatka**. Ako zadatak pokriva samo dio segmenta, segment se dijeli:
- ponovljeni dio dobija novi razmak i datum;
- ostatak (prije i poslije ponovljenog dijela) postaje poseban segment sa **nepromijenjenim** EF, razmakom i datumima.

Primjer: naučeno je El-Bekare 1–100, sljedeće ponavljanje 10.1. Zadatak ponavljanja 1–20 je odobren 8.1. Poslije toga postoje segmenti
1–20 (ponovljen 8.1., novi razmak) i 21–100 (i dalje se ponavlja 10.1.). Bez podjele bi 80 neponovljenih ajeta dobilo datum kao da su ponovljeni.

Ako zadatak obuhvata više segmenata, svaki se ažurira po svom razmaku.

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

Objašnjenje: „4 greške u posljednjoj predaji (najčešće: tedžvid).“ i „Posljednja ocjena učitelja: 3/5.“
SM-2: razmak 1 dan, EF 2,36, sljedeće ponavljanje sutra.
