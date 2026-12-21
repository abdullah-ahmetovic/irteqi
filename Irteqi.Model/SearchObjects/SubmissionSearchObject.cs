using Irteqi.Model.Enums;

namespace Irteqi.Model.SearchObjects;

public class SubmissionSearchObject : BaseSearchObject
{
    public int? PlanTaskId { get; set; }
    public int? StudentId { get; set; }
    /// <summary>Samo predaje koje čekaju pregled učitelja.</summary>
    public bool? OnlyPending { get; set; }
    public TaskType? TaskType { get; set; }
    public DateOnly? From { get; set; }
    public DateOnly? To { get; set; }
}
