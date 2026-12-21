using Irteqi.Model.Enums;

namespace Irteqi.Model.SearchObjects;

public class StatusChangeLogSearchObject : BaseSearchObject
{
    public AuditEntityType? EntityType { get; set; }
    public int? EntityId { get; set; }
}
