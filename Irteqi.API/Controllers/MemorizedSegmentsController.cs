using Irteqi.Model;
using Irteqi.Model.Requests;
using Irteqi.Model.Responses;
using Irteqi.Model.SearchObjects;
using Irteqi.Services;
using Irteqi.Services.Reports;
using Irteqi.Services.Storage;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Irteqi.API.Controllers;

[ApiController]
[Route("[controller]")]
[Authorize]
public class MemorizedSegmentsController : ControllerBase
{
    private readonly IMemorizedSegmentService _service;

    public MemorizedSegmentsController(IMemorizedSegmentService service)
    {
        _service = service;
    }

    /// <summary>Naučeno gradivo (učenik svoje, učitelj za StudentId svog učenika).</summary>
    [HttpGet]
    public Task<PagedResult<MemorizedSegmentResponse>> Get([FromQuery] MemorizedSegmentSearchObject search, CancellationToken ct) =>
        _service.GetPagedAsync(search, ct);
}
