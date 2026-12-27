using System.Data;
using System.Linq.Expressions;
using Irteqi.Model;
using Irteqi.Model.Enums;
using Irteqi.Model.Exceptions;
using Irteqi.Model.Requests;
using Irteqi.Model.Responses;
using Irteqi.Model.SearchObjects;
using Irteqi.Services.BaseServices;
using Irteqi.Services.Database;
using Irteqi.Services.Messaging;
using Microsoft.EntityFrameworkCore;

namespace Irteqi.Services;

public interface IPlanService
{
    Task<PagedResult<PlanResponse>> GetPagedAsync(PlanSearchObject search, CancellationToken ct = default);
    Task<PlanResponse> GetByIdAsync(int id, CancellationToken ct = default);
    /// <summary>Aktivni plan prijavljenog učenika.</summary>
    Task<PlanResponse> GetMyActiveAsync(CancellationToken ct = default);
    Task<PlanResponse> InsertAsync(PlanInsertRequest request, CancellationToken ct = default);
    Task<PlanResponse> UpdateAsync(int id, PlanUpdateRequest request, CancellationToken ct = default);
}

/// <summary>Individualni plan: pravi ga učitelj za svog učenika; učenik ima jedan aktivan plan, stari se arhivira.</summary>
public class PlanService : IPlanService
{
    private readonly IrteqiDbContext _context;
    private readonly IAccessService _access;
    private readonly IPlanArchiver _archiver;
    private readonly INotificationService _notifications;
    private readonly IMessagePublisher _publisher;

    public PlanService(IrteqiDbContext context, IAccessService access, IPlanArchiver archiver, INotificationService notifications,
        IMessagePublisher publisher)
    {
        _context = context;
        _access = access;
        _archiver = archiver;
        _notifications = notifications;
        _publisher = publisher;
    }

    private static readonly Expression<Func<Plan, PlanResponse>> ToResponse = x => new PlanResponse
    {
        Id = x.Id,
        StudentId = x.StudentId,
        StudentName = x.Student.FirstName + " " + x.Student.LastName,
        TeacherId = x.TeacherId,
        TeacherName = x.Teacher.FirstName + " " + x.Teacher.LastName,
        Title = x.Title,
        StartDate = x.StartDate,
        EndDate = x.EndDate,
        Note = x.Note,
        IsArchived = x.IsArchived,
        CreatedAt = x.CreatedAt,
        TaskCount = x.Tasks.Count(t => t.Status != PlanTaskStatus.Cancelled),
        CompletedTaskCount = x.Tasks.Count(t => t.Status == PlanTaskStatus.Completed),
    };

    public async Task<PagedResult<PlanResponse>> GetPagedAsync(PlanSearchObject search, CancellationToken ct = default)
    {
        var query = VisiblePlans();
        if (search.StudentId.HasValue)
            query = query.Where(x => x.StudentId == search.StudentId);
        if (!search.IncludeArchived)
            query = query.Where(x => !x.IsArchived);
        return await query.OrderByDescending(x => x.CreatedAt).ThenByDescending(x => x.Id).Select(ToResponse).ToPagedResultAsync(search, ct);
    }

    public async Task<PlanResponse> GetByIdAsync(int id, CancellationToken ct = default) =>
        await VisiblePlans().Where(x => x.Id == id).Select(ToResponse).FirstOrDefaultAsync(ct)
        ?? throw new NotFoundException("Plan ne postoji ili vam nije dostupan.");

    public async Task<PlanResponse> GetMyActiveAsync(CancellationToken ct = default)
    {
        await _access.EnsureStudentEnrolledAsync(_access.CurrentUserId, ct);
        return await _context.Plans.AsNoTracking().Where(x => x.StudentId == _access.CurrentUserId && !x.IsArchived)
                   .Select(ToResponse).FirstOrDefaultAsync(ct)
               ?? throw new NotFoundException("Učitelj vam još nije napravio plan.");
    }

    public async Task<PlanResponse> InsertAsync(PlanInsertRequest request, CancellationToken ct = default)
    {
        await _access.EnsureTeacherOfStudentAsync(request.StudentId, ct);
        if (request.EndDate < request.StartDate)
            throw new UserException("Kraj plana ne može biti prije početka.");

        // Predan zadatak se ne može otkazati (prijava 7.2), pa se prvo mora pregledati.
        if (await _context.PlanTasks.AnyAsync(x => x.Plan.StudentId == request.StudentId && !x.Plan.IsArchived &&
                x.Status == PlanTaskStatus.Submitted, ct))
            throw new UserException("Učenik ima predaju koja čeka pregled. Pregledajte je, pa napravite novi plan.");

        // Arhiviranje starog i kreiranje novog plana su dva snimanja → jedna transakcija.
        await using var transaction = await _context.Database.BeginTransactionAsync(ct);
        var cancelledTasks = await _archiver.ArchiveActivePlanAsync(request.StudentId, "Napravljen je novi plan.", ct);

        var plan = new Plan
        {
            StudentId = request.StudentId,
            TeacherId = _access.CurrentUserId,
            Title = request.Title,
            StartDate = request.StartDate!.Value,
            EndDate = request.EndDate!.Value,
            Note = request.Note,
            CreatedAt = DateTime.UtcNow,
        };
        _context.Plans.Add(plan);
        await _context.SaveChangesAsync(ct);
        await transaction.CommitAsync(ct);

        foreach (var message in cancelledTasks)
            await _publisher.PublishAsync(message, ct);
        return await GetByIdAsync(plan.Id, ct);
    }

    public async Task<PlanResponse> UpdateAsync(int id, PlanUpdateRequest request, CancellationToken ct = default)
    {
        // Izmjena i notifikacija učeniku se snimaju zajedno. Serializable: dok se mijenja period, ne može se dodati zadatak van njega.
        await using var transaction = await _context.Database.BeginTransactionAsync(IsolationLevel.Serializable, ct);
        var plan = await _context.Plans.FindAsync([id], ct) ?? throw new NotFoundException("Plan ne postoji.");
        await _access.EnsureTeacherOfStudentAsync(plan.StudentId, ct);
        if (plan.IsArchived)
            throw new UserException("Arhivirani plan se ne može mijenjati.");
        if (request.EndDate < request.StartDate)
            throw new UserException("Kraj plana ne može biti prije početka.");

        // Rokovi svih otvorenih zadataka moraju ostati u periodu plana.
        var outside = await _context.PlanTasks.AsNoTracking()
            .Where(x => x.PlanId == id && PlanTaskService.OpenStatuses.Contains(x.Status) &&
                        (x.DueDate < request.StartDate || x.DueDate > request.EndDate))
            .OrderBy(x => x.DueDate).ThenBy(x => x.Id)
            .Select(x => new { x.Surah.NameBosnian, x.AyahFrom, x.AyahTo, x.DueDate })
            .ToListAsync(ct);
        if (outside.Count > 0)
            throw new UserException("Period plana mora obuhvatiti rokove svih otvorenih zadataka. Van perioda su: " +
                string.Join("; ", outside.Select(x => $"{SegmentValidator.Describe(x.NameBosnian, x.AyahFrom, x.AyahTo)} (rok {x.DueDate:dd.MM.yyyy.})")) + ".");

        plan.Title = request.Title;
        plan.StartDate = request.StartDate!.Value;
        plan.EndDate = request.EndDate!.Value;
        plan.Note = request.Note;
        if (_context.Entry(plan).State == EntityState.Modified)
            _notifications.Add(plan.StudentId, "Plan je izmijenjen", $"{plan.Title}, period {plan.StartDate:dd.MM.yyyy.} – {plan.EndDate:dd.MM.yyyy.}",
                NotificationType.Task, AuditEntityType.Plan, id);
        await _context.SaveChangesAsync(ct);
        await transaction.CommitAsync(ct);
        return await GetByIdAsync(id, ct);
    }

    /// <summary>Učenik vidi svoje planove, učitelj planove svojih trenutnih učenika, administrator sve.</summary>
    private IQueryable<Plan> VisiblePlans()
    {
        var query = _context.Plans.AsNoTracking();
        if (_access.IsAdmin)
            return query;
        if (_access.IsStudent)
            return query.Where(x => x.StudentId == _access.CurrentUserId);
        var teacherId = _access.CurrentUserId;
        return query.Where(x => _context.EnrollmentRequests.Any(e =>
            e.StudentId == x.StudentId && e.AssignedTeacherId == teacherId && e.Status == EnrollmentStatus.Confirmed));
    }
}
