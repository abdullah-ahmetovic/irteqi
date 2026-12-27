using System.Data;
using System.Linq.Expressions;
using Irteqi.Model;
using Irteqi.Model.Enums;
using Irteqi.Model.Exceptions;
using Irteqi.Model.Messages;
using Irteqi.Model.Requests;
using Irteqi.Model.Responses;
using Irteqi.Model.SearchObjects;
using Irteqi.Services.BaseServices;
using Irteqi.Services.Database;
using Irteqi.Services.Messaging;
using Irteqi.Services.StateMachine;
using Microsoft.EntityFrameworkCore;

namespace Irteqi.Services;

public interface IPlanTaskService
{
    Task<PagedResult<PlanTaskResponse>> GetPagedAsync(PlanTaskSearchObject search, CancellationToken ct = default);
    Task<PlanTaskResponse> GetByIdAsync(int id, CancellationToken ct = default);
    Task<PlanTaskResponse> InsertAsync(PlanTaskUpsertRequest request, CancellationToken ct = default);
    Task<PlanTaskResponse> UpdateAsync(int id, PlanTaskUpsertRequest request, CancellationToken ct = default);
    Task<PlanTaskResponse> CancelAsync(int id, ReasonRequest request, CancellationToken ct = default);
    /// <summary>Pomoć pri unosu novog gradiva: prvi dio koji učenik još nije naučio i koji mu nije zadan.</summary>
    Task<NextMaterialSuggestion?> SuggestNextMaterialAsync(int studentId, CancellationToken ct = default);
}

/// <summary>
/// Zadaci u planu: Pending → Submitted (predaja) → Completed / Returned; Pending / Returned → Cancelled.
/// Zadatak zadaje samo učitelj kojem je učenik trenutno dodijeljen.
/// </summary>
public class PlanTaskService : IPlanTaskService
{
    /// <summary>En-Nebe, prva sura tridesetog džuza.</summary>
    private const int FirstSurahOfJuzAmma = 78;

    /// <summary>Zadatak je otvoren dok nije odobren ili otkazan.</summary>
    public static readonly PlanTaskStatus[] OpenStatuses = [PlanTaskStatus.Pending, PlanTaskStatus.Submitted, PlanTaskStatus.Returned];

    private readonly IrteqiDbContext _context;
    private readonly IAccessService _access;
    private readonly IStatusChangeService _statusChange;
    private readonly INotificationService _notifications;
    private readonly IMessagePublisher _publisher;
    private readonly AcademyClock _clock;

    public PlanTaskService(IrteqiDbContext context, IAccessService access, IStatusChangeService statusChange,
        INotificationService notifications, IMessagePublisher publisher, AcademyClock clock)
    {
        _context = context;
        _access = access;
        _statusChange = statusChange;
        _notifications = notifications;
        _publisher = publisher;
        _clock = clock;
    }

    private static Expression<Func<PlanTask, PlanTaskResponse>> ToResponse(DateOnly today) => x => new PlanTaskResponse
    {
        Id = x.Id,
        PlanId = x.PlanId,
        StudentId = x.Plan.StudentId,
        StudentName = x.Plan.Student.FirstName + " " + x.Plan.Student.LastName,
        StudentImagePath = x.Plan.Student.ImagePath,
        TeacherName = x.Plan.Teacher.FirstName + " " + x.Plan.Teacher.LastName,
        Type = x.Type,
        SurahId = x.SurahId,
        SurahName = x.Surah.NameBosnian,
        SurahNameArabic = x.Surah.NameArabic,
        AyahFrom = x.AyahFrom,
        AyahTo = x.AyahTo,
        DueDate = x.DueDate,
        IsOverdue = x.DueDate < today && (x.Status == PlanTaskStatus.Pending || x.Status == PlanTaskStatus.Returned),
        Instructions = x.Instructions,
        Status = x.Status,
        CreatedAt = x.CreatedAt,
        CompletedAt = x.CompletedAt,
        CancelReason = x.CancelReason,
        SubmissionCount = x.Submissions.Count,
        LastSubmittedAt = x.Submissions.Max(s => (DateTime?)s.SubmittedAt),
        LastGrade = x.Submissions.OrderByDescending(s => s.AttemptNo).Select(s => s.Review == null ? null : (int?)s.Review.Grade).FirstOrDefault(),
    };

    public async Task<PagedResult<PlanTaskResponse>> GetPagedAsync(PlanTaskSearchObject search, CancellationToken ct = default)
    {
        var today = Today;
        var query = VisibleTasks();
        if (search.PlanId.HasValue)
            query = query.Where(x => x.PlanId == search.PlanId);
        if (search.StudentId.HasValue)
            query = query.Where(x => x.Plan.StudentId == search.StudentId);
        if (search.Status.HasValue)
            query = query.Where(x => x.Status == search.Status);
        if (search.Type.HasValue)
            query = query.Where(x => x.Type == search.Type);
        if (!string.IsNullOrWhiteSpace(search.Text))
            query = query.Where(x => x.Surah.NameBosnian.Contains(search.Text) || x.Surah.NameArabic.Contains(search.Text));
        if (search.OnlyOverdue == true)
            query = query.Where(x => x.DueDate < today && (x.Status == PlanTaskStatus.Pending || x.Status == PlanTaskStatus.Returned));

        query = search.NewestFirst ? query.OrderByDescending(x => x.Id) : query.OrderBy(x => x.DueDate).ThenBy(x => x.Id);
        return await query.Select(ToResponse(today)).ToPagedResultAsync(search, ct);
    }

    public async Task<PlanTaskResponse> GetByIdAsync(int id, CancellationToken ct = default) =>
        await VisibleTasks().Where(x => x.Id == id).Select(ToResponse(Today)).FirstOrDefaultAsync(ct)
        ?? throw new NotFoundException("Zadatak ne postoji ili vam nije dostupan.");

    public async Task<PlanTaskResponse> InsertAsync(PlanTaskUpsertRequest request, CancellationToken ct = default)
    {
        // Zadatak i notifikacija učeniku se snimaju zajedno. Serializable: dva istovremena zahtjeva ne mogu oba proći
        // provjeru da učenik već ima otvoren zadatak za isti raspon, ni promijeniti period plana dok se zadatak dodaje.
        await using var transaction = await _context.Database.BeginTransactionAsync(IsolationLevel.Serializable, ct);
        var plan = await _context.Plans.Include(x => x.Student).Include(x => x.Teacher)
            .FirstOrDefaultAsync(x => x.Id == request.PlanId, ct) ?? throw new UserException("Plan ne postoji.");
        await _access.EnsureTeacherOfStudentAsync(plan.StudentId, ct);
        if (plan.IsArchived)
            throw new UserException("Zadaci se dodaju samo u aktivni plan.");
        var surah = await ValidateAsync(request, plan, existing: null, ct);
        var task = new PlanTask
        {
            PlanId = plan.Id,
            Type = request.Type!.Value,
            SurahId = request.SurahId,
            AyahFrom = request.AyahFrom,
            AyahTo = request.AyahTo,
            DueDate = request.DueDate!.Value,
            Instructions = request.Instructions,
            Status = PlanTaskStatus.Pending,
            CreatedAt = DateTime.UtcNow,
        };
        _context.PlanTasks.Add(task);
        await _context.SaveChangesAsync(ct);

        NotifyStudent(plan, task, surah, "Novi zadatak");
        await _context.SaveChangesAsync(ct);
        await transaction.CommitAsync(ct);

        await _publisher.PublishAsync(new TaskAssigned
        {
            Email = plan.Student.Email,
            StudentName = $"{plan.Student.FirstName} {plan.Student.LastName}",
            TeacherName = $"{plan.Teacher.FirstName} {plan.Teacher.LastName}",
            TaskType = TypeName(task.Type),
            Segment = SegmentValidator.Describe(surah.NameBosnian, task.AyahFrom, task.AyahTo),
            DueDate = task.DueDate,
        }, ct);
        return await GetByIdAsync(task.Id, ct);
    }

    public async Task<PlanTaskResponse> UpdateAsync(int id, PlanTaskUpsertRequest request, CancellationToken ct = default)
    {
        // Izmjena i notifikacija učeniku se snimaju zajedno (kao kod dodavanja).
        await using var transaction = await _context.Database.BeginTransactionAsync(IsolationLevel.Serializable, ct);
        var task = await _context.PlanTasks.Include(x => x.Plan).FirstOrDefaultAsync(x => x.Id == id, ct)
            ?? throw new NotFoundException("Zadatak ne postoji.");
        await _access.EnsureTeacherOfStudentAsync(task.Plan.StudentId, ct);
        if (task.Status != PlanTaskStatus.Pending)
            throw new UserException("Uređivati se može samo zadatak koji još nije predan.");
        var surah = await ValidateAsync(request, task.Plan, task, ct);

        task.Type = request.Type!.Value;
        task.SurahId = request.SurahId;
        task.AyahFrom = request.AyahFrom;
        task.AyahTo = request.AyahTo;
        task.DueDate = request.DueDate!.Value;
        task.Instructions = request.Instructions;
        // Ako učitelj samo ponovo spremi zadatak bez izmjena, učenik ne dobija notifikaciju.
        if (_context.Entry(task).State == EntityState.Modified)
            NotifyStudent(task.Plan, task, surah, "Zadatak je izmijenjen");
        await _context.SaveChangesAsync(ct);
        await transaction.CommitAsync(ct);
        return await GetByIdAsync(id, ct);
    }

    private void NotifyStudent(Plan plan, PlanTask task, Surah surah, string title) =>
        _notifications.Add(plan.StudentId, title,
            $"{TypeName(task.Type)}: {SegmentValidator.Describe(surah.NameBosnian, task.AyahFrom, task.AyahTo)}, rok {task.DueDate:dd.MM.yyyy.}",
            NotificationType.Task, AuditEntityType.Task, task.Id);

    private static string TypeName(TaskType type) => type == TaskType.NewMaterial ? "Novo gradivo" : "Ponavljanje";

    public async Task<PlanTaskResponse> CancelAsync(int id, ReasonRequest request, CancellationToken ct = default)
    {
        var task = await _context.PlanTasks.Include(x => x.Plan).ThenInclude(x => x.Student).Include(x => x.Surah)
            .FirstOrDefaultAsync(x => x.Id == id, ct) ?? throw new NotFoundException("Zadatak ne postoji.");
        await _access.EnsureTeacherOfStudentAsync(task.Plan.StudentId, ct);
        if (task.Status == PlanTaskStatus.Submitted)
            throw new UserException("Predan zadatak se ne može otkazati. Prvo pregledajte predaju.");

        _statusChange.Record(AuditEntityType.Task, id, task.Status, PlanTaskStatus.Cancelled, request.Reason);
        task.Status = PlanTaskStatus.Cancelled;
        task.CancelReason = request.Reason;
        var segment = SegmentValidator.Describe(task.Surah.NameBosnian, task.AyahFrom, task.AyahTo);
        _notifications.Add(task.Plan.StudentId, "Zadatak je otkazan", $"{segment}. Razlog: {request.Reason}",
            NotificationType.Task, AuditEntityType.Task, id);
        await _context.SaveChangesAsync(ct);

        await _publisher.PublishAsync(new TaskCancelled
        {
            Email = task.Plan.Student.Email,
            StudentName = $"{task.Plan.Student.FirstName} {task.Plan.Student.LastName}",
            Segment = segment,
            Reason = request.Reason,
        }, ct);
        return await GetByIdAsync(id, ct);
    }

    public async Task<NextMaterialSuggestion?> SuggestNextMaterialAsync(int studentId, CancellationToken ct = default)
    {
        await _access.EnsureTeacherOfStudentAsync(studentId, ct);
        var lastSurahId = await _context.MemorizedSegments
            .Where(x => x.StudentId == studentId)
            .OrderByDescending(x => x.MemorizedAt).ThenByDescending(x => x.Id)
            .Select(x => (int?)x.SurahId)
            .FirstOrDefaultAsync(ct);
        if (lastSurahId is null)
            return null;

        // Šta je u svakoj suri već zauzeto: naučeno gradivo i zadaci novog gradiva koji su već zadani.
        var memorized = _context.MemorizedSegments.Where(x => x.StudentId == studentId).Select(x => new { x.SurahId, x.AyahFrom, x.AyahTo });
        var assigned = _context.PlanTasks
            .Where(x => x.Plan.StudentId == studentId && !x.Plan.IsArchived && x.Type == TaskType.NewMaterial && OpenStatuses.Contains(x.Status))
            .Select(x => new { x.SurahId, x.AyahFrom, x.AyahTo });
        var taken = (await memorized.Concat(assigned).ToListAsync(ct)).ToLookup(x => x.SurahId, x => (x.AyahFrom, x.AyahTo));
        var surahs = await _context.Surahs.AsNoTracking()
            .Select(x => new { x.Id, x.NameBosnian, x.AyahCount })
            .ToDictionaryAsync(x => x.Id, ct);

        foreach (var surahId in LearningOrder(lastSurahId.Value, surahs.Count))
        {
            var surah = surahs[surahId];
            // Prvi slobodan dio sure: nedostajati može početak, sredina ili kraj.
            var free = SegmentValidator.Uncovered(1, surah.AyahCount, taken[surahId]);
            if (free.Count == 0)
                continue;
            return new NextMaterialSuggestion
            {
                SurahId = surah.Id,
                SurahName = surah.NameBosnian,
                AyahFrom = free[0].From,
                AyahTo = free[0].To,
            };
        }
        return null;
    }

    /// <summary>
    /// Redoslijed učenja od zadnje naučene sure: Amme džuz se uči od kraja prema početku (En-Nas → En-Nebe),
    /// a ostatak Kur'ana redom kao u Mushafu.
    /// </summary>
    private static IEnumerable<int> LearningOrder(int lastSurahId, int surahCount)
    {
        if (lastSurahId < FirstSurahOfJuzAmma)
            return Enumerable.Range(lastSurahId, surahCount - lastSurahId + 1).Concat(Enumerable.Range(1, lastSurahId - 1));
        return Enumerable.Range(FirstSurahOfJuzAmma, lastSurahId - FirstSurahOfJuzAmma + 1).Reverse()
            .Concat(Enumerable.Range(1, surahCount));
    }

    private DateOnly Today => _clock.Today;

    private async Task<Surah> ValidateAsync(PlanTaskUpsertRequest request, Plan plan, PlanTask? existing, CancellationToken ct)
    {
        var surah = await SegmentValidator.EnsureValidAsync(_context, request.SurahId, request.AyahFrom, request.AyahTo, ct);
        // Kod izmjene (npr. samo upute) rok koji je već istekao smije ostati isti.
        if (request.DueDate < Today && request.DueDate != existing?.DueDate)
            throw new UserException("Rok ne može biti u prošlosti.", nameof(request.DueDate));
        if (request.DueDate < plan.StartDate || request.DueDate > plan.EndDate)
            throw new UserException($"Rok mora biti u periodu plana: {plan.StartDate:dd.MM.yyyy.} – {plan.EndDate:dd.MM.yyyy.}", nameof(request.DueDate));

        // Ponavlja se samo ono što je učenik naučio, a novo gradivo je samo ono što još nije.
        var memorized = await _context.MemorizedSegments.AsNoTracking()
            .Where(x => x.StudentId == plan.StudentId && x.SurahId == request.SurahId)
            .Select(x => new { x.AyahFrom, x.AyahTo })
            .ToListAsync(ct);
        var unlearned = SegmentValidator.Uncovered(request.AyahFrom, request.AyahTo, memorized.Select(x => (x.AyahFrom, x.AyahTo)));
        var learned = SegmentValidator.Uncovered(request.AyahFrom, request.AyahTo, unlearned);
        if (request.Type == TaskType.Revision && unlearned.Count > 0)
            throw new UserException($"Ponavlja se samo naučeno gradivo. Učenik još nije naučio: {SegmentValidator.Describe(surah.NameBosnian, unlearned)}.");
        if (request.Type == TaskType.NewMaterial && learned.Count > 0)
            throw new UserException($"Novo gradivo ne može sadržavati već naučene ajete. Učenik je već naučio: {SegmentValidator.Describe(surah.NameBosnian, learned)}.");

        // Duplikat: otvoren zadatak istog tipa sa preklapajućim rasponom iste sure za istog učenika.
        var existingId = existing?.Id;
        var duplicate = await _context.PlanTasks.AnyAsync(x =>
            x.Id != existingId && x.Plan.StudentId == plan.StudentId && !x.Plan.IsArchived && x.Type == request.Type && x.SurahId == request.SurahId &&
            OpenStatuses.Contains(x.Status) && x.AyahFrom <= request.AyahTo && request.AyahFrom <= x.AyahTo, ct);
        if (duplicate)
            throw new UserException("Učenik već ima otvoren zadatak istog tipa za preklapajući raspon ove sure.");
        return surah;
    }

    /// <summary>Učenik vidi svoje zadatke (uz odobren upis), učitelj zadatke svojih trenutnih učenika, administrator sve.</summary>
    private IQueryable<PlanTask> VisibleTasks()
    {
        var query = _context.PlanTasks.AsNoTracking();
        if (_access.IsAdmin)
            return query;
        var userId = _access.CurrentUserId;
        if (_access.IsStudent)
            return query.Where(x => x.Plan.StudentId == userId &&
                _context.EnrollmentRequests.Any(e => e.StudentId == userId && e.Status == EnrollmentStatus.Confirmed));
        return query.Where(x => _context.EnrollmentRequests.Any(e =>
            e.StudentId == x.Plan.StudentId && e.AssignedTeacherId == userId && e.Status == EnrollmentStatus.Confirmed));
    }
}
