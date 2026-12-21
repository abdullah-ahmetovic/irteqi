namespace Irteqi.Model.SearchObjects;

public class PlanSearchObject : BaseSearchObject
{
    public int? StudentId { get; set; }
    public bool IncludeArchived { get; set; }
}
