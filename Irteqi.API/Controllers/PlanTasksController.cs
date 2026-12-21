using Irteqi.Model;
using Irteqi.Model.Requests;
using Irteqi.Model.Responses;
using Irteqi.Model.SearchObjects;
using Irteqi.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Irteqi.API.Controllers;

[ApiController]
[Route("[controller]")]
[Authorize]
public class PlanTasksController : ControllerBase
{
    private readonly IPlanTaskService _service;

    public PlanTasksController(IPlanTaskService service)
    {
        _service = service;
    }

    [HttpGet]
    public Task<PagedResult<PlanTaskResponse>> Get([FromQuery] PlanTaskSearchObject search, CancellationToken ct) =>
        _service.GetPagedAsync(search, ct);

    [HttpGet("{id:int}")]
    public Task<PlanTaskResponse> GetById(int id, CancellationToken ct) => _service.GetByIdAsync(id, ct);

    [HttpPost]
    [Authorize(Roles = Roles.Teacher)]
    public Task<PlanTaskResponse> Insert([FromBody] PlanTaskUpsertRequest request, CancellationToken ct) => _service.InsertAsync(request, ct);

    [HttpPut("{id:int}")]
    [Authorize(Roles = Roles.Teacher)]
    public Task<PlanTaskResponse> Update(int id, [FromBody] PlanTaskUpsertRequest request, CancellationToken ct) =>
        _service.UpdateAsync(id, request, ct);

    [HttpPut("{id:int}/cancel")]
    [Authorize(Roles = Roles.Teacher)]
    public Task<PlanTaskResponse> Cancel(int id, [FromBody] ReasonRequest request, CancellationToken ct) =>
        _service.CancelAsync(id, request, ct);

    [HttpGet("next-material")]
    [Authorize(Roles = Roles.Teacher)]
    public async Task<IActionResult> SuggestNextMaterial([FromQuery] int studentId, CancellationToken ct)
    {
        var suggestion = await _service.SuggestNextMaterialAsync(studentId, ct);
        return suggestion is null ? NoContent() : Ok(suggestion);
    }
}
