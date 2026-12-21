using Irteqi.Model.Enums;

namespace Irteqi.Model.Responses;

/// <summary>Predaja bez samog audia (audio se preuzima posebnim, zaštićenim endpointom).</summary>
public class SubmissionResponse
{
    public int Id { get; set; }
    public int PlanTaskId { get; set; }
    public int AttemptNo { get; set; }
    public string MimeType { get; set; } = null!;
    public long SizeBytes { get; set; }
    public int DurationSeconds { get; set; }
    public string? StudentNote { get; set; }
    public DateTime SubmittedAt { get; set; }
    public bool IsLate { get; set; }
    public int StudentId { get; set; }
    public string StudentName { get; set; } = null!;
    public string? StudentImagePath { get; set; }
    public TaskType TaskType { get; set; }
    public PlanTaskStatus TaskStatus { get; set; }
    public int SurahId { get; set; }
    public string SurahName { get; set; } = null!;
    public int AyahFrom { get; set; }
    public int AyahTo { get; set; }
    public DateOnly DueDate { get; set; }
    public ReviewResponse? Review { get; set; }
}
