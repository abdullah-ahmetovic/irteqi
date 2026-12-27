using Irteqi.Model.Enums;
using Irteqi.Services.Database;
using Irteqi.Services.Interfaces;

namespace Irteqi.Services.StateMachine;

public interface IStatusChangeService
{
    /// <summary>
    /// Provjerava da je prelaz dozvoljen i upisuje audit (ko, kada, iz kojeg u koji status, razlog).
    /// Sam status entiteta mijenja pozivalac; sve se snima jednim SaveChanges u njegovoj transakciji.
    /// </summary>
    void Record<TStatus>(AuditEntityType entityType, int entityId, TStatus from, TStatus to, string? reason = null)
        where TStatus : struct, Enum;
}

public class StatusChangeService : IStatusChangeService
{
    private readonly IrteqiDbContext _context;
    private readonly ICurrentUserService _currentUser;

    public StatusChangeService(IrteqiDbContext context, ICurrentUserService currentUser)
    {
        _context = context;
        _currentUser = currentUser;
    }

    public void Record<TStatus>(AuditEntityType entityType, int entityId, TStatus from, TStatus to, string? reason = null)
        where TStatus : struct, Enum
    {
        StatusTransitions.EnsureAllowed(from, to);
        _context.StatusChangeLogs.Add(new StatusChangeLog
        {
            EntityType = entityType,
            EntityId = entityId,
            FromStatus = Convert.ToInt32(from),
            ToStatus = Convert.ToInt32(to),
            ChangedById = _currentUser.UserIdOrSystem,
            ChangedAt = DateTime.UtcNow,
            Reason = reason,
        });
    }
}
