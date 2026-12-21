using Irteqi.Model;
using Irteqi.Model.Requests;
using Irteqi.Model.Responses;
using Irteqi.Services;
using Irteqi.Services.Reports;
using Irteqi.Services.Storage;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Irteqi.API.Controllers;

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

    /// <summary>Napredak učenika za učitelja ili administratora.</summary>
    [HttpGet]
    [Authorize(Roles = $"{Roles.Teacher},{Roles.Admin}")]
    public Task<ProgressResponse> Get([FromQuery] int studentId, CancellationToken ct) => _service.GetProgressAsync(studentId, ct);

    /// <summary>Vlastiti napredak.</summary>
    [HttpGet("my")]
    [Authorize(Roles = Roles.Student)]
    public Task<ProgressResponse> GetMy(CancellationToken ct) => _service.GetProgressAsync(_access.CurrentUserId, ct);
}
