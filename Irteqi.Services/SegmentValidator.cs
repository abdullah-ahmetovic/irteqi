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

    /// <summary>Dijelovi raspona od–do koji nisu ni u jednom od zadanih raspona (npr. 1–10 bez 4–6 → 1–3 i 7–10).</summary>
    public static List<(int From, int To)> Uncovered(int from, int to, IEnumerable<(int From, int To)> covered)
    {
        var result = new List<(int From, int To)>();
        foreach (var range in covered.OrderBy(x => x.From).TakeWhile(x => x.From <= to))
        {
            if (range.From > from)
                result.Add((from, range.From - 1));
            from = Math.Max(from, range.To + 1);
        }
        if (from <= to)
            result.Add((from, to));
        return result;
    }

    public static string Describe(string surahName, int from, int to) => $"{surahName}, {Describe(from, to)}";

    public static string Describe(string surahName, IEnumerable<(int From, int To)> ranges) =>
        $"{surahName}, {string.Join(" i ", ranges.Select(x => Describe(x.From, x.To)))}";

    private static string Describe(int from, int to) => from == to ? $"ajet {from}" : $"ajeti {from}–{to}";
}
