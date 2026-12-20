using Irteqi.Model.Enums;

namespace Irteqi.Model.Responses;

public class MistakeResponse
{
    public int Id { get; set; }
    public int AyahId { get; set; }
    public int SurahId { get; set; }
    public int AyahNumber { get; set; }
    public int WordIndex { get; set; }
    public int MistakeTypeId { get; set; }
    public string MistakeTypeName { get; set; } = null!;
    public string ColorHex { get; set; } = null!;
    public int? AudioSecond { get; set; }
    public string? Comment { get; set; }
}

public class ReviewResponse
{
    public int Id { get; set; }
    public byte Grade { get; set; }
    public ReviewOutcome Outcome { get; set; }
    public string? Comment { get; set; }
    public DateTime ReviewedAt { get; set; }
    public string TeacherName { get; set; } = null!;
    public List<MistakeResponse> Mistakes { get; set; } = new();
}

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
    public ReviewResponse? Review { get; set; }
}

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

/// <summary>Jedna preporuka za ponavljanje sa objašnjenjem (zašto je predložena).</summary>
public class RecommendationResponse
{
    public int MemorizedSegmentId { get; set; }
    public int SurahId { get; set; }
    public string SurahName { get; set; } = null!;
    public int AyahFrom { get; set; }
    public int AyahTo { get; set; }
    /// <summary>Prioritet 0–1 (veći = hitnije).</summary>
    public double Priority { get; set; }
    public double OverdueFactor { get; set; }
    public double MistakesFactor { get; set; }
    public double WeakGradeFactor { get; set; }
    public DateTime? LastRevisedAt { get; set; }
    public int IntervalDays { get; set; }
    public List<string> Explanations { get; set; } = new();
}

public class RecommendationsResponse
{
    /// <summary>Poruka kad nema preporuka (npr. učenik još nema naučenog gradiva).</summary>
    public string? Message { get; set; }
    public List<RecommendationResponse> Items { get; set; } = new();
}

public class FreeSlotResponse
{
    public DateTime StartAt { get; set; }
    public DateTime EndAt { get; set; }
    /// <summary>Lokalno vrijeme akademije za prikaz, npr. „17:20“.</summary>
    public string LocalTime { get; set; } = null!;
    public int ScheduleSlotId { get; set; }
}

public class AppointmentResponse
{
    public int Id { get; set; }
    public int StudentId { get; set; }
    public string StudentName { get; set; } = null!;
    public string? StudentImagePath { get; set; }
    public int TeacherId { get; set; }
    public string TeacherName { get; set; } = null!;
    public int AppointmentTypeId { get; set; }
    public string AppointmentTypeName { get; set; } = null!;
    public DateTime StartAt { get; set; }
    public DateTime EndAt { get; set; }
    public AppointmentStatus Status { get; set; }
    public string? StudentNote { get; set; }
    public string? TeacherNote { get; set; }
    public string? CancelReason { get; set; }
    public DateTime CreatedAt { get; set; }
    /// <summary>Da li učenik još smije otkazati (najkasnije 2 sata prije).</summary>
    public bool CanStudentCancel { get; set; }
}

/// <summary>Obavijest akademije (slika se preuzima sa /News/{id}/image).</summary>
public class NewsResponse
{
    public int Id { get; set; }
    public string Title { get; set; } = null!;
    public string Content { get; set; } = null!;
    public DateTime PublishedAt { get; set; }
    public bool IsPublished { get; set; }
    public string AuthorName { get; set; } = null!;
}
