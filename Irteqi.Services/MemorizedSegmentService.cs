using Irteqi.Model;
using Irteqi.Model.Enums;
using Irteqi.Model.Exceptions;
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

    /// <summary>
    /// Posljedica odobrenog zadatka (poziva se u transakciji ocjenjivanja):
    /// novo gradivo dodaje ili proširuje naučeni segment, a ponavljanje ažurira SM-2 stanje segmenata koje pokriva.
    /// </summary>
    Task ApplyApprovedTaskAsync(PlanTask task, int studentId, int grade, CancellationToken ct = default);

    /// <summary>Vraćen zadatak ponavljanja: ocjena manja od 3 vraća razmak na jedan dan.</summary>
    Task ApplyReturnedTaskAsync(PlanTask task, int studentId, int grade, CancellationToken ct = default);
}

public class MemorizedSegmentService : IMemorizedSegmentService
{
    private readonly IrteqiDbContext _context;
    private readonly IAccessService _access;
    private readonly AcademyClock _clock;

    public MemorizedSegmentService(IrteqiDbContext context, IAccessService access, AcademyClock clock)
    {
        _context = context;
        _access = access;
        _clock = clock;
    }

    public async Task<PagedResult<MemorizedSegmentResponse>> GetPagedAsync(MemorizedSegmentSearchObject search, CancellationToken ct = default)
    {
        var studentId = _access.IsStudent ? _access.CurrentUserId : search.StudentId
            ?? throw new UserException("Odaberite učenika.");
        await _access.EnsureCanViewStudentAsync(studentId, ct);

        var query = _context.MemorizedSegments.AsNoTracking().Where(x => x.StudentId == studentId);
        if (search.SurahId.HasValue)
            query = query.Where(x => x.SurahId == search.SurahId);

        return await query.OrderBy(x => x.SurahId).ThenBy(x => x.AyahFrom)
            .Select(x => new MemorizedSegmentResponse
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
            })
            .ToPagedResultAsync(search, ct);
    }

    public async Task ApplyReturnedTaskAsync(PlanTask task, int studentId, int grade, CancellationToken ct = default)
    {
        if (task.Type != TaskType.Revision)
            return;
        var sameSurah = await _context.MemorizedSegments
            .Where(x => x.StudentId == studentId && x.SurahId == task.SurahId)
            .ToListAsync(ct);
        foreach (var segment in CoveredBy(task, sameSurah))
            Sm2.ApplyReturned(segment, grade, _clock.Today);
    }

    /// <summary>Segmenti na koje se odnosi zadatak ponavljanja: segment iz zadatka ili svi koje raspon pokriva.</summary>
    private static IEnumerable<MemorizedSegment> CoveredBy(PlanTask task, List<MemorizedSegment> sameSurah) =>
        task.MemorizedSegmentId.HasValue
            ? sameSurah.Where(x => x.Id == task.MemorizedSegmentId)
            : sameSurah.Where(x => SegmentValidator.Overlaps(x.AyahFrom, x.AyahTo, task.AyahFrom, task.AyahTo));

    public async Task ApplyApprovedTaskAsync(PlanTask task, int studentId, int grade, CancellationToken ct = default)
    {
        var now = DateTime.UtcNow;
        var sameSurah = await _context.MemorizedSegments
            .Where(x => x.StudentId == studentId && x.SurahId == task.SurahId)
            .OrderBy(x => x.AyahFrom)
            .ToListAsync(ct);

        if (task.Type == TaskType.Revision)
        {
            foreach (var segment in CoveredBy(task, sameSurah))
                Sm2.ApplyReview(segment, grade, now, _clock.Today);
            return;
        }

        // Novo gradivo: spaja se sa segmentima iste sure koji se preklapaju ili se nastavljaju (npr. 1–5 i 6–10 → 1–10).
        var touching = sameSurah.Where(x => x.AyahFrom <= task.AyahTo + 1 && task.AyahFrom <= x.AyahTo + 1).ToList();
        if (touching.Count == 0)
        {
            _context.MemorizedSegments.Add(new MemorizedSegment
            {
                StudentId = studentId,
                SurahId = task.SurahId,
                AyahFrom = task.AyahFrom,
                AyahTo = task.AyahTo,
                Source = SegmentSource.Task,
                MemorizedAt = now,
                EaseFactor = 2.5m,
                IntervalDays = 1,
                // Upravo je proučeno učitelju, pa se računa kao prvo ponavljanje: sljedeće sutra.
                LastRevisedAt = now,
                NextDueDate = _clock.Today.AddDays(1),
            });
            return;
        }

        // Prošireni segment dobija novi dio koji tek treba učvrstiti: razmak se vraća na 1 dan, EF ostaje najmanji od spojenih.
        var target = touching[0];
        target.AyahFrom = Math.Min(task.AyahFrom, touching.Min(x => x.AyahFrom));
        target.AyahTo = Math.Max(task.AyahTo, touching.Max(x => x.AyahTo));
        target.EaseFactor = touching.Min(x => x.EaseFactor);
        target.IntervalDays = 1;
        target.LastRevisedAt = now;
        target.NextDueDate = _clock.Today.AddDays(1);
        target.MemorizedAt = now;
        target.Source = SegmentSource.Task;

        // Ostali spojeni segmenti nestaju; zadaci koji su ih referencirali prelaze na spojeni segment.
        var merged = touching.Skip(1).ToList();
        if (merged.Count == 0)
            return;
        var mergedIds = merged.Select(x => x.Id).ToList();
        await _context.PlanTasks.Where(x => x.MemorizedSegmentId != null && mergedIds.Contains(x.MemorizedSegmentId.Value))
            .ExecuteUpdateAsync(s => s.SetProperty(x => x.MemorizedSegmentId, target.Id), ct);
        _context.MemorizedSegments.RemoveRange(merged);
    }
}
