using Irteqi.Model;
using Irteqi.Model.Exceptions;
using Irteqi.Model.Requests;
using Irteqi.Model.Responses;
using Irteqi.Model.SearchObjects;
using Irteqi.Services;
using Irteqi.Services.Recommender;
using Irteqi.Services.Storage;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Irteqi.API.Controllers;

[ApiController]
[Route("[controller]")]
[Authorize]
public class SubmissionsController : ControllerBase
{
    private readonly ISubmissionService _service;

    public SubmissionsController(ISubmissionService service)
    {
        _service = service;
    }

    /// <summary>Lista predaja (bez audia). OnlyPending=true daje „Predaje na čekanju“ (D5), najstarije prve.</summary>
    [HttpGet]
    public Task<PagedResult<SubmissionResponse>> Get([FromQuery] SubmissionSearchObject search, CancellationToken ct) =>
        _service.GetPagedAsync(search, ct);

    [HttpGet("{id:int}")]
    public Task<SubmissionResponse> GetById(int id, CancellationToken ct) => _service.GetByIdAsync(id, ct);

    /// <summary>Predaja audio snimka (multipart/form-data: audio + PlanTaskId, DurationSeconds, StudentNote).</summary>
    [HttpPost]
    [Authorize(Roles = Roles.Student)]
    [RequestSizeLimit(AudioFileValidator.MaxBytes + 1024 * 1024)]
    public async Task<SubmissionResponse> Create([FromForm] SubmissionInsertRequest request, IFormFile? audio, CancellationToken ct)
    {
        if (audio is null)
            throw new UserException("Snimak je obavezan.");
        await using var stream = audio.OpenReadStream();
        return await _service.CreateAsync(request, stream, audio.ContentType, audio.Length, ct);
    }

    /// <summary>Audio predaje (učenik svoj, učitelj svog učenika). Podržava preskakanje (Range) za „Preslušaj od“.</summary>
    [HttpGet("{id:int}/audio")]
    public async Task<IActionResult> GetAudio(int id, CancellationToken ct)
    {
        var (stream, mimeType) = await _service.OpenAudioAsync(id, ct);
        return File(stream, mimeType, enableRangeProcessing: true);
    }

    [HttpPost("{id:int}/review")]
    [Authorize(Roles = Roles.Teacher)]
    public Task<SubmissionResponse> Review(int id, [FromBody] ReviewInsertRequest request, CancellationToken ct) =>
        _service.ReviewAsync(id, request, ct);
}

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

[ApiController]
[Route("[controller]")]
[Authorize]
public class RecommendationsController : ControllerBase
{
    private readonly IRecommendationService _service;
    private readonly IAccessService _access;

    public RecommendationsController(IRecommendationService service, IAccessService access)
    {
        _service = service;
        _access = access;
    }

    /// <summary>Prijedlozi za ponavljanje za učenika (učitelj, D3/D4).</summary>
    [HttpGet]
    [Authorize(Roles = $"{Roles.Teacher},{Roles.Admin}")]
    public Task<RecommendationsResponse> Get([FromQuery] int studentId, CancellationToken ct) =>
        _service.GetForStudentAsync(studentId, ct);

    /// <summary>„Preporučeno za ponavljanje“ na početnoj mobilne aplikacije (M2).</summary>
    [HttpGet("my")]
    [Authorize(Roles = Roles.Student)]
    public Task<RecommendationsResponse> GetMy(CancellationToken ct) => _service.GetForStudentAsync(_access.CurrentUserId, ct);
}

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
    public Task<List<FreeSlotResponse>> GetFreeSlots([FromQuery] DateOnly date, CancellationToken ct) =>
        _service.GetFreeSlotsAsync(date, ct);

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
