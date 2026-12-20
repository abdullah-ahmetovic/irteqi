using System.Text.Json;
using Microsoft.EntityFrameworkCore;

namespace Irteqi.Services.Database.Seed;

/// <summary>
/// Upisuje 114 sura i 6236 ajeta (Tanzil Uthmani tekst) iz ugrađenog quran.json fajla, ako ih u bazi još nema.
/// Tekst se ne mijenja i ne uređuje kroz aplikaciju.
/// </summary>
public static class QuranSeeder
{
    public static async Task SeedAsync(IrteqiDbContext db, CancellationToken ct = default)
    {
        if (await db.Surahs.AnyAsync(ct))
            return;

        await using var stream = typeof(QuranSeeder).Assembly
            .GetManifestResourceStream("Irteqi.Services.Database.Seed.quran.json")
            ?? throw new InvalidOperationException("Nedostaje ugrađeni fajl quran.json.");
        using var json = await JsonDocument.ParseAsync(stream, cancellationToken: ct);

        foreach (var s in json.RootElement.GetProperty("surahs").EnumerateArray())
        {
            db.Surahs.Add(new Surah
            {
                Id = s.GetProperty("Id").GetInt32(),
                NameArabic = s.GetProperty("NameArabic").GetString()!,
                NameBosnian = s.GetProperty("NameBosnian").GetString()!,
                Meaning = s.GetProperty("Meaning").GetString()!,
                AyahCount = s.GetProperty("AyahCount").GetInt32(),
                RevelationType = s.GetProperty("RevelationType").GetString()!,
            });
        }

        // Svaki ajet je niz: [sura, broj ajeta u suri, džuz, stranica, tekst]
        foreach (var a in json.RootElement.GetProperty("ayahs").EnumerateArray())
        {
            db.Ayahs.Add(new Ayah
            {
                SurahId = a[0].GetInt32(),
                NumberInSurah = a[1].GetInt32(),
                JuzNumber = a[2].GetInt32(),
                PageNumber = a[3].GetInt32(),
                ArabicText = a[4].GetString()!,
            });
        }

        await db.SaveChangesAsync(ct);
    }
}
