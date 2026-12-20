using Irteqi.Model.Enums;

namespace Irteqi.Services.Database;

/// <summary>Naučeni dio (sura + ajeti) i stanje ponavljanja po SM-2 — osnova sistema preporuke.</summary>
public class MemorizedSegment
{
    public int Id { get; set; }
    public int StudentId { get; set; }
    public User Student { get; set; } = null!;
    public int SurahId { get; set; }
    public Surah Surah { get; set; } = null!;
    public int AyahFrom { get; set; }
    public int AyahTo { get; set; }
    public SegmentSource Source { get; set; }
    public DateTime MemorizedAt { get; set; }
    public decimal EaseFactor { get; set; } = 2.5m;
    public int IntervalDays { get; set; } = 1;
    /// <summary>Null znači da segment još nije ponavljan (cold start).</summary>
    public DateTime? LastRevisedAt { get; set; }
    public DateOnly? NextDueDate { get; set; }
}
