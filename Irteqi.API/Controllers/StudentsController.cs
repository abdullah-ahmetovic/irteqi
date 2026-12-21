using Irteqi.Model;
using Irteqi.Model.Responses;
using Irteqi.Model.SearchObjects;
using Irteqi.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Irteqi.API.Controllers;

[ApiController]
[Route("[controller]")]
[Authorize(Roles = $"{Roles.Teacher},{Roles.Admin}")]
public class StudentsController : ControllerBase
{
    private readonly IStudentService _service;

    public StudentsController(IStudentService service)
    {
        _service = service;
    }

    [HttpGet]
    public Task<PagedResult<StudentOverviewResponse>> Get([FromQuery] StudentSearchObject search, CancellationToken ct) =>
        _service.GetPagedAsync(search, ct);

    [HttpGet("{id:int}")]
    public Task<StudentOverviewResponse> GetById(int id, CancellationToken ct) => _service.GetByIdAsync(id, ct);
}
