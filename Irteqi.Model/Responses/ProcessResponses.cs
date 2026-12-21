using Irteqi.Model.Enums;

namespace Irteqi.Model.Responses;

public class SegmentResponse
{
    public int Id { get; set; }
    public int SurahId { get; set; }
    public string SurahName { get; set; } = null!;
    public int AyahFrom { get; set; }
    public int AyahTo { get; set; }
}

public class StudentProfileResponse
{
    public DateOnly DateOfBirth { get; set; }
    public int LevelId { get; set; }
    public string LevelName { get; set; } = null!;
    public StudyGoal Goal { get; set; }
    public string? GoalNote { get; set; }
    public int DailyMinutes { get; set; }
}

public class EnrollmentResponse
{
    public int Id { get; set; }
    public int StudentId { get; set; }
    public string StudentName { get; set; } = null!;
    public string? StudentImagePath { get; set; }
    public EnrollmentStatus Status { get; set; }
    public string? Note { get; set; }
    public DateTime CreatedAt { get; set; }
    public DateTime? DecidedAt { get; set; }
    public string? DecidedByName { get; set; }
    public int? AssignedTeacherId { get; set; }
    public string? AssignedTeacherName { get; set; }
    public string? RejectionReason { get; set; }
    public StudentProfileResponse? Profile { get; set; }
    public List<SegmentResponse> PriorSegments { get; set; } = new();
}

/// <summary>Učitelj sa popunjenošću (dodjela pri odobrenju upisa, lista „O akademiji“).</summary>
public class TeacherResponse
{
    public int Id { get; set; }
    public string FullName { get; set; } = null!;
    public string? ImagePath { get; set; }
    public string? Qualification { get; set; }
    public string? Bio { get; set; }
    public int MaxStudents { get; set; }
    public int ActiveStudents { get; set; }
    public bool IsFull => ActiveStudents >= MaxStudents;
}

/// <summary>Red u tabeli „Moji učenici“ (D2).</summary>
public class StudentOverviewResponse
{
    public int Id { get; set; }
    public string FullName { get; set; } = null!;
    public string? ImagePath { get; set; }
    public int LevelId { get; set; }
    public string LevelName { get; set; } = null!;
    public StudyGoal Goal { get; set; }
    public string? GoalNote { get; set; }
    public int DailyMinutes { get; set; }
    public DateOnly DateOfBirth { get; set; }
    public string? CityName { get; set; }
    public int? TeacherId { get; set; }
    public string? TeacherName { get; set; }
    public DateTime EnrolledAt { get; set; }
    public int MemorizedAyahs { get; set; }
    public decimal MemorizedPercent { get; set; }
    public DateTime? LastActivityAt { get; set; }
    public double? AverageGrade30Days { get; set; }
    public int OpenTasks { get; set; }
    public int OverdueTasks { get; set; }
}

public class PlanResponse
{
    public int Id { get; set; }
    public int StudentId { get; set; }
    public string StudentName { get; set; } = null!;
    public int TeacherId { get; set; }
    public string TeacherName { get; set; } = null!;
    public string Title { get; set; } = null!;
    public DateOnly StartDate { get; set; }
    public DateOnly EndDate { get; set; }
    public string? Note { get; set; }
    public bool IsArchived { get; set; }
    public DateTime CreatedAt { get; set; }
    /// <summary>Broj zadataka bez otkazanih.</summary>
    public int TaskCount { get; set; }
    public int CompletedTaskCount { get; set; }
}

public class PlanTaskResponse
{
    public int Id { get; set; }
    public int PlanId { get; set; }
    public int StudentId { get; set; }
    public string StudentName { get; set; } = null!;
    public string? StudentImagePath { get; set; }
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
}

/// <summary>Prijedlog nastavka za novo gradivo (pomoć pri unosu zadatka, nije dio sistema preporuke).</summary>
public class NextMaterialSuggestion
{
    public int SurahId { get; set; }
    public string SurahName { get; set; } = null!;
    public int AyahFrom { get; set; }
    public int AyahCount { get; set; }
}

public class NotificationResponse
{
    public int Id { get; set; }
    public string Title { get; set; } = null!;
    public string Body { get; set; } = null!;
    public NotificationType Type { get; set; }
    public bool IsRead { get; set; }
    public DateTime CreatedAt { get; set; }
    public DateTime? ReadAt { get; set; }
    public AuditEntityType? LinkEntityType { get; set; }
    public int? LinkEntityId { get; set; }
}

public class StatusChangeLogResponse
{
    public int Id { get; set; }
    public AuditEntityType EntityType { get; set; }
    public int EntityId { get; set; }
    public string FromStatus { get; set; } = null!;
    public string ToStatus { get; set; } = null!;
    public string ChangedByName { get; set; } = null!;
    public DateTime ChangedAt { get; set; }
    public string? Reason { get; set; }
}
