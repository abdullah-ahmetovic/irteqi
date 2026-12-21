using Irteqi.Model.Enums;

namespace Irteqi.Model.Responses;

public class PlanTaskResponse
{
    public int Id { get; set; }
    public int PlanId { get; set; }
    public int StudentId { get; set; }
    public string StudentName { get; set; } = null!;
    public string? StudentImagePath { get; set; }
    public string TeacherName { get; set; } = null!;
    public TaskType Type { get; set; }
    public int SurahId { get; set; }
    public string SurahName { get; set; } = null!;
    public string SurahNameArabic { get; set; } = null!;
    public int AyahFrom { get; set; }
    public int AyahTo { get; set; }
    public DateOnly DueDate { get; set; }
    public bool IsOverdue { get; set; }
    public string? Instructions { get; set; }
    public PlanTaskStatus Status { get; set; }
    public int? MemorizedSegmentId { get; set; }
    public DateTime CreatedAt { get; set; }
    public DateTime? CompletedAt { get; set; }
    public string? CancelReason { get; set; }
    public int SubmissionCount { get; set; }
    /// <summary>Kada je zadnji put predan snimak i ocjena te predaje (null dok nije pregledana).</summary>
    public DateTime? LastSubmittedAt { get; set; }
    public int? LastGrade { get; set; }
}
