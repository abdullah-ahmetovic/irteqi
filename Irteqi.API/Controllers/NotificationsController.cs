using Irteqi.Model;
using Irteqi.Model.Responses;
using Irteqi.Model.SearchObjects;
using Irteqi.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Irteqi.API.Controllers;

[ApiController]
[Route("[controller]")]
[Authorize]
public class NotificationsController : ControllerBase
{
    private readonly INotificationService _service;

    public NotificationsController(INotificationService service)
    {
        _service = service;
    }

    [HttpGet]
    public Task<PagedResult<NotificationResponse>> Get([FromQuery] NotificationSearchObject search, CancellationToken ct) =>
        _service.GetMineAsync(search, ct);

    [HttpGet("unread-count")]
    public Task<int> CountUnread(CancellationToken ct) => _service.CountUnreadAsync(ct);

    [HttpPut("{id:int}/read")]
    public async Task<IActionResult> MarkRead(int id, CancellationToken ct)
    {
        await _service.MarkReadAsync(id, ct);
        return NoContent();
    }

    [HttpPut("read-all")]
    public async Task<IActionResult> MarkAllRead(CancellationToken ct)
    {
        await _service.MarkAllReadAsync(ct);
        return NoContent();
    }
}
