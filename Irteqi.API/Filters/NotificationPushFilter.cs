using Irteqi.API.Hubs;
using Irteqi.Services;
using Microsoft.AspNetCore.Mvc.Filters;
using Microsoft.AspNetCore.SignalR;

namespace Irteqi.API.Filters;

/// <summary>
/// Nakon uspješno izvršene akcije (sve je već snimljeno) javlja korisnicima kojima je dodana notifikacija
/// novi broj nepročitanih. Ako akcija padne, ništa se ne šalje.
/// </summary>
public class NotificationPushFilter : IAsyncActionFilter
{
    private readonly NotificationOutbox _outbox;
    private readonly INotificationService _notifications;
    private readonly IHubContext<NotificationsHub> _hub;
    private readonly ILogger<NotificationPushFilter> _logger;

    public NotificationPushFilter(NotificationOutbox outbox, INotificationService notifications, IHubContext<NotificationsHub> hub,
        ILogger<NotificationPushFilter> logger)
    {
        _outbox = outbox;
        _notifications = notifications;
        _hub = hub;
        _logger = logger;
    }

    public async Task OnActionExecutionAsync(ActionExecutingContext context, ActionExecutionDelegate next)
    {
        var executed = await next();
        if (executed.Exception is not null || _outbox.UserIds.Count == 0)
            return;

        foreach (var userId in _outbox.UserIds)
        {
            try
            {
                var unread = await _notifications.CountUnreadForUserAsync(userId);
                await _hub.Clients.User(userId.ToString()).SendAsync(NotificationsHub.ChangedEvent, new { unreadCount = unread });
            }
            catch (Exception ex)
            {
                // Notifikacija je već u bazi; klijent je vidi pri sljedećem osvježavanju.
                _logger.LogWarning(ex, "SignalR obavještenje korisniku {UserId} nije poslano.", userId);
            }
        }
    }
}
