using Irteqi.Model.Enums;

namespace Irteqi.Services.Database;

public class PlanTask
{
    public int Id { get; set; }
    public int PlanId { get; set; }
    public Plan Plan { get; set; } = null!;
    public TaskType Type { get; set; }
    public int SurahId { get; set; }
    public Surah Surah { get; set; } = null!;
    public int AyahFrom { get; set; }
    public int AyahTo { get; set; }
    public DateOnly DueDate { get; set; }
    public string? Instructions { get; set; }
    public PlanTaskStatus Status { get; set; }
    /// <summary>Kod ponavljanja: koji naučeni segment se ponavlja.</summary>
    public int? MemorizedSegmentId { get; set; }
    public MemorizedSegment? MemorizedSegment { get; set; }
    public DateTime CreatedAt { get; set; }
    public DateTime? CompletedAt { get; set; }
    public string? CancelReason { get; set; }

    public ICollection<Submission> Submissions { get; set; } = new List<Submission>();
}
