using Irteqi.Model;
using Irteqi.Model.Requests;
using Irteqi.Model.Responses;
using Irteqi.Services;
using Irteqi.Services.Recommender;
using Irteqi.Services.Storage;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Irteqi.API.Controllers;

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

    /// <summary>„Preporučeno za ponavljanje“ na početnoj mobilne aplikacije.</summary>
    [HttpGet("my")]
    [Authorize(Roles = Roles.Student)]
    public Task<RecommendationsResponse> GetMy(CancellationToken ct) => _service.GetForStudentAsync(_access.CurrentUserId, ct);
}
