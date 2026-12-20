using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.SignalR;

namespace Irteqi.API.Hubs;

/// <summary>
/// SignalR hub za notifikacije u realnom vremenu (/hubs/notifications). Klijent se spaja sa JWT tokenom
/// i prima poruku „notificationsChanged“ sa brojem nepročitanih kad mu stigne nova notifikacija.
/// Svaki korisnik prima samo svoje poruke (Clients.User po Id-u iz tokena).
/// </summary>
[Authorize]
public class NotificationsHub : Hub
{
    public const string Path = "/hubs/notifications";
    public const string ChangedEvent = "notificationsChanged";
}
