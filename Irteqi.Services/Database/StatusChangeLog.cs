using Irteqi.Model.Enums;

namespace Irteqi.Services.Database;

/// <summary>Audit trag: ko je, kada i zašto promijenio status upisa, zadatka ili termina.</summary>
public class StatusChangeLog
{
    public int Id { get; set; }
    public AuditEntityType EntityType { get; set; }
    public int EntityId { get; set; }
    public int FromStatus { get; set; }
    public int ToStatus { get; set; }
    /// <summary>Null kad je promjenu napravio sistem (npr. istekao zahtjev za termin).</summary>
    public int? ChangedById { get; set; }
    public User? ChangedBy { get; set; }
    public DateTime ChangedAt { get; set; }
    public string? Reason { get; set; }
}
