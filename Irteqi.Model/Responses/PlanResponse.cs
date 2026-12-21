namespace Irteqi.Model.Responses;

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
