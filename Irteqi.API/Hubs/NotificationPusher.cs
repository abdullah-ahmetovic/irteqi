using Irteqi.Services;
using Microsoft.AspNetCore.SignalR;

namespace Irteqi.API.Hubs;

/// <summary>
/// Korisnicima kojima je dodana notifikacija javlja novi broj nepročitanih. Poziva se kad je sve već snimljeno:
/// poslije uspješnog zahtjeva (NotificationPushFilter) i poslije pozadinskog posla (ExpiredAppointmentsJob).
/// </summary>
public class NotificationPusher
{
    private readonly NotificationOutbox _outbox;
    private readonly INotificationService _notifications;
    private readonly IHubContext<NotificationsHub> _hub;
    private readonly ILogger<NotificationPusher> _logger;

    public NotificationPusher(NotificationOutbox outbox, INotificationService notifications, IHubContext<NotificationsHub> hub,
        ILogger<NotificationPusher> logger)
    {
        _outbox = outbox;
        _notifications = notifications;
        _hub = hub;
        _logger = logger;
    }

    public async Task PushAsync()
    {
        if (_outbox.UserIds.Count == 0)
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
