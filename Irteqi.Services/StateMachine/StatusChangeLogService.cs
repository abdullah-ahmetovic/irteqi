using Irteqi.Model;
using Irteqi.Model.Enums;
using Irteqi.Model.Responses;
using Irteqi.Model.SearchObjects;
using Irteqi.Services.BaseServices;
using Irteqi.Services.Database;
using Microsoft.EntityFrameworkCore;

namespace Irteqi.Services.StateMachine;

public interface IStatusChangeLogService
{
    /// <summary>Historija promjena statusa (audit) — npr. za detalje zahtjeva za upis.</summary>
    Task<PagedResult<StatusChangeLogResponse>> GetPagedAsync(StatusChangeLogSearchObject search, CancellationToken ct = default);
}

public class StatusChangeLogService : IStatusChangeLogService
{
    private readonly IrteqiDbContext _context;

    public StatusChangeLogService(IrteqiDbContext context)
    {
        _context = context;
    }

    public async Task<PagedResult<StatusChangeLogResponse>> GetPagedAsync(StatusChangeLogSearchObject search, CancellationToken ct = default)
    {
        var query = _context.StatusChangeLogs.AsNoTracking();
        if (search.EntityType.HasValue)
            query = query.Where(x => x.EntityType == search.EntityType);
        if (search.EntityId.HasValue)
            query = query.Where(x => x.EntityId == search.EntityId);

        var page = await query.OrderByDescending(x => x.ChangedAt).ThenByDescending(x => x.Id)
            .Select(x => new
            {
                x.Id, x.EntityType, x.EntityId, x.FromStatus, x.ToStatus, x.ChangedAt, x.Reason,
                ChangedByName = x.ChangedBy == null ? "Sistem (automatski)" : x.ChangedBy.FirstName + " " + x.ChangedBy.LastName,
            })
            .ToPagedResultAsync(search, ct);

        // Statusi su u bazi brojevi; ovdje se pretvaraju u nazive na bosanskom.
        return new PagedResult<StatusChangeLogResponse>
        {
            Count = page.Count,
            ResultList = page.ResultList.Select(x => new StatusChangeLogResponse
            {
                Id = x.Id,
                EntityType = x.EntityType,
                EntityId = x.EntityId,
                FromStatus = Name(x.EntityType, x.FromStatus),
                ToStatus = Name(x.EntityType, x.ToStatus),
                ChangedByName = x.ChangedByName,
                ChangedAt = x.ChangedAt,
                Reason = x.Reason,
            }).ToList(),
        };
    }

    private static string Name(AuditEntityType type, int status) => type switch
    {
        AuditEntityType.Enrollment => StatusNames.Of((EnrollmentStatus)status),
        AuditEntityType.Task => StatusNames.Of((PlanTaskStatus)status),
        _ => StatusNames.Of((AppointmentStatus)status),
    };
}
