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

    /// <summary>Učitelj ispravlja dio koji je njegov učenik sam prijavio pri upisu.</summary>
    [HttpPut("{id:int}")]
    [Authorize(Roles = Roles.Teacher)]
    public Task<MemorizedSegmentResponse> Update(int id, [FromBody] SegmentRequest request, CancellationToken ct) =>
        _service.UpdateAsync(id, request, ct);

    [HttpDelete("{id:int}")]
    [Authorize(Roles = Roles.Teacher)]
    public async Task<IActionResult> Delete(int id, CancellationToken ct)
    {
        await _service.DeleteAsync(id, ct);
        return NoContent();
    }
}
