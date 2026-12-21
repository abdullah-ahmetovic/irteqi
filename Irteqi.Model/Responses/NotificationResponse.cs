using Irteqi.Model.Enums;

namespace Irteqi.Model.Responses;

public class NotificationResponse
{
    public int Id { get; set; }
    public string Title { get; set; } = null!;
    public string Body { get; set; } = null!;
    public NotificationType Type { get; set; }
    public bool IsRead { get; set; }
    public DateTime CreatedAt { get; set; }
    public DateTime? ReadAt { get; set; }
    public AuditEntityType? LinkEntityType { get; set; }
    public int? LinkEntityId { get; set; }
}
