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
