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
public class AppointmentsController : ControllerBase
{
    private readonly IAppointmentService _service;

    public AppointmentsController(IAppointmentService service)
    {
        _service = service;
    }

    [HttpGet]
    public Task<PagedResult<AppointmentResponse>> Get([FromQuery] AppointmentSearchObject search, CancellationToken ct) =>
        _service.GetPagedAsync(search, ct);

    [HttpGet("{id:int}")]
    public Task<AppointmentResponse> GetById(int id, CancellationToken ct) => _service.GetByIdAsync(id, ct);

    /// <summary>Slobodni slotovi učitelja za dan (format datuma: gggg-mm-dd).</summary>
    [HttpGet("free-slots")]
    [Authorize(Roles = Roles.Student)]
    public Task<List<FreeSlotResponse>> GetFreeSlots([FromQuery] DateOnly date, [FromQuery] int? appointmentTypeId, CancellationToken ct) =>
        _service.GetFreeSlotsAsync(date, appointmentTypeId, ct);

    [HttpPost]
    [Authorize(Roles = Roles.Student)]
    public Task<AppointmentResponse> Create([FromBody] AppointmentInsertRequest request, CancellationToken ct) =>
        _service.CreateAsync(request, ct);

    [HttpPut("{id:int}/confirm")]
    [Authorize(Roles = Roles.Teacher)]
    public Task<AppointmentResponse> Confirm(int id, CancellationToken ct) => _service.ConfirmAsync(id, ct);

    [HttpPut("{id:int}/reject")]
    [Authorize(Roles = Roles.Teacher)]
    public Task<AppointmentResponse> Reject(int id, [FromBody] ReasonRequest request, CancellationToken ct) =>
        _service.RejectAsync(id, request, ct);

    /// <summary>Otkazivanje: učenik (najkasnije 2 h prije), učitelj ili administrator; razlog je obavezan.</summary>
    [HttpPut("{id:int}/cancel")]
    public Task<AppointmentResponse> Cancel(int id, [FromBody] ReasonRequest request, CancellationToken ct) =>
        _service.CancelAsync(id, request, ct);

    [HttpPut("{id:int}/complete")]
    [Authorize(Roles = Roles.Teacher)]
    public Task<AppointmentResponse> Complete(int id, [FromBody] AppointmentCompleteRequest request, CancellationToken ct) =>
        _service.CompleteAsync(id, request, ct);
}
