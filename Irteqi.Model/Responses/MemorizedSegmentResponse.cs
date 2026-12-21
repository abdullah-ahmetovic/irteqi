using Irteqi.Model.Enums;

namespace Irteqi.Model.Responses;

public class MemorizedSegmentResponse
{
    public int Id { get; set; }
    public int StudentId { get; set; }
    public int SurahId { get; set; }
    public string SurahName { get; set; } = null!;
    public int AyahFrom { get; set; }
    public int AyahTo { get; set; }
    public SegmentSource Source { get; set; }
    public DateTime MemorizedAt { get; set; }
    public decimal EaseFactor { get; set; }
    public int IntervalDays { get; set; }
    public DateTime? LastRevisedAt { get; set; }
    public DateOnly? NextDueDate { get; set; }
}
