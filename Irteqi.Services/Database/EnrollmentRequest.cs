using Irteqi.Model.Enums;

namespace Irteqi.Services.Database;

public class EnrollmentRequest
{
    public int Id { get; set; }
    public int StudentId { get; set; }
    public User Student { get; set; } = null!;
    public EnrollmentStatus Status { get; set; }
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
