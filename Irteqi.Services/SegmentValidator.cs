using Irteqi.Model.Exceptions;
using Irteqi.Services.Database;
using Microsoft.EntityFrameworkCore;

namespace Irteqi.Services;

/// <summary>Provjera raspona ajeta: 1 ≤ od ≤ do ≤ broj ajeta sure.</summary>
public static class SegmentValidator
{
    public static async Task<Surah> EnsureValidAsync(IrteqiDbContext context, int surahId, int ayahFrom, int ayahTo, CancellationToken ct)
    {
        var surah = await context.Surahs.AsNoTracking().FirstOrDefaultAsync(x => x.Id == surahId, ct)
            ?? throw new UserException("Odabrana sura ne postoji.");
        EnsureInSurah(surah, ayahFrom, ayahTo);
        return surah;
    }

    public static void EnsureInSurah(Surah surah, int ayahFrom, int ayahTo)
    {
        if (ayahFrom < 1 || ayahTo < ayahFrom || ayahTo > surah.AyahCount)
            throw new UserException($"Sura {surah.NameBosnian} ima {surah.AyahCount} ajeta. Raspon mora biti od 1 do {surah.AyahCount}, a „od“ ne smije biti veće od „do“.");
    }

    public static bool Overlaps(int fromA, int toA, int fromB, int toB) => fromA <= toB && fromB <= toA;

    public static string Describe(string surahName, int from, int to) =>
        from == to ? $"{surahName}, ajet {from}" : $"{surahName}, ajeti {from}–{to}";
}
