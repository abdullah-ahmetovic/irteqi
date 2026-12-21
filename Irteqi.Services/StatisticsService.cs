using Irteqi.Model.Enums;
using Irteqi.Model.Responses;
using Irteqi.Services.Database;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Caching.Memory;

namespace Irteqi.Services;

public interface IStatisticsService
{
    Task<TeacherDashboardResponse> GetTeacherDashboardAsync(CancellationToken ct = default);
    Task<AdminDashboardResponse> GetAdminDashboardAsync(CancellationToken ct = default);
    Task<ProgressResponse> GetProgressAsync(int studentId, CancellationToken ct = default);
}

/// <summary>Brojke za dashboarde i napredak. Agregacije se rade u bazi (GroupBy), ne u memoriji.</summary>
public class StatisticsService : IStatisticsService
{
    private readonly IrteqiDbContext _context;
    private readonly IAccessService _access;
    private readonly AcademyClock _clock;
    private readonly IMemoryCache _cache;
    public const string SurahsCacheKey = "surahs";

    public StatisticsService(IrteqiDbContext context, IAccessService access, AcademyClock clock, IMemoryCache cache)
    {
        _context = context;
        _access = access;
        _clock = clock;
        _cache = cache;
    }

    public async Task<TeacherDashboardResponse> GetTeacherDashboardAsync(CancellationToken ct = default)
    {
        var teacherId = _access.CurrentUserId;
        var students = _context.EnrollmentRequests
            .Where(e => e.AssignedTeacherId == teacherId && e.Status == EnrollmentStatus.Confirmed)
            .Select(e => e.StudentId);

        var todayLocal = _clock.Today;
        var todayStart = _clock.ToUtc(todayLocal, TimeOnly.MinValue);
        var todayEnd = _clock.ToUtc(todayLocal.AddDays(1), TimeOnly.MinValue);
        var since = todayStart.AddDays(-13);

        var response = new TeacherDashboardResponse
        {
            PendingSubmissions = await _context.Submissions.CountAsync(s => students.Contains(s.PlanTask.Plan.StudentId) &&
                s.Review == null && s.PlanTask.Status == PlanTaskStatus.Submitted, ct),
            TodayAppointments = await _context.Appointments.CountAsync(a => a.TeacherId == teacherId && a.StartAt >= todayStart &&
                a.StartAt < todayEnd && a.Status != AppointmentStatus.Rejected && a.Status != AppointmentStatus.Cancelled, ct),
            ActiveStudents = await students.CountAsync(ct),
            OverdueTasks = await _context.PlanTasks.CountAsync(t => students.Contains(t.Plan.StudentId) && !t.Plan.IsArchived &&
                t.DueDate < todayLocal && (t.Status == PlanTaskStatus.Pending || t.Status == PlanTaskStatus.Returned), ct),
        };

        var submissions = await _context.Submissions.AsNoTracking()
            .Where(s => students.Contains(s.PlanTask.Plan.StudentId) && s.SubmittedAt >= since)
            .Select(s => new { s.SubmittedAt, Grade = s.Review == null ? (int?)null : s.Review.Grade })
            .ToListAsync(ct);
        var allGrades = submissions.Where(s => s.Grade.HasValue).Select(s => (double)s.Grade!.Value).ToList();
        response.AverageGrade = allGrades.Count == 0 ? null : Math.Round(allGrades.Average(), 2);
        for (var day = todayLocal.AddDays(-13); day <= todayLocal; day = day.AddDays(1))
        {
            var ofDay = submissions.Where(s => _clock.DateOf(s.SubmittedAt) == day).ToList();
            var grades = ofDay.Where(s => s.Grade.HasValue).Select(s => (double)s.Grade!.Value).ToList();
            response.Last14Days.Add(new DailyActivity
            {
                Date = day,
                Submissions = ofDay.Count,
                AverageGrade = grades.Count == 0 ? null : Math.Round(grades.Average(), 2),
            });
        }
        return response;
    }

    public async Task<AdminDashboardResponse> GetAdminDashboardAsync(CancellationToken ct = default)
    {
        var nowLocal = _clock.ToLocal(DateTime.UtcNow);
        var todayLocal = DateOnly.FromDateTime(nowLocal);
        var monday = todayLocal.AddDays(-(((int)todayLocal.DayOfWeek + 6) % 7));
        var weekStart = _clock.ToUtc(monday, TimeOnly.MinValue);
        var weekEnd = _clock.ToUtc(monday.AddDays(7), TimeOnly.MinValue);
        var firstMonth = new DateTime(nowLocal.Year, nowLocal.Month, 1).AddMonths(-11);

        var enrollments = await _context.EnrollmentRequests.GroupBy(e => e.Status)
            .Select(g => new { Status = g.Key, Count = g.Count() })
            .ToDictionaryAsync(x => x.Status, x => x.Count, ct);
        var response = new AdminDashboardResponse
        {
            ActiveStudents = enrollments.GetValueOrDefault(EnrollmentStatus.Confirmed),
            Teachers = await _context.TeacherProfiles.CountAsync(t => t.User.IsActive && !t.User.IsBlocked, ct),
            PendingEnrollments = enrollments.GetValueOrDefault(EnrollmentStatus.Pending),
            AppointmentsThisWeek = await _context.Appointments.CountAsync(a => a.StartAt >= weekStart && a.StartAt < weekEnd &&
                a.Status != AppointmentStatus.Rejected && a.Status != AppointmentStatus.Cancelled, ct),
        };

        // Odobreni upisi po mjesecu (zadnjih 12 mjeseci), grupisanje u bazi.
        var perMonth = await _context.EnrollmentRequests
            .Where(e => e.DecidedAt >= firstMonth && (e.Status == EnrollmentStatus.Confirmed || e.Status == EnrollmentStatus.Completed))
            .GroupBy(e => new { e.DecidedAt!.Value.Year, e.DecidedAt.Value.Month })
            .Select(g => new { g.Key.Year, g.Key.Month, Count = g.Count() })
            .ToListAsync(ct);
        for (var m = firstMonth; m <= nowLocal; m = m.AddMonths(1))
        {
            response.EnrollmentsPerMonth.Add(new MonthlyCount
            {
                Year = m.Year,
                Month = m.Month,
                Count = perMonth.FirstOrDefault(x => x.Year == m.Year && x.Month == m.Month)?.Count ?? 0,
            });
        }
        return response;
    }

    public async Task<ProgressResponse> GetProgressAsync(int studentId, CancellationToken ct = default)
    {
        await _access.EnsureCanViewStudentAsync(studentId, ct);

        // Naučeni ajeti po džuzu i po suri: ajet je naučen ako je unutar nekog segmenta učenika.
        var memorized = _context.Ayahs.Where(a => _context.MemorizedSegments.Any(s =>
            s.StudentId == studentId && s.SurahId == a.SurahId && a.NumberInSurah >= s.AyahFrom && a.NumberInSurah <= s.AyahTo));
        var byJuz = await memorized.GroupBy(a => a.JuzNumber).Select(g => new { Juz = g.Key, Count = g.Count() }).ToListAsync(ct);
        var bySurah = await memorized.GroupBy(a => a.SurahId).Select(g => new { SurahId = g.Key, Count = g.Count() }).ToListAsync(ct);

        var juzTotals = await GetJuzTotalsAsync(ct);
        var surahs = await GetSurahsAsync(ct);
        var total = byJuz.Sum(x => x.Count);

        var response = new ProgressResponse
        {
            MemorizedAyahs = total,
            MemorizedPercent = Math.Round(total * 100m / StudentService.TotalAyahs, 1),
            Juzs = juzTotals.Select(j =>
            {
                var done = byJuz.FirstOrDefault(x => x.Juz == j.Key)?.Count ?? 0;
                return new JuzProgress { Juz = j.Key, TotalAyahs = j.Value, MemorizedAyahs = done, Percent = Math.Round(done * 100m / j.Value, 1) };
            }).ToList(),
            Surahs = surahs.Select(s =>
            {
                var done = bySurah.FirstOrDefault(x => x.SurahId == s.Id)?.Count ?? 0;
                return new SurahProgress
                {
                    SurahId = s.Id, SurahName = s.NameBosnian, AyahCount = s.AyahCount, MemorizedAyahs = done,
                    Status = done == 0 ? "Nije započeta" : done == s.AyahCount ? "Naučena" : "Djelimično",
                };
            }).ToList(),
        };

        // Prosječna ocjena po sedmicama (zadnjih 8 sedmica).
        var todayLocal = _clock.Today;
        var thisMonday = todayLocal.AddDays(-(((int)todayLocal.DayOfWeek + 6) % 7));
        var firstMonday = thisMonday.AddDays(-7 * 7);
        var since = _clock.ToUtc(firstMonday, TimeOnly.MinValue);
        var reviews = await _context.Reviews.AsNoTracking()
            .Where(r => r.Submission.PlanTask.Plan.StudentId == studentId && r.ReviewedAt >= since)
            .Select(r => new { r.ReviewedAt, r.Grade })
            .ToListAsync(ct);
        for (var week = firstMonday; week <= thisMonday; week = week.AddDays(7))
        {
            var inWeek = reviews.Where(r =>
            {
                var d = _clock.DateOf(r.ReviewedAt);
                return d >= week && d < week.AddDays(7);
            }).ToList();
            response.WeeklyGrades.Add(new WeeklyGrade
            {
                WeekStart = week,
                Reviews = inWeek.Count,
                AverageGrade = inWeek.Count == 0 ? null : Math.Round(inWeek.Average(r => (double)r.Grade), 2),
            });
        }

        // Sura je završena ovog mjeseca ako je naučena cijela, a zadnji dio joj je dodan u tekućem mjesecu.
        var monthStart = _clock.StartOfDayUtc(new DateOnly(todayLocal.Year, todayLocal.Month, 1));
        var learnedThisMonth = await _context.MemorizedSegments
            .Where(s => s.StudentId == studentId && s.Source == SegmentSource.Task && s.MemorizedAt >= monthStart)
            .Select(s => s.SurahId).Distinct().ToListAsync(ct);
        response.SurahsCompletedThisMonth = response.Surahs.Count(s => s.MemorizedAyahs == s.AyahCount && learnedThisMonth.Contains(s.SurahId));

        var since30 = DateTime.UtcNow.AddDays(-30);
        response.MistakesByType = await _context.SubmissionMistakes
            .Where(m => m.Review.Submission.PlanTask.Plan.StudentId == studentId && m.Review.ReviewedAt >= since30)
            .GroupBy(m => new { m.MistakeTypeId, m.MistakeType.Name, m.MistakeType.ColorHex })
            .Select(g => new MistakeTypeCount { MistakeTypeId = g.Key.MistakeTypeId, Name = g.Key.Name, ColorHex = g.Key.ColorHex, Count = g.Count() })
            .OrderByDescending(x => x.Count)
            .ToListAsync(ct);
        return response;
    }

    // Kur'anski tekst se ne mijenja, pa se brojevi ajeta po džuzu i lista sura čuvaju u memoriji.
    private Task<Dictionary<int, int>> GetJuzTotalsAsync(CancellationToken ct) =>
        _cache.GetOrCreateAsync("juz-totals", _ =>
            _context.Ayahs.GroupBy(a => a.JuzNumber).Select(g => new { g.Key, Count = g.Count() })
                .OrderBy(x => x.Key).ToDictionaryAsync(x => x.Key, x => x.Count, ct))!;

    private async Task<List<Surah>> GetSurahsAsync(CancellationToken ct) =>
        (await _cache.GetOrCreateAsync(SurahsCacheKey, entry =>
        {
            entry.AbsoluteExpirationRelativeToNow = TimeSpan.FromMinutes(10); // bosanski nazivi se mogu urediti
            return _context.Surahs.AsNoTracking().OrderBy(s => s.Id).ToListAsync(ct);
        }))!;
}
