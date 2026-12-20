using Irteqi.Model;
using Irteqi.Model.Requests;
using Irteqi.Model.Responses;
using Irteqi.Model.SearchObjects;
using Irteqi.Services;
using Irteqi.Services.StateMachine;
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

[ApiController]
[Route("[controller]")]
[Authorize]
public class TeachersController : ControllerBase
{
    private readonly ITeacherService _service;

    public TeachersController(ITeacherService service)
    {
        _service = service;
    }

    [HttpGet]
    public Task<PagedResult<TeacherResponse>> Get([FromQuery] TeacherSearchObject search, CancellationToken ct) =>
        _service.GetPagedAsync(search, ct);
}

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

[ApiController]
[Route("[controller]")]
[Authorize]
public class PlansController : ControllerBase
{
    private readonly IPlanService _service;

    public PlansController(IPlanService service)
    {
        _service = service;
    }

    [HttpGet]
    public Task<PagedResult<PlanResponse>> Get([FromQuery] PlanSearchObject search, CancellationToken ct) =>
        _service.GetPagedAsync(search, ct);

    [HttpGet("{id:int}")]
    public Task<PlanResponse> GetById(int id, CancellationToken ct) => _service.GetByIdAsync(id, ct);

    [HttpGet("my")]
    [Authorize(Roles = Roles.Student)]
    public Task<PlanResponse> GetMy(CancellationToken ct) => _service.GetMyActiveAsync(ct);

    [HttpPost]
    [Authorize(Roles = Roles.Teacher)]
    public Task<PlanResponse> Insert([FromBody] PlanInsertRequest request, CancellationToken ct) => _service.InsertAsync(request, ct);

    [HttpPut("{id:int}")]
    [Authorize(Roles = Roles.Teacher)]
    public Task<PlanResponse> Update(int id, [FromBody] PlanUpdateRequest request, CancellationToken ct) =>
        _service.UpdateAsync(id, request, ct);
}

[ApiController]
[Route("[controller]")]
[Authorize]
public class PlanTasksController : ControllerBase
{
    private readonly IPlanTaskService _service;

    public PlanTasksController(IPlanTaskService service)
    {
        _service = service;
    }

    [HttpGet]
    public Task<PagedResult<PlanTaskResponse>> Get([FromQuery] PlanTaskSearchObject search, CancellationToken ct) =>
        _service.GetPagedAsync(search, ct);

    [HttpGet("{id:int}")]
    public Task<PlanTaskResponse> GetById(int id, CancellationToken ct) => _service.GetByIdAsync(id, ct);

    [HttpPost]
    [Authorize(Roles = Roles.Teacher)]
    public Task<PlanTaskResponse> Insert([FromBody] PlanTaskUpsertRequest request, CancellationToken ct) => _service.InsertAsync(request, ct);

    [HttpPut("{id:int}")]
    [Authorize(Roles = Roles.Teacher)]
    public Task<PlanTaskResponse> Update(int id, [FromBody] PlanTaskUpsertRequest request, CancellationToken ct) =>
        _service.UpdateAsync(id, request, ct);

    [HttpPut("{id:int}/cancel")]
    [Authorize(Roles = Roles.Teacher)]
    public Task<PlanTaskResponse> Cancel(int id, [FromBody] ReasonRequest request, CancellationToken ct) =>
        _service.CancelAsync(id, request, ct);

    [HttpGet("next-material")]
    [Authorize(Roles = Roles.Teacher)]
    public async Task<IActionResult> SuggestNextMaterial([FromQuery] int studentId, CancellationToken ct)
    {
        var suggestion = await _service.SuggestNextMaterialAsync(studentId, ct);
        return suggestion is null ? NoContent() : Ok(suggestion);
    }
}

[ApiController]
[Route("[controller]")]
[Authorize]
public class NotificationsController : ControllerBase
{
    private readonly INotificationService _service;

    public NotificationsController(INotificationService service)
    {
        _service = service;
    }

    [HttpGet]
    public Task<PagedResult<NotificationResponse>> Get([FromQuery] NotificationSearchObject search, CancellationToken ct) =>
        _service.GetMineAsync(search, ct);

    [HttpGet("unread-count")]
    public Task<int> CountUnread(CancellationToken ct) => _service.CountUnreadAsync(ct);

    [HttpPut("{id:int}/read")]
    public async Task<IActionResult> MarkRead(int id, CancellationToken ct)
    {
        await _service.MarkReadAsync(id, ct);
        return NoContent();
    }

    [HttpPut("read-all")]
    public async Task<IActionResult> MarkAllRead(CancellationToken ct)
    {
        await _service.MarkAllReadAsync(ct);
        return NoContent();
    }
}

[ApiController]
[Route("[controller]")]
[Authorize(Roles = Roles.Admin)]
public class StatusChangeLogsController : ControllerBase
{
    private readonly IStatusChangeLogService _service;

    public StatusChangeLogsController(IStatusChangeLogService service)
    {
        _service = service;
    }

    [HttpGet]
    public Task<PagedResult<StatusChangeLogResponse>> Get([FromQuery] StatusChangeLogSearchObject search, CancellationToken ct) =>
        _service.GetPagedAsync(search, ct);
}
