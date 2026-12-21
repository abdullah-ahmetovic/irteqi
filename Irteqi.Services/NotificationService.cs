using Irteqi.Model;
using Irteqi.Model.Enums;
using Irteqi.Model.Exceptions;
using Irteqi.Model.Responses;
using Irteqi.Model.SearchObjects;
using Irteqi.Services.BaseServices;
using Irteqi.Services.Database;
using Irteqi.Services.Interfaces;
using Mapster;
using Microsoft.EntityFrameworkCore;

namespace Irteqi.Services;

/// <summary>
/// Korisnici kojima je u ovom zahtjevu dodana notifikacija. Nakon uspješnog zahtjeva API im preko SignalR-a
/// javlja novi broj nepročitanih (tako se ne šalje ništa ako se transakcija poništi).
/// </summary>
public class NotificationOutbox
{
    public HashSet<int> UserIds { get; } = new();
}

public interface INotificationService
{
    /// <summary>Dodaje notifikaciju u kontekst; snima je pozivalac zajedno sa promjenom koja ju je izazvala.</summary>
    void Add(int userId, string title, string body, NotificationType type, AuditEntityType? linkType = null, int? linkId = null);
    Task AddForRoleAsync(string role, string title, string body, NotificationType type, AuditEntityType? linkType = null,
        int? linkId = null, CancellationToken ct = default);

    Task<PagedResult<NotificationResponse>> GetMineAsync(NotificationSearchObject search, CancellationToken ct = default);
    Task<int> CountUnreadAsync(CancellationToken ct = default);
    /// <summary>Broj nepročitanih po korisniku, jednim upitom (za slanje preko SignalR-a).</summary>
    Task<Dictionary<int, int>> CountUnreadForUsersAsync(IReadOnlyCollection<int> userIds, CancellationToken ct = default);
    Task MarkReadAsync(int id, CancellationToken ct = default);
    Task MarkAllReadAsync(CancellationToken ct = default);
}

public class NotificationService : INotificationService
{
    private const int MaxBodyLength = 500;
    private readonly IrteqiDbContext _context;
    private readonly ICurrentUserService _currentUser;
    private readonly NotificationOutbox _outbox;

    public NotificationService(IrteqiDbContext context, ICurrentUserService currentUser, NotificationOutbox outbox)
    {
        _context = context;
        _currentUser = currentUser;
        _outbox = outbox;
    }

    public void Add(int userId, string title, string body, NotificationType type, AuditEntityType? linkType = null, int? linkId = null)
    {
        _outbox.UserIds.Add(userId);
        _context.Notifications.Add(new Notification
        {
            UserId = userId,
            Title = title,
            // Razlog (do 500 znakova) uz dodatni tekst može preći širinu kolone; cijeli razlog je u detaljima zapisa.
            Body = body.Length <= MaxBodyLength ? body : body[..(MaxBodyLength - 1)] + "…",
            Type = type,
            CreatedAt = DateTime.UtcNow,
            LinkEntityType = linkType,
            LinkEntityId = linkId,
        });
    }

    public async Task AddForRoleAsync(string role, string title, string body, NotificationType type, AuditEntityType? linkType = null,
        int? linkId = null, CancellationToken ct = default)
    {
        var userIds = await _context.Users
            .Where(u => u.IsActive && u.UserRoles.Any(r => r.Role.Name == role))
            .Select(u => u.Id)
            .ToListAsync(ct);
        foreach (var id in userIds)
            Add(id, title, body, type, linkType, linkId);
    }

    public async Task<PagedResult<NotificationResponse>> GetMineAsync(NotificationSearchObject search, CancellationToken ct = default)
    {
        var query = _context.Notifications.AsNoTracking().Where(x => x.UserId == _currentUser.UserId);
        if (search.OnlyUnread == true)
            query = query.Where(x => !x.IsRead);

        return await query.OrderByDescending(x => x.CreatedAt).ThenByDescending(x => x.Id)
            .ProjectToType<NotificationResponse>()
            .ToPagedResultAsync(search, ct);
    }

    public Task<int> CountUnreadAsync(CancellationToken ct = default) =>
        _context.Notifications.CountAsync(x => x.UserId == _currentUser.UserId && !x.IsRead, ct);

    public Task<Dictionary<int, int>> CountUnreadForUsersAsync(IReadOnlyCollection<int> userIds, CancellationToken ct = default) =>
        _context.Notifications.Where(x => userIds.Contains(x.UserId) && !x.IsRead)
            .GroupBy(x => x.UserId)
            .Select(g => new { UserId = g.Key, Count = g.Count() })
            .ToDictionaryAsync(x => x.UserId, x => x.Count, ct);

    public async Task MarkReadAsync(int id, CancellationToken ct = default)
    {
        var notification = await _context.Notifications.FindAsync([id], ct) ?? throw new NotFoundException();
        if (notification.UserId != _currentUser.UserId)
            throw new ForbiddenException();
        if (!notification.IsRead)
        {
            notification.IsRead = true;
            notification.ReadAt = DateTime.UtcNow;
            await _context.SaveChangesAsync(ct);
        }
    }

    public Task MarkAllReadAsync(CancellationToken ct = default)
    {
        var now = DateTime.UtcNow;
        return _context.Notifications.Where(x => x.UserId == _currentUser.UserId && !x.IsRead)
            .ExecuteUpdateAsync(s => s.SetProperty(x => x.IsRead, true).SetProperty(x => x.ReadAt, now), ct);
    }
}
