namespace Irteqi.Services.Database;

public class Plan
{
    public int Id { get; set; }
    public int StudentId { get; set; }
    public User Student { get; set; } = null!;
    public int TeacherId { get; set; }
    public User Teacher { get; set; } = null!;
    public string Title { get; set; } = null!;
    public DateOnly StartDate { get; set; }
    public DateOnly EndDate { get; set; }
    public string? Note { get; set; }
    /// <summary>Učenik ima jedan aktivan (nearhiviran) plan.</summary>
    public bool IsArchived { get; set; }
    public DateTime CreatedAt { get; set; }

    public ICollection<PlanTask> Tasks { get; set; } = new List<PlanTask>();
}
