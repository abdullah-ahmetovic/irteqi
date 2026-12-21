using Irteqi.Model;
using Irteqi.Model.Exceptions;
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
public class SubmissionsController : ControllerBase
{
    private readonly ISubmissionService _service;

    public SubmissionsController(ISubmissionService service)
    {
        _service = service;
    }

    /// <summary>Lista predaja (bez audia). OnlyPending=true daje „Predaje na čekanju“, najstarije prve.</summary>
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
