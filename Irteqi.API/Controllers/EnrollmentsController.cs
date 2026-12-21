using Irteqi.Model;
using Irteqi.Model.Requests;
using Irteqi.Model.Responses;
using Irteqi.Model.SearchObjects;
using Irteqi.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Irteqi.API.Controllers;

// Kontroleri samo prosljeđuju zahtjev servisu; poslovna pravila i promjene statusa su u servisima.

[ApiController]
[Route("[controller]")]
[Authorize]
public class EnrollmentsController : ControllerBase
{
    private readonly IEnrollmentService _service;

    public EnrollmentsController(IEnrollmentService service)
    {
        _service = service;
    }

    [HttpGet]
    [Authorize(Roles = Roles.Admin)]
    public Task<PagedResult<EnrollmentResponse>> Get([FromQuery] EnrollmentSearchObject search, CancellationToken ct) =>
        _service.GetPagedAsync(search, ct);

    [HttpGet("{id:int}")]
    public Task<EnrollmentResponse> GetById(int id, CancellationToken ct) => _service.GetByIdAsync(id, ct);

    [HttpGet("my")]
    [Authorize(Roles = Roles.Student)]
    public Task<EnrollmentResponse> GetMy(CancellationToken ct) => _service.GetMyLatestAsync(ct);

    [HttpPost]
    [Authorize(Roles = Roles.Student)]
    public Task<EnrollmentResponse> Create([FromBody] EnrollmentInsertRequest request, CancellationToken ct) =>
        _service.CreateAsync(request, ct);

    [HttpPut("{id:int}/cancel")]
    [Authorize(Roles = Roles.Student)]
    public Task<EnrollmentResponse> Cancel(int id, CancellationToken ct) => _service.CancelAsync(id, ct);

    [HttpPut("{id:int}/approve")]
    [Authorize(Roles = Roles.Admin)]
    public Task<EnrollmentResponse> Approve(int id, [FromBody] EnrollmentApproveRequest request, CancellationToken ct) =>
        _service.ApproveAsync(id, request, ct);

    [HttpPut("{id:int}/reject")]
    [Authorize(Roles = Roles.Admin)]
    public Task<EnrollmentResponse> Reject(int id, [FromBody] ReasonRequest request, CancellationToken ct) =>
        _service.RejectAsync(id, request, ct);

    [HttpPut("{id:int}/complete")]
    [Authorize(Roles = Roles.Admin)]
    public Task<EnrollmentResponse> Complete(int id, [FromBody] ReasonRequest request, CancellationToken ct) =>
        _service.CompleteAsync(id, request, ct);
}
