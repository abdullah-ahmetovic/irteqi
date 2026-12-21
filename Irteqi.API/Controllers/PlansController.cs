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
public class PlansController : ControllerBase
{
    private readonly IPlanService _service;

    public PlansController(IPlanService service)
    {
        _service = service;
    }

    [HttpGet]
    public Task<PagedResult<PlanResponse>> Get([FromQuery] PlanSearchObject search, CancellationToken ct) =>
        _service.GetPagedAsync(search, ct);

    [HttpGet("{id:int}")]
    public Task<PlanResponse> GetById(int id, CancellationToken ct) => _service.GetByIdAsync(id, ct);

    [HttpGet("my")]
    [Authorize(Roles = Roles.Student)]
    public Task<PlanResponse> GetMy(CancellationToken ct) => _service.GetMyActiveAsync(ct);

    [HttpPost]
    [Authorize(Roles = Roles.Teacher)]
    public Task<PlanResponse> Insert([FromBody] PlanInsertRequest request, CancellationToken ct) => _service.InsertAsync(request, ct);

    [HttpPut("{id:int}")]
    [Authorize(Roles = Roles.Teacher)]
    public Task<PlanResponse> Update(int id, [FromBody] PlanUpdateRequest request, CancellationToken ct) =>
        _service.UpdateAsync(id, request, ct);
}
