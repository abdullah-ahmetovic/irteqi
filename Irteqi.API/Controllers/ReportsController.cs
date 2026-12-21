using Irteqi.Model;
using Irteqi.Model.Requests;
using Irteqi.Model.Responses;
using Irteqi.Model.SearchObjects;
using Irteqi.Services;
using Irteqi.Services.Recommender;
using Irteqi.Services.Reports;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Irteqi.API.Controllers;

/// <summary>PDF izvještaji: pregled, preuzimanje i ispis rade nad istim PDF-om.</summary>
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
