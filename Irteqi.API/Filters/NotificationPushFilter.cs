using Irteqi.API.Hubs;
using Microsoft.AspNetCore.Mvc.Filters;

namespace Irteqi.API.Filters;

/// <summary>Poslije uspješno izvršene akcije šalje SignalR obavještenja. Ako akcija padne, ništa se ne šalje.</summary>
public class NotificationPushFilter : IAsyncActionFilter
{
    private readonly NotificationPusher _pusher;

    public NotificationPushFilter(NotificationPusher pusher)
    {
        _pusher = pusher;
    }

    public async Task OnActionExecutionAsync(ActionExecutingContext context, ActionExecutionDelegate next)
    {
        var executed = await next();
        if (executed.Exception is null)
            await _pusher.PushAsync();
    }
}
