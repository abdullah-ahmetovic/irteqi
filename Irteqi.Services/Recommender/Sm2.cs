using Irteqi.Services.Database;

namespace Irteqi.Services.Recommender;

/// <summary>
/// Pojednostavljeni SM-2 (razmaknuto ponavljanje): na osnovu ocjene učitelja q (1–5) računa
/// za koliko dana segment treba ponovo ponoviti. Opis i primjeri su u recommender-dokumentacija.md.
/// </summary>
public static class Sm2
{
    public const decimal InitialEaseFactor = 2.5m;
    public const decimal MinEaseFactor = 1.3m;

    /// <summary>Najmanja ocjena uspješnog ponavljanja; ista granica vrijedi za odobravanje zadatka.</summary>
    public const int PassingGrade = 3;

    /// <summary>Odobreno ponavljanje (ocjena 3 ili više): razmak raste 1 → 3 → zaokruženo (razmak · EF).</summary>
    public static void ApplyReview(MemorizedSegment segment, int grade, DateTime nowUtc, DateOnly today)
    {
        segment.IntervalDays = segment.IntervalDays switch
        {
            <= 1 when segment.LastRevisedAt is null => 1,
            <= 1 => 3,
            _ => (int)Math.Round(segment.IntervalDays * segment.EaseFactor, MidpointRounding.AwayFromZero),
        };
        UpdateEaseFactor(segment, grade);
        segment.LastRevisedAt = nowUtc;
        segment.NextDueDate = today.AddDays(segment.IntervalDays);
    }

    /// <summary>
    /// Ponavljanje je vraćeno učeniku sa ocjenom manjom od 3: razmak se vraća na jedan dan, a datum zadnjeg ponavljanja
    /// ostaje isti jer ponavljanje još nije uspješno završeno.
    /// </summary>
    public static void ApplyReturned(MemorizedSegment segment, int grade, DateOnly today)
    {
        segment.IntervalDays = 1;
        UpdateEaseFactor(segment, grade);
        segment.NextDueDate = today.AddDays(1);
    }

    private static void UpdateEaseFactor(MemorizedSegment segment, int grade)
    {
        var q = 5 - grade;
        segment.EaseFactor = Math.Max(MinEaseFactor, segment.EaseFactor + 0.1m - q * (0.08m + q * 0.02m));
    }
}
