using Irteqi.Model;
using Irteqi.Model.Exceptions;
using Irteqi.Model.Requests;
using Irteqi.Model.Responses;
using Irteqi.Model.SearchObjects;
using Irteqi.Services;
using Irteqi.Services.Recommender;
using Irteqi.Services.Reports;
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

[ApiController]
[Route("[controller]")]
[Authorize]
public class NewsController : ControllerBase
{
    private readonly INewsService _service;

    public NewsController(INewsService service)
    {
        _service = service;
    }

    [HttpGet]
    public Task<PagedResult<NewsResponse>> Get([FromQuery] NewsSearchObject search, CancellationToken ct) => _service.GetPagedAsync(search, ct);

    [HttpGet("{id:int}")]
    public Task<NewsResponse> GetById(int id, CancellationToken ct) => _service.GetByIdAsync(id, ct);

    /// <summary>Nova obavijest (multipart: Title, Content, PublishedAt, IsPublished + image). Slika je obavezna.</summary>
    [HttpPost]
    [Authorize(Roles = Roles.Admin)]
    [RequestSizeLimit(ImageFileValidator.MaxBytes + 512 * 1024)]
    public async Task<NewsResponse> Insert([FromForm] NewsUpsertRequest request, IFormFile? image, CancellationToken ct)
    {
        if (image is null)
            throw new UserException("Slika obavijesti je obavezna.");
        await using var stream = image.OpenReadStream();
        return await _service.InsertAsync(request, stream, image.ContentType, image.Length, ct);
    }

    /// <summary>Izmjena obavijesti; nova slika je opcionalna.</summary>
    [HttpPut("{id:int}")]
    [Authorize(Roles = Roles.Admin)]
    [RequestSizeLimit(ImageFileValidator.MaxBytes + 512 * 1024)]
    public async Task<NewsResponse> Update(int id, [FromForm] NewsUpsertRequest request, IFormFile? image, CancellationToken ct)
    {
        await using var stream = image?.OpenReadStream();
        return await _service.UpdateAsync(id, request, stream, image?.ContentType, image?.Length ?? 0, ct);
    }

    [HttpDelete("{id:int}")]
    [Authorize(Roles = Roles.Admin)]
    public async Task<IActionResult> Delete(int id, CancellationToken ct)
    {
        await _service.DeleteAsync(id, ct);
        return NoContent();
    }

    [HttpGet("{id:int}/image")]
    public async Task<IActionResult> GetImage(int id, CancellationToken ct)
    {
        var (stream, mimeType) = await _service.OpenImageAsync(id, ct);
        return File(stream, mimeType);
    }
}

[ApiController]
[Route("[controller]")]
public class DashboardController : ControllerBase
{
    private readonly IStatisticsService _service;

    public DashboardController(IStatisticsService service)
    {
        _service = service;
    }

    [HttpGet("teacher")]
    [Authorize(Roles = Roles.Teacher)]
    public Task<TeacherDashboardResponse> Teacher(CancellationToken ct) => _service.GetTeacherDashboardAsync(ct);

    [HttpGet("admin")]
    [Authorize(Roles = Roles.Admin)]
    public Task<AdminDashboardResponse> Admin(CancellationToken ct) => _service.GetAdminDashboardAsync(ct);
}

[ApiController]
[Route("[controller]")]
[Authorize]
public class ProgressController : ControllerBase
{
    private readonly IStatisticsService _service;
    private readonly IAccessService _access;

    public ProgressController(IStatisticsService service, IAccessService access)
    {
        _service = service;
        _access = access;
    }

    /// <summary>Napredak učenika za učitelja (D3) ili administratora.</summary>
    [HttpGet]
    [Authorize(Roles = $"{Roles.Teacher},{Roles.Admin}")]
    public Task<ProgressResponse> Get([FromQuery] int studentId, CancellationToken ct) => _service.GetProgressAsync(studentId, ct);

    /// <summary>Vlastiti napredak (M8).</summary>
    [HttpGet("my")]
    [Authorize(Roles = Roles.Student)]
    public Task<ProgressResponse> GetMy(CancellationToken ct) => _service.GetProgressAsync(_access.CurrentUserId, ct);
}

/// <summary>PDF izvještaji (D14): pregled, preuzimanje i ispis rade nad istim PDF-om.</summary>
[ApiController]
[Route("[controller]")]
[Authorize(Roles = $"{Roles.Teacher},{Roles.Admin}")]
public class ReportsController : ControllerBase
{
    private readonly IReportService _service;

    public ReportsController(IReportService service)
    {
        _service = service;
    }

    [HttpGet("student-progress")]
    public async Task<IActionResult> StudentProgress([FromQuery] int studentId, [FromQuery] DateOnly from, [FromQuery] DateOnly to, CancellationToken ct) =>
        File(await _service.StudentProgressAsync(studentId, from, to, ct), "application/pdf", $"napredak-ucenika-{from:yyyy-MM-dd}-{to:yyyy-MM-dd}.pdf");

    [HttpGet("teacher-work")]
    public async Task<IActionResult> TeacherWork([FromQuery] int? teacherId, [FromQuery] DateOnly from, [FromQuery] DateOnly to, CancellationToken ct) =>
        File(await _service.TeacherWorkAsync(teacherId, from, to, ct), "application/pdf", $"rad-ucitelja-{from:yyyy-MM-dd}-{to:yyyy-MM-dd}.pdf");
}
