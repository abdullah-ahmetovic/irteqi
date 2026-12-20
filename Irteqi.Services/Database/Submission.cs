namespace Irteqi.Services.Database;

/// <summary>Jedan pokušaj (audio snimak) za zadatak.</summary>
public class Submission
{
    public int Id { get; set; }
    public int PlanTaskId { get; set; }
    public PlanTask PlanTask { get; set; } = null!;
    public int AttemptNo { get; set; }
    public string AudioPath { get; set; } = null!;
    public string MimeType { get; set; } = null!;
    public long SizeBytes { get; set; }
    public int DurationSeconds { get; set; }
    public string? StudentNote { get; set; }
    public DateTime SubmittedAt { get; set; }
    public bool IsLate { get; set; }

    public Review? Review { get; set; }
}
