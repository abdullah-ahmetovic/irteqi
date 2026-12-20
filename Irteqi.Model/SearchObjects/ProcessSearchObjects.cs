using Irteqi.Model.Enums;

namespace Irteqi.Model.SearchObjects;

public class EnrollmentSearchObject : BaseSearchObject
{
    /// <summary>Ime ili prezime učenika.</summary>
    public string? Text { get; set; }
    public EnrollmentStatus? Status { get; set; }
    public DateTime? From { get; set; }
    public DateTime? To { get; set; }
}

public class TeacherSearchObject : BaseSearchObject
{
    public string? Text { get; set; }
}

public class StudentSearchObject : BaseSearchObject
{
    public string? Text { get; set; }
    public int? LevelId { get; set; }
    /// <summary>Samo učenici bez aktivnosti duže od 7 dana.</summary>
    public bool? InactiveOver7Days { get; set; }
    /// <summary>Samo učenici koji imaju zadatke sa isteklim rokom.</summary>
    public bool? HasOverdueTasks { get; set; }
}

public class PlanSearchObject : BaseSearchObject
{
    public int? StudentId { get; set; }
    public bool IncludeArchived { get; set; }
}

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

public class NotificationSearchObject : BaseSearchObject
{
    public bool? OnlyUnread { get; set; }
}

public class StatusChangeLogSearchObject : BaseSearchObject
{
    public AuditEntityType? EntityType { get; set; }
    public int? EntityId { get; set; }
}
