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

        try
        {
            var unread = await _notifications.CountUnreadForUsersAsync(_outbox.UserIds);
            await Task.WhenAll(_outbox.UserIds.Select(userId => _hub.Clients.User(userId.ToString())
                .SendAsync(NotificationsHub.ChangedEvent, new { unreadCount = unread.GetValueOrDefault(userId) })));
        }
        catch (Exception ex)
        {
            // Notifikacije su već u bazi; klijenti ih vide pri sljedećem osvježavanju.
            _logger.LogWarning(ex, "SignalR obavještenje nije poslano ({Count} korisnika).", _outbox.UserIds.Count);
        }
    }
}
