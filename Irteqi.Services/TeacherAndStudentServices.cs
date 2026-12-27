using Irteqi.Model;
using Irteqi.Model.Enums;
using Irteqi.Model.Exceptions;
using Irteqi.Model.Responses;
using Irteqi.Model.SearchObjects;
using Irteqi.Services.BaseServices;
using Irteqi.Services.Database;
using Microsoft.EntityFrameworkCore;

namespace Irteqi.Services;

public interface ITeacherService
{
    /// <summary>Aktivni učitelji sa popunjenošću (dodjela pri odobrenju upisa i lista „O akademiji“).</summary>
    Task<PagedResult<TeacherResponse>> GetPagedAsync(TeacherSearchObject search, CancellationToken ct = default);
}

public class TeacherService : ITeacherService
{
    private readonly IrteqiDbContext _context;

    public TeacherService(IrteqiDbContext context)
    {
        _context = context;
    }

    public Task<PagedResult<TeacherResponse>> GetPagedAsync(TeacherSearchObject search, CancellationToken ct = default)
    {
        var query = _context.Users.AsNoTracking().Where(x => x.TeacherProfile != null && x.IsActive && !x.IsBlocked);
        if (!string.IsNullOrWhiteSpace(search.Text))
            query = query.Where(x => (x.FirstName + " " + x.LastName).Contains(search.Text));

        return query.OrderBy(x => x.LastName).ThenBy(x => x.FirstName).ThenBy(x => x.Id)
            .Select(x => new TeacherResponse
            {
                Id = x.Id,
                FullName = x.FirstName + " " + x.LastName,
                ImagePath = x.ImagePath,
                Qualification = x.TeacherProfile!.Qualification,
                Bio = x.TeacherProfile.Bio,
                MaxStudents = x.TeacherProfile.MaxStudents,
                ActiveStudents = _context.EnrollmentRequests.Count(e => e.AssignedTeacherId == x.Id && e.Status == EnrollmentStatus.Confirmed),
            })
            .ToPagedResultAsync(search, ct);
    }
}

public interface IStudentService
{
    /// <summary>„Moji učenici“ (učitelj vidi svoje, administrator sve upisane učenike).</summary>
    Task<PagedResult<StudentOverviewResponse>> GetPagedAsync(StudentSearchObject search, CancellationToken ct = default);
    Task<StudentOverviewResponse> GetByIdAsync(int studentId, CancellationToken ct = default);
}

public class StudentService : IStudentService
{
    /// <summary>Ukupan broj ajeta u Kur'anu (za procenat naučenog).</summary>
    public const int TotalAyahs = 6236;

    private readonly IrteqiDbContext _context;
    private readonly IAccessService _access;
    private readonly AcademyClock _clock;

    public StudentService(IrteqiDbContext context, IAccessService access, AcademyClock clock)
    {
        _context = context;
        _access = access;
        _clock = clock;
    }

    public async Task<PagedResult<StudentOverviewResponse>> GetPagedAsync(StudentSearchObject search, CancellationToken ct = default)
    {
        var query = BuildQuery();
        if (!string.IsNullOrWhiteSpace(search.Text))
            query = query.Where(x => x.FullName.Contains(search.Text) || x.Username.Contains(search.Text));
        if (search.LevelId.HasValue)
            query = query.Where(x => x.LevelId == search.LevelId);
        if (search.InactiveOver7Days == true)
        {
            var limit = DateTime.UtcNow.AddDays(-7);
            query = query.Where(x => x.LastActivityAt == null || x.LastActivityAt < limit);
        }
        if (search.HasOverdueTasks == true)
            query = query.Where(x => x.OverdueTasks > 0);

        return await query.OrderBy(x => x.FullName).ThenBy(x => x.Id).ToPagedResultAsync(search, ct);
    }

    public async Task<StudentOverviewResponse> GetByIdAsync(int studentId, CancellationToken ct = default)
    {
        await _access.EnsureCanViewStudentAsync(studentId, ct);
        return await BuildQuery(onlyStudentId: studentId).FirstOrDefaultAsync(ct)
            ?? throw new NotFoundException("Učenik nema odobren upis.");
    }

    /// <summary>
    /// Jedan upit sa podupitima (bez N+1): za svakog upisanog učenika računa naučeno, zadnju aktivnost,
    /// prosječnu ocjenu u zadnjih 30 dana i broj otvorenih zadataka.
    /// </summary>
    private IQueryable<StudentOverviewResponse> BuildQuery(int? onlyStudentId = null)
    {
        var today = _clock.Today;
        var since30 = DateTime.UtcNow.AddDays(-30);

        var enrollments = _context.EnrollmentRequests.AsNoTracking().Where(e => e.Status == EnrollmentStatus.Confirmed);
        if (_access.IsTeacher && !_access.IsAdmin)
            enrollments = enrollments.Where(e => e.AssignedTeacherId == _access.CurrentUserId);
        if (onlyStudentId.HasValue)
            enrollments = enrollments.Where(e => e.StudentId == onlyStudentId);

        return enrollments.Select(e => new StudentOverviewResponse
        {
            Id = e.StudentId,
            FullName = e.Student.FirstName + " " + e.Student.LastName,
            Username = e.Student.Username,
            ImagePath = e.Student.ImagePath,
            LevelId = e.Student.StudentProfile!.LevelId,
            LevelName = e.Student.StudentProfile.Level.Name,
            Goal = e.Student.StudentProfile.Goal,
            GoalNote = e.Student.StudentProfile.GoalNote,
            DailyMinutes = e.Student.StudentProfile.DailyMinutes,
            DateOfBirth = e.Student.StudentProfile.DateOfBirth,
            CityName = e.Student.City!.Name,
            TeacherId = e.AssignedTeacherId,
            TeacherName = e.AssignedTeacher!.FirstName + " " + e.AssignedTeacher.LastName,
            EnrolledAt = e.DecidedAt ?? e.CreatedAt,
            MemorizedAyahs = _context.MemorizedSegments.Where(m => m.StudentId == e.StudentId).Sum(m => (int?)(m.AyahTo - m.AyahFrom + 1)) ?? 0,
            MemorizedPercent = Math.Round((_context.MemorizedSegments.Where(m => m.StudentId == e.StudentId)
                .Sum(m => (int?)(m.AyahTo - m.AyahFrom + 1)) ?? 0) * 100m / TotalAyahs, 1),
            LastActivityAt = _context.Submissions.Where(s => s.PlanTask.Plan.StudentId == e.StudentId).Max(s => (DateTime?)s.SubmittedAt),
            AverageGrade30Days = _context.Reviews
                .Where(r => r.Submission.PlanTask.Plan.StudentId == e.StudentId && r.ReviewedAt >= since30)
                .Average(r => (double?)r.Grade),
            OpenTasks = _context.PlanTasks.Count(t => t.Plan.StudentId == e.StudentId && !t.Plan.IsArchived &&
                (t.Status == PlanTaskStatus.Pending || t.Status == PlanTaskStatus.Submitted || t.Status == PlanTaskStatus.Returned)),
            OverdueTasks = _context.PlanTasks.Count(t => t.Plan.StudentId == e.StudentId && !t.Plan.IsArchived && t.DueDate < today &&
                (t.Status == PlanTaskStatus.Pending || t.Status == PlanTaskStatus.Returned)),
        });
    }
}
