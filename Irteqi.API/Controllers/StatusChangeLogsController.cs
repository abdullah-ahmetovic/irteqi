using Irteqi.Model;
using Irteqi.Model.Responses;
using Irteqi.Model.SearchObjects;
using Irteqi.Services.StateMachine;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Irteqi.API.Controllers;

[ApiController]
[Route("[controller]")]
[Authorize(Roles = Roles.Admin)]
public class StatusChangeLogsController : ControllerBase
{
    private readonly IStatusChangeLogService _service;

    public StatusChangeLogsController(IStatusChangeLogService service)
    {
        _service = service;
    }

    [HttpGet]
    public Task<PagedResult<StatusChangeLogResponse>> Get([FromQuery] StatusChangeLogSearchObject search, CancellationToken ct) =>
        _service.GetPagedAsync(search, ct);
}
