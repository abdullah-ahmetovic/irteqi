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
using Irteqi.Services.Recommender;
using Microsoft.EntityFrameworkCore;

namespace Irteqi.Services;

public interface IMemorizedSegmentService
{
    Task<PagedResult<MemorizedSegmentResponse>> GetPagedAsync(MemorizedSegmentSearchObject search, CancellationToken ct = default);

    /// <summary>Učitelj ispravlja dio koji je učenik sam prijavio pri upisu (npr. prijavio je više nego što zna).</summary>
    Task<MemorizedSegmentResponse> UpdateAsync(int id, SegmentRequest request, CancellationToken ct = default);
    Task DeleteAsync(int id, CancellationToken ct = default);

    /// <summary>
    /// Posljedica odobrenog zadatka (poziva se u transakciji ocjenjivanja):
    /// novo gradivo se dodaje u naučeno, a ponavljanje ažurira SM-2 stanje ajeta iz zadatka.
    /// </summary>
    Task ApplyApprovedTaskAsync(PlanTask task, int studentId, int grade, CancellationToken ct = default);

    /// <summary>Vraćen zadatak ponavljanja: ocjena manja od 3 vraća razmak na jedan dan.</summary>
    Task ApplyReturnedTaskAsync(PlanTask task, int studentId, int grade, CancellationToken ct = default);
}

public class MemorizedSegmentService : IMemorizedSegmentService
{
    private readonly IrteqiDbContext _context;
    private readonly IAccessService _access;
    private readonly INotificationService _notifications;
    private readonly AcademyClock _clock;

    public MemorizedSegmentService(IrteqiDbContext context, IAccessService access, INotificationService notifications, AcademyClock clock)
    {
        _context = context;
        _access = access;
        _notifications = notifications;
        _clock = clock;
    }

    private static readonly Expression<Func<MemorizedSegment, MemorizedSegmentResponse>> ToResponse = x => new MemorizedSegmentResponse
    {
        Id = x.Id,
        StudentId = x.StudentId,
        SurahId = x.SurahId,
        SurahName = x.Surah.NameBosnian,
        AyahFrom = x.AyahFrom,
        AyahTo = x.AyahTo,
        Source = x.Source,
        MemorizedAt = x.MemorizedAt,
        EaseFactor = x.EaseFactor,
        IntervalDays = x.IntervalDays,
        LastRevisedAt = x.LastRevisedAt,
        NextDueDate = x.NextDueDate,
    };

    public async Task<PagedResult<MemorizedSegmentResponse>> GetPagedAsync(MemorizedSegmentSearchObject search, CancellationToken ct = default)
    {
        var studentId = _access.IsStudent ? _access.CurrentUserId : search.StudentId
            ?? throw new UserException("Odaberite učenika.");
        await _access.EnsureCanViewStudentAsync(studentId, ct);

        var query = _context.MemorizedSegments.AsNoTracking().Where(x => x.StudentId == studentId);
        if (search.SurahId.HasValue)
            query = query.Where(x => x.SurahId == search.SurahId);

        return await query.OrderBy(x => x.SurahId).ThenBy(x => x.AyahFrom).ThenBy(x => x.Id).Select(ToResponse).ToPagedResultAsync(search, ct);
    }

    public async Task<MemorizedSegmentResponse> UpdateAsync(int id, SegmentRequest request, CancellationToken ct = default)
    {
        await using var transaction = await _context.Database.BeginTransactionAsync(IsolationLevel.Serializable, ct);
        var segment = await LoadSelfReportedAsync(id, ct);
        var surah = await SegmentValidator.EnsureValidAsync(_context, request.SurahId, request.AyahFrom, request.AyahTo, ct);
        if (await _context.MemorizedSegments.AnyAsync(x => x.Id != id && x.StudentId == segment.StudentId && x.SurahId == request.SurahId &&
                x.AyahFrom <= request.AyahTo && request.AyahFrom <= x.AyahTo, ct))
            throw new UserException("Raspon se preklapa sa drugim dijelom naučenog gradiva.");
        await EnsureNoOpenTaskAsync(segment.StudentId, TaskType.NewMaterial, request, ct);

        // Za ajete kojih prije nije bilo nema ponavljanja, pa se cijeli dio vodi kao da još nije ponavljan.
        if (request.SurahId != segment.SurahId || request.AyahFrom < segment.AyahFrom || request.AyahTo > segment.AyahTo)
            (segment.EaseFactor, segment.IntervalDays, segment.LastRevisedAt, segment.NextDueDate) = (Sm2.InitialEaseFactor, 1, null, null);

        var before = SegmentValidator.Describe(segment.Surah.NameBosnian, segment.AyahFrom, segment.AyahTo);
        segment.SurahId = request.SurahId;
        segment.AyahFrom = request.AyahFrom;
        segment.AyahTo = request.AyahTo;
        _notifications.Add(segment.StudentId, "Naučeno gradivo je ispravljeno",
            $"Umjesto „{before}“ upisano je „{SegmentValidator.Describe(surah.NameBosnian, segment.AyahFrom, segment.AyahTo)}“.", NotificationType.Task);
        await _context.SaveChangesAsync(ct);
        await transaction.CommitAsync(ct);
        return await _context.MemorizedSegments.AsNoTracking().Where(x => x.Id == id).Select(ToResponse).SingleAsync(ct);
    }

    public async Task DeleteAsync(int id, CancellationToken ct = default)
    {
        await using var transaction = await _context.Database.BeginTransactionAsync(IsolationLevel.Serializable, ct);
        var segment = await LoadSelfReportedAsync(id, ct);
        _context.MemorizedSegments.Remove(segment);
        _notifications.Add(segment.StudentId, "Naučeno gradivo je ispravljeno",
            $"Uklonjeno je „{SegmentValidator.Describe(segment.Surah.NameBosnian, segment.AyahFrom, segment.AyahTo)}“.", NotificationType.Task);
        await _context.SaveChangesAsync(ct);
        await transaction.CommitAsync(ct);
    }

    /// <summary>Dio koji učitelj smije ispraviti: prijavio ga je njegov učenik i nema otvoren zadatak ponavljanja.</summary>
    private async Task<MemorizedSegment> LoadSelfReportedAsync(int id, CancellationToken ct)
    {
        var segment = await _context.MemorizedSegments.Include(x => x.Surah).FirstOrDefaultAsync(x => x.Id == id, ct)
            ?? throw new NotFoundException("Naučeni dio ne postoji.");
        await _access.EnsureTeacherOfStudentAsync(segment.StudentId, ct);
        if (segment.Source != SegmentSource.SelfReported)
            throw new UserException("Ispravlja se samo gradivo koje je učenik sam prijavio. Ovaj dio je naučen kroz odobren zadatak.");
        await EnsureNoOpenTaskAsync(segment.StudentId, TaskType.Revision,
            new SegmentRequest { SurahId = segment.SurahId, AyahFrom = segment.AyahFrom, AyahTo = segment.AyahTo }, ct);
        return segment;
    }

    /// <summary>Otvoren zadatak ne smije ostati za ponavljanje dijela koji više nije naučen, ni za novo gradivo koje jeste.</summary>
    private async Task EnsureNoOpenTaskAsync(int studentId, TaskType type, SegmentRequest range, CancellationToken ct)
    {
        if (await _context.PlanTasks.AnyAsync(x => x.Plan.StudentId == studentId && !x.Plan.IsArchived && x.Type == type &&
                PlanTaskService.OpenStatuses.Contains(x.Status) && x.SurahId == range.SurahId &&
                x.AyahFrom <= range.AyahTo && range.AyahFrom <= x.AyahTo, ct))
            throw new UserException(type == TaskType.Revision
                ? "Za ovaj dio postoji otvoren zadatak ponavljanja. Prvo ga otkažite ili sačekajte da bude završen."
                : "Za ove ajete postoji otvoren zadatak novog gradiva. Prvo ga otkažite ili sačekajte da bude završen.");
    }

    public async Task ApplyApprovedTaskAsync(PlanTask task, int studentId, int grade, CancellationToken ct = default)
    {
        var now = DateTime.UtcNow;
        var sameSurah = await LoadSurahAsync(task, studentId, ct);
        if (task.Type == TaskType.Revision)
        {
            foreach (var segment in TakeRevisedParts(task, sameSurah))
                Sm2.ApplyReview(segment, grade, now, _clock.Today);
            return;
        }

        // Novo gradivo je poseban dio: raniji dijelovi iste sure danas nisu ponavljani, pa zadržavaju svoje datume.
        foreach (var (from, to) in SegmentValidator.Uncovered(task.AyahFrom, task.AyahTo, sameSurah.Select(x => (x.AyahFrom, x.AyahTo))))
        {
            _context.MemorizedSegments.Add(new MemorizedSegment
            {
                StudentId = studentId,
                SurahId = task.SurahId,
                AyahFrom = from,
                AyahTo = to,
                Source = SegmentSource.Task,
                MemorizedAt = now,
                EaseFactor = Sm2.InitialEaseFactor,
                IntervalDays = 1,
                // Upravo je proučeno učitelju, pa se računa kao prvo ponavljanje: sljedeće sutra.
                LastRevisedAt = now,
                NextDueDate = _clock.Today.AddDays(1),
            });
        }
    }

    public async Task ApplyReturnedTaskAsync(PlanTask task, int studentId, int grade, CancellationToken ct = default)
    {
        // Uz ocjenu 3 ili više razmak ostaje isti dok zadatak ne bude odobren.
        if (task.Type != TaskType.Revision || grade >= Sm2.PassingGrade)
            return;
        foreach (var segment in TakeRevisedParts(task, await LoadSurahAsync(task, studentId, ct)))
            Sm2.ApplyReturned(segment, grade, _clock.Today);
    }

    private Task<List<MemorizedSegment>> LoadSurahAsync(PlanTask task, int studentId, CancellationToken ct) =>
        _context.MemorizedSegments.Where(x => x.StudentId == studentId && x.SurahId == task.SurahId).ToListAsync(ct);

    /// <summary>
    /// Naučeni dijelovi unutar raspona zadatka. Ako zadatak pokriva samo dio segmenta, segment se dijeli:
    /// ponovljeni ajeti dobijaju novi datum, a neponovljeni ostaju poseban segment sa starim (npr. 1–20 iz 1–100 → 1–20 i 21–100).
    /// </summary>
    private List<MemorizedSegment> TakeRevisedParts(PlanTask task, List<MemorizedSegment> sameSurah)
    {
        var revised = sameSurah.Where(x => SegmentValidator.Overlaps(x.AyahFrom, x.AyahTo, task.AyahFrom, task.AyahTo)).ToList();
        foreach (var segment in revised)
        {
            foreach (var (from, to) in SegmentValidator.Uncovered(segment.AyahFrom, segment.AyahTo, [(task.AyahFrom, task.AyahTo)]))
            {
                _context.MemorizedSegments.Add(new MemorizedSegment
                {
                    StudentId = segment.StudentId,
                    SurahId = segment.SurahId,
                    AyahFrom = from,
                    AyahTo = to,
                    Source = segment.Source,
                    MemorizedAt = segment.MemorizedAt,
                    EaseFactor = segment.EaseFactor,
                    IntervalDays = segment.IntervalDays,
                    LastRevisedAt = segment.LastRevisedAt,
                    NextDueDate = segment.NextDueDate,
                });
            }
            segment.AyahFrom = Math.Max(segment.AyahFrom, task.AyahFrom);
            segment.AyahTo = Math.Min(segment.AyahTo, task.AyahTo);
        }
        return revised;
    }
}
