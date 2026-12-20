using Irteqi.Model.Enums;

namespace Irteqi.Services.Database;

public class Notification
{
    public int Id { get; set; }
    public int UserId { get; set; }
    public User User { get; set; } = null!;
    public string Title { get; set; } = null!;
    public string Body { get; set; } = null!;
    public NotificationType Type { get; set; }
    public bool IsRead { get; set; }
    public DateTime CreatedAt { get; set; }
    public DateTime? ReadAt { get; set; }
    public AuditEntityType? LinkEntityType { get; set; }
    public int? LinkEntityId { get; set; }
}
