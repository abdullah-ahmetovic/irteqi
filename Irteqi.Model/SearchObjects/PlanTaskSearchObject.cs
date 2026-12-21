using Irteqi.Model.Enums;

namespace Irteqi.Model.SearchObjects;

public class PlanTaskSearchObject : BaseSearchObject
{
    public int? PlanId { get; set; }
    public int? StudentId { get; set; }
    public PlanTaskStatus? Status { get; set; }
    public TaskType? Type { get; set; }
    /// <summary>Naziv sure.</summary>
    public string? Text { get; set; }
    public bool? OnlyOverdue { get; set; }
}
