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

public interface IEnrollmentService
{
    Task<PagedResult<EnrollmentResponse>> GetPagedAsync(EnrollmentSearchObject search, CancellationToken ct = default);
    Task<EnrollmentResponse> GetByIdAsync(int id, CancellationToken ct = default);
    /// <summary>Zadnji zahtjev prijavljenog učenika (stanje upisa na mobilnoj).</summary>
    Task<EnrollmentResponse> GetMyLatestAsync(CancellationToken ct = default);

    Task<EnrollmentResponse> CreateAsync(EnrollmentInsertRequest request, CancellationToken ct = default);
    Task<EnrollmentResponse> CancelAsync(int id, CancellationToken ct = default);
    Task<EnrollmentResponse> ApproveAsync(int id, EnrollmentApproveRequest request, CancellationToken ct = default);
    Task<EnrollmentResponse> RejectAsync(int id, ReasonRequest request, CancellationToken ct = default);
    Task<EnrollmentResponse> CompleteAsync(int id, ReasonRequest request, CancellationToken ct = default);
}

/// <summary>
/// Zahtjev za upis: Pending → Confirmed (odobri + dodijeli učitelja) / Rejected (razlog) / Cancelled (učenik povukao);
/// Confirmed → Completed (završeno članstvo). Prelaze provjerava centralna state machine.
/// </summary>
public class EnrollmentService : IEnrollmentService
{
    private readonly IrteqiDbContext _context;
    private readonly IAccessService _access;
    private readonly IStatusChangeService _statusChange;
    private readonly INotificationService _notifications;
    private readonly IMessagePublisher _publisher;
    private readonly AcademyClock _clock;
    private readonly IPlanArchiver _archiver;

    public EnrollmentService(IrteqiDbContext context, IAccessService access, IStatusChangeService statusChange,
        INotificationService notifications, IMessagePublisher publisher, AcademyClock clock, IPlanArchiver archiver)
    {
        _context = context;
        _access = access;
        _statusChange = statusChange;
        _notifications = notifications;
        _publisher = publisher;
        _clock = clock;
        _archiver = archiver;
    }

    private static readonly Expression<Func<EnrollmentRequest, EnrollmentResponse>> ToResponse = x => new EnrollmentResponse
    {
        Id = x.Id,
        StudentId = x.StudentId,
        StudentName = x.Student.FirstName + " " + x.Student.LastName,
        StudentImagePath = x.Student.ImagePath,
        StudentEmail = x.Student.Email,
        CityName = x.Student.City!.Name,
        Status = x.Status,
        Note = x.Note,
        CreatedAt = x.CreatedAt,
        DecidedAt = x.DecidedAt,
        DecidedByName = x.DecidedBy == null ? null : x.DecidedBy.FirstName + " " + x.DecidedBy.LastName,
        AssignedTeacherId = x.AssignedTeacherId,
        AssignedTeacherName = x.AssignedTeacher == null ? null : x.AssignedTeacher.FirstName + " " + x.AssignedTeacher.LastName,
        AssignedTeacherImagePath = x.AssignedTeacher == null ? null : x.AssignedTeacher.ImagePath,
        RejectionReason = x.RejectionReason,
        Profile = x.Student.StudentProfile == null ? null : new StudentProfileResponse
        {
            DateOfBirth = x.Student.StudentProfile.DateOfBirth,
            LevelId = x.Student.StudentProfile.LevelId,
            LevelName = x.Student.StudentProfile.Level.Name,
            Goal = x.Student.StudentProfile.Goal,
            GoalNote = x.Student.StudentProfile.GoalNote,
            DailyMinutes = x.Student.StudentProfile.DailyMinutes,
        },
        PriorSegments = x.PriorSegments.OrderBy(s => s.SurahId).ThenBy(s => s.AyahFrom).Select(s => new SegmentResponse
        {
            Id = s.Id,
            SurahId = s.SurahId,
            SurahName = s.Surah.NameBosnian,
            AyahFrom = s.AyahFrom,
            AyahTo = s.AyahTo,
        }).ToList(),
    };

    public async Task<PagedResult<EnrollmentResponse>> GetPagedAsync(EnrollmentSearchObject search, CancellationToken ct = default)
    {
        var query = _context.EnrollmentRequests.AsNoTracking();
        if (!string.IsNullOrWhiteSpace(search.Text))
            query = query.Where(x => (x.Student.FirstName + " " + x.Student.LastName).Contains(search.Text));
        if (search.Status.HasValue)
            query = query.Where(x => x.Status == search.Status);
        // Od–do su datumi u vremenu akademije (oba uključena); u bazi je UTC.
        if (search.From is { } from)
        {
            var start = _clock.StartOfDayUtc(from);
            query = query.Where(x => x.CreatedAt >= start);
        }
        if (search.To is { } to)
        {
            var end = _clock.StartOfDayUtc(to.AddDays(1));
            query = query.Where(x => x.CreatedAt < end);
        }

        // Zahtjevi na čekanju prvi, zatim najnoviji.
        query = query.OrderBy(x => x.Status == EnrollmentStatus.Pending ? 0 : 1).ThenByDescending(x => x.CreatedAt);
        return await query.Select(ToResponse).ToPagedResultAsync(search, ct);
    }

    public async Task<EnrollmentResponse> GetByIdAsync(int id, CancellationToken ct = default)
    {
        var response = await _context.EnrollmentRequests.AsNoTracking().Where(x => x.Id == id).Select(ToResponse).FirstOrDefaultAsync(ct)
            ?? throw new NotFoundException("Zahtjev za upis ne postoji.");
        await _access.EnsureCanViewStudentAsync(response.StudentId, ct);
        return response;
    }

    public async Task<EnrollmentResponse> GetMyLatestAsync(CancellationToken ct = default) =>
        await _context.EnrollmentRequests.AsNoTracking()
            .Where(x => x.StudentId == _access.CurrentUserId)
            .OrderByDescending(x => x.CreatedAt)
            .Select(ToResponse)
            .FirstOrDefaultAsync(ct)
        ?? throw new NotFoundException("Još niste podnijeli zahtjev za upis.");

    public async Task<EnrollmentResponse> CreateAsync(EnrollmentInsertRequest request, CancellationToken ct = default)
    {
        var studentId = _access.CurrentUserId;
        if (await _context.EnrollmentRequests.AnyAsync(x => x.StudentId == studentId &&
                (x.Status == EnrollmentStatus.Pending || x.Status == EnrollmentStatus.Confirmed), ct))
            throw new UserException("Već imate zahtjev za upis koji je na čekanju ili odobren.");

        var today = _clock.Today;
        if (request.DateOfBirth > today.AddYears(-5) || request.DateOfBirth < today.AddYears(-100))
            throw new UserException("Datum rođenja nije ispravan (učenik mora imati najmanje 5 godina).");
        if (request.Goal == StudyGoal.SelectedSurahs && string.IsNullOrWhiteSpace(request.GoalNote))
            throw new UserException("Upišite koje sure želite naučiti.", nameof(request.GoalNote));
        if (!await _context.Levels.AnyAsync(x => x.Id == request.LevelId, ct))
            throw new UserException("Odabrani nivo ne postoji.");
        if (!await _context.Cities.AnyAsync(x => x.Id == request.CityId, ct))
            throw new UserException("Odabrani grad ne postoji.");
        await ValidatePriorSegmentsAsync(request.PriorSegments, ct);

        // Profil, zahtjev i notifikacije administratorima snimaju se zajedno ili nikako.
        await using var transaction = await _context.Database.BeginTransactionAsync(ct);
        var student = await _context.Users.Include(x => x.StudentProfile).FirstAsync(x => x.Id == studentId, ct);
        student.CityId = request.CityId;
        student.StudentProfile ??= new StudentProfile { UserId = studentId };
        student.StudentProfile.DateOfBirth = request.DateOfBirth!.Value;
        student.StudentProfile.LevelId = request.LevelId;
        student.StudentProfile.Goal = request.Goal!.Value;
        student.StudentProfile.GoalNote = request.GoalNote;
        student.StudentProfile.DailyMinutes = request.DailyMinutes;

        var enrollment = new EnrollmentRequest
        {
            StudentId = studentId,
            Status = EnrollmentStatus.Pending,
            Note = request.Note,
            CreatedAt = DateTime.UtcNow,
            PriorSegments = request.PriorSegments.Select(s => new EnrollmentPriorSegment
            {
                SurahId = s.SurahId,
                AyahFrom = s.AyahFrom,
                AyahTo = s.AyahTo,
            }).ToList(),
        };
        _context.EnrollmentRequests.Add(enrollment);
        await _context.SaveChangesAsync(ct);

        await _notifications.AddForRoleAsync(Roles.Admin, "Novi zahtjev za upis",
            $"{student.FirstName} {student.LastName} je poslao/la zahtjev za upis.", NotificationType.Enrollment,
            AuditEntityType.Enrollment, enrollment.Id, ct);
        await _context.SaveChangesAsync(ct);
        await transaction.CommitAsync(ct);
        return await GetByIdAsync(enrollment.Id, ct);
    }

    public async Task<EnrollmentResponse> CancelAsync(int id, CancellationToken ct = default)
    {
        var enrollment = await _context.EnrollmentRequests.FindAsync([id], ct) ?? throw new NotFoundException("Zahtjev za upis ne postoji.");
        if (enrollment.StudentId != _access.CurrentUserId)
            throw new ForbiddenException();
        if (enrollment.Status != EnrollmentStatus.Pending)
            throw new UserException("Povući se može samo zahtjev koji je na čekanju.");

        _statusChange.Record(AuditEntityType.Enrollment, id, enrollment.Status, EnrollmentStatus.Cancelled, "Učenik je povukao zahtjev.");
        enrollment.Status = EnrollmentStatus.Cancelled;
        await _context.SaveChangesAsync(ct);
        return await GetByIdAsync(id, ct);
    }

    public async Task<EnrollmentResponse> ApproveAsync(int id, EnrollmentApproveRequest request, CancellationToken ct = default)
    {
        // Serializable: dva administratora koji istovremeno odobravaju ne mogu prekoračiti kapacitet učitelja,
        // jer brojanje učenika zaključava raspon u indeksu (AssignedTeacherId, Status) do kraja transakcije.
        await using var transaction = await _context.Database.BeginTransactionAsync(IsolationLevel.Serializable, ct);

        var enrollment = await _context.EnrollmentRequests.Include(x => x.PriorSegments).Include(x => x.Student)
            .FirstOrDefaultAsync(x => x.Id == id, ct) ?? throw new NotFoundException("Zahtjev za upis ne postoji.");
        StatusTransitions.EnsureAllowed(enrollment.Status, EnrollmentStatus.Confirmed);

        var teacher = await _context.Users.Include(x => x.TeacherProfile)
            .FirstOrDefaultAsync(x => x.Id == request.TeacherId && x.IsActive && !x.IsBlocked && x.TeacherProfile != null, ct)
            ?? throw new UserException("Odabrani učitelj ne postoji ili nije aktivan.");
        var activeStudents = await _context.EnrollmentRequests.CountAsync(x =>
            x.AssignedTeacherId == teacher.Id && x.Status == EnrollmentStatus.Confirmed, ct);
        if (activeStudents >= teacher.TeacherProfile!.MaxStudents)
            throw new UserException("Učitelj je popunio kapacitet.");

        _statusChange.Record(AuditEntityType.Enrollment, id, enrollment.Status, EnrollmentStatus.Confirmed,
            $"Dodijeljen učitelj: {teacher.FirstName} {teacher.LastName}");
        enrollment.Status = EnrollmentStatus.Confirmed;
        enrollment.AssignedTeacherId = teacher.Id;
        enrollment.DecidedById = _access.CurrentUserId;
        enrollment.DecidedAt = DateTime.UtcNow;

        // Prijavljeno naučeno gradivo postaje polazno stanje za ponavljanje (još bez ponavljanja → cold start).
        // Kod ponovnog upisa preskaču se ajeti koji su već evidentirani, da se ne broje dvaput.
        var known = await _context.MemorizedSegments.Where(x => x.StudentId == enrollment.StudentId).ToListAsync(ct);
        foreach (var (surahId, from, to) in enrollment.PriorSegments.SelectMany(s => WithoutKnown(s, known)))
        {
            _context.MemorizedSegments.Add(new MemorizedSegment
            {
                StudentId = enrollment.StudentId,
                SurahId = surahId,
                AyahFrom = from,
                AyahTo = to,
                Source = SegmentSource.SelfReported,
                MemorizedAt = enrollment.CreatedAt,
                EaseFactor = 2.5m,
                IntervalDays = 1,
            });
        }

        var teacherName = $"{teacher.FirstName} {teacher.LastName}";
        var studentName = $"{enrollment.Student.FirstName} {enrollment.Student.LastName}";
        _notifications.Add(enrollment.StudentId, "Upis je odobren", $"Vaš učitelj je {teacherName}.",
            NotificationType.Enrollment, AuditEntityType.Enrollment, id);
        _notifications.Add(teacher.Id, "Novi učenik", $"Dodijeljen vam je učenik {studentName}.",
            NotificationType.Enrollment, AuditEntityType.Enrollment, id);

        await _context.SaveChangesAsync(ct);
        await transaction.CommitAsync(ct);

        await _publisher.PublishAsync(new EnrollmentDecided
        {
            Email = enrollment.Student.Email, StudentName = studentName, Approved = true, TeacherName = teacherName,
        }, ct);
        return await GetByIdAsync(id, ct);
    }

    public async Task<EnrollmentResponse> RejectAsync(int id, ReasonRequest request, CancellationToken ct = default)
    {
        var enrollment = await _context.EnrollmentRequests.Include(x => x.Student)
            .FirstOrDefaultAsync(x => x.Id == id, ct) ?? throw new NotFoundException("Zahtjev za upis ne postoji.");

        _statusChange.Record(AuditEntityType.Enrollment, id, enrollment.Status, EnrollmentStatus.Rejected, request.Reason);
        enrollment.Status = EnrollmentStatus.Rejected;
        enrollment.RejectionReason = request.Reason;
        enrollment.DecidedById = _access.CurrentUserId;
        enrollment.DecidedAt = DateTime.UtcNow;
        _notifications.Add(enrollment.StudentId, "Upis je odbijen", $"Razlog: {request.Reason}",
            NotificationType.Enrollment, AuditEntityType.Enrollment, id);
        await _context.SaveChangesAsync(ct);

        await _publisher.PublishAsync(new EnrollmentDecided
        {
            Email = enrollment.Student.Email,
            StudentName = $"{enrollment.Student.FirstName} {enrollment.Student.LastName}",
            Approved = false,
            Reason = request.Reason,
        }, ct);
        return await GetByIdAsync(id, ct);
    }

    public async Task<EnrollmentResponse> CompleteAsync(int id, ReasonRequest request, CancellationToken ct = default)
    {
        await using var transaction = await _context.Database.BeginTransactionAsync(ct);
        var enrollment = await _context.EnrollmentRequests.Include(x => x.Student).Include(x => x.AssignedTeacher)
            .FirstOrDefaultAsync(x => x.Id == id, ct) ?? throw new NotFoundException("Zahtjev za upis ne postoji.");

        // Predan zadatak se ne može otkazati, a poslije završetka članstva ga učitelj više ne bi mogao ocijeniti.
        if (await _context.PlanTasks.AnyAsync(x => x.Plan.StudentId == enrollment.StudentId && !x.Plan.IsArchived &&
                x.Status == PlanTaskStatus.Submitted, ct))
            throw new UserException("Učenik ima predaju koja čeka pregled. Članstvo se može završiti kad je učitelj ocijeni.");

        _statusChange.Record(AuditEntityType.Enrollment, id, enrollment.Status, EnrollmentStatus.Completed, request.Reason);
        enrollment.Status = EnrollmentStatus.Completed;

        // Završetkom članstva aktivni plan se arhivira, a otvoreni zadaci i budući termini otkazuju.
        const string reason = "Završeno članstvo u akademiji.";
        var student = enrollment.Student;
        var teacher = enrollment.AssignedTeacher!;
        var cancelledTasks = await _archiver.ArchiveActivePlanAsync(enrollment.StudentId, reason, ct);
        var openAppointments = await _context.Appointments.Include(x => x.AppointmentType)
            .Where(x => x.StudentId == enrollment.StudentId && x.StartAt > DateTime.UtcNow &&
                        (x.Status == AppointmentStatus.Pending || x.Status == AppointmentStatus.Confirmed))
            .ToListAsync(ct);
        foreach (var a in openAppointments)
        {
            _statusChange.Record(AuditEntityType.Appointment, a.Id, a.Status, AppointmentStatus.Cancelled, reason);
            a.Status = AppointmentStatus.Cancelled;
            a.CancelReason = reason;
            foreach (var userId in new[] { student.Id, teacher.Id })
                _notifications.Add(userId, "Termin: Otkazano", $"{a.AppointmentType.Name}, {_clock.Format(a.StartAt)}: otkazano. Razlog: {reason}",
                    NotificationType.Appointment, AuditEntityType.Appointment, a.Id);
        }

        _notifications.Add(student.Id, "Članstvo je završeno", request.Reason,
            NotificationType.Enrollment, AuditEntityType.Enrollment, id);
        _notifications.Add(teacher.Id, "Članstvo je završeno", $"{student.FirstName} {student.LastName}: {request.Reason}",
            NotificationType.Enrollment, AuditEntityType.Enrollment, id);
        await _context.SaveChangesAsync(ct);
        await transaction.CommitAsync(ct);

        foreach (var message in cancelledTasks)
            await _publisher.PublishAsync(message, ct);
        foreach (var a in openAppointments)
            foreach (var user in new[] { student, teacher })
                await _publisher.PublishAsync(new AppointmentStatusChanged
                {
                    Email = user.Email,
                    RecipientName = $"{user.FirstName} {user.LastName}",
                    AppointmentType = a.AppointmentType.Name,
                    When = _clock.Format(a.StartAt),
                    NewStatus = StatusNames.Of(AppointmentStatus.Cancelled),
                    Reason = reason,
                }, ct);
        return await GetByIdAsync(id, ct);
    }

    /// <summary>Dijelovi prijavljenog raspona koji još nisu u naučenom gradivu (npr. 1–10 bez 4–6 → 1–3 i 7–10).</summary>
    private static IEnumerable<(int SurahId, int From, int To)> WithoutKnown(EnrollmentPriorSegment reported, List<MemorizedSegment> known)
    {
        var from = reported.AyahFrom;
        foreach (var segment in known.Where(x => x.SurahId == reported.SurahId).OrderBy(x => x.AyahFrom))
        {
            if (segment.AyahFrom > from)
                yield return (reported.SurahId, from, Math.Min(segment.AyahFrom - 1, reported.AyahTo));
            from = Math.Max(from, segment.AyahTo + 1);
            if (from > reported.AyahTo)
                yield break;
        }
        yield return (reported.SurahId, from, reported.AyahTo);
    }

    private async Task ValidatePriorSegmentsAsync(List<SegmentRequest> segments, CancellationToken ct)
    {
        if (segments.Count > 200)
            throw new UserException("Moguće je prijaviti najviše 200 stavki naučenog gradiva.");
        var surahIds = segments.Select(s => s.SurahId).Distinct().ToList();
        var surahs = await _context.Surahs.AsNoTracking().Where(x => surahIds.Contains(x.Id)).ToDictionaryAsync(x => x.Id, ct);
        foreach (var s in segments)
        {
            if (!surahs.TryGetValue(s.SurahId, out var surah))
                throw new UserException("Odabrana sura ne postoji.");
            SegmentValidator.EnsureInSurah(surah, s.AyahFrom, s.AyahTo);
        }

        // Iste sure ne smiju imati preklapajuće raspone (inače bi se ajeti brojali dvaput).
        foreach (var group in segments.GroupBy(s => s.SurahId))
        {
            var ordered = group.OrderBy(s => s.AyahFrom).ToList();
            for (var i = 1; i < ordered.Count; i++)
                if (ordered[i].AyahFrom <= ordered[i - 1].AyahTo)
                    throw new UserException("Prijavljeni rasponi iste sure se preklapaju. Spojite ih u jednu stavku.");
        }
    }
}
