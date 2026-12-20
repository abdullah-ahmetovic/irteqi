using Irteqi.Model.Enums;

namespace Irteqi.Model.SearchObjects;

public class SubmissionSearchObject : BaseSearchObject
{
    public int? PlanTaskId { get; set; }
    public int? StudentId { get; set; }
    /// <summary>Samo predaje koje čekaju pregled učitelja (D5).</summary>
    public bool? OnlyPending { get; set; }
    public TaskType? TaskType { get; set; }
    public DateTime? From { get; set; }
    public DateTime? To { get; set; }
}

public class MemorizedSegmentSearchObject : BaseSearchObject
{
    public int? StudentId { get; set; }
    public int? SurahId { get; set; }
}

public class AppointmentSearchObject : BaseSearchObject
{
    public AppointmentStatus? Status { get; set; }
    public int? AppointmentTypeId { get; set; }
    public int? StudentId { get; set; }
    public DateTime? From { get; set; }
    public DateTime? To { get; set; }
    /// <summary>true = nadolazeći, false = prošli, null = svi.</summary>
    public bool? Upcoming { get; set; }
}

public class NewsSearchObject : BaseSearchObject
{
    public string? Title { get; set; }
}
