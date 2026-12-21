using Irteqi.Model.Enums;

namespace Irteqi.Model.Responses;

public class StatusChangeLogResponse
{
    public int Id { get; set; }
    public AuditEntityType EntityType { get; set; }
    public int EntityId { get; set; }
    public string FromStatus { get; set; } = null!;
    public string ToStatus { get; set; } = null!;
    public string ChangedByName { get; set; } = null!;
    public DateTime ChangedAt { get; set; }
    public string? Reason { get; set; }
}
