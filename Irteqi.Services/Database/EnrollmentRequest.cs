using Irteqi.Model.Enums;

namespace Irteqi.Services.Database;

public class EnrollmentRequest
{
    public int Id { get; set; }
    public int StudentId { get; set; }
    public User Student { get; set; } = null!;
    public EnrollmentStatus Status { get; set; }
    public DateOnly DateOfBirth { get; set; }
    /// <summary>Upitnik uvijek traži grad; prazno je samo ako ga stariji zahtjev nije imao.</summary>
    public int? CityId { get; set; }
    public City? City { get; set; }
    public int LevelId { get; set; }
    public Level Level { get; set; } = null!;
    public StudyGoal Goal { get; set; }
    public string? GoalNote { get; set; }
    public int DailyMinutes { get; set; }
    public string? Note { get; set; }
    public DateTime CreatedAt { get; set; }
    public int? DecidedById { get; set; }
    public User? DecidedBy { get; set; }
    public DateTime? DecidedAt { get; set; }
    /// <summary>Učitelj dodijeljen pri odobrenju; poslije se ne mijenja.</summary>
    public int? AssignedTeacherId { get; set; }
    public User? AssignedTeacher { get; set; }
    public string? RejectionReason { get; set; }

    public ICollection<EnrollmentPriorSegment> PriorSegments { get; set; } = new List<EnrollmentPriorSegment>();
}
