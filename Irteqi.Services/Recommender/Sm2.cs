using Irteqi.Services.Database;

namespace Irteqi.Services.Recommender;

/// <summary>
/// Pojednostavljeni SM-2 (razmaknuto ponavljanje): na osnovu ocjene učitelja q (1–5) računa
/// za koliko dana segment treba ponovo ponoviti. Opis i primjeri su u recommender-dokumentacija.md.
/// </summary>
public static class Sm2
{
    public const decimal MinEaseFactor = 1.3m;

    public static void ApplyReview(MemorizedSegment segment, int grade, DateTime nowUtc)
    {
        if (grade >= 3)
        {
            // Uspješno ponavljanje: razmak 1 → 3 → zaokruženo (razmak · EF).
            segment.IntervalDays = segment.IntervalDays switch
            {
                <= 1 when segment.LastRevisedAt is null => 1,
                <= 1 => 3,
                _ => (int)Math.Round(segment.IntervalDays * segment.EaseFactor, MidpointRounding.AwayFromZero),
            };
        }
        else
        {
            // Slabo ponavljanje: ponoviti već sutra.
            segment.IntervalDays = 1;
        }

        UpdateEaseFactor(segment, grade);
        segment.LastRevisedAt = nowUtc;
        segment.NextDueDate = DateOnly.FromDateTime(nowUtc).AddDays(segment.IntervalDays);
    }

    /// <summary>
    /// Ponavljanje je vraćeno učeniku. Ocjena manja od 3 vraća razmak na jedan dan, a datum zadnjeg ponavljanja
    /// ostaje isti jer ponavljanje još nije uspješno završeno.
    /// </summary>
    public static void ApplyReturned(MemorizedSegment segment, int grade, DateTime nowUtc)
    {
        if (grade >= 3)
            return;
        segment.IntervalDays = 1;
        UpdateEaseFactor(segment, grade);
        segment.NextDueDate = DateOnly.FromDateTime(nowUtc).AddDays(1);
    }

    private static void UpdateEaseFactor(MemorizedSegment segment, int grade)
    {
        var q = 5 - grade;
        segment.EaseFactor = Math.Max(MinEaseFactor, segment.EaseFactor + 0.1m - q * (0.08m + q * 0.02m));
    }
}
