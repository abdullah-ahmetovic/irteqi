using Irteqi.Model.Enums;

namespace Irteqi.Model.Responses;

public class EnrollmentResponse
{
    public int Id { get; set; }
    public int StudentId { get; set; }
    public string StudentName { get; set; } = null!;
    public string? StudentImagePath { get; set; }
    public string StudentEmail { get; set; } = null!;
    public string? CityName { get; set; }
    public EnrollmentStatus Status { get; set; }
    public string? Note { get; set; }
    public DateTime CreatedAt { get; set; }
    public DateTime? DecidedAt { get; set; }
    public string? DecidedByName { get; set; }
    public int? AssignedTeacherId { get; set; }
    public string? AssignedTeacherName { get; set; }
    public string? AssignedTeacherImagePath { get; set; }
    public string? RejectionReason { get; set; }
    public StudentProfileResponse? Profile { get; set; }
    public List<SegmentResponse> PriorSegments { get; set; } = new();
}
