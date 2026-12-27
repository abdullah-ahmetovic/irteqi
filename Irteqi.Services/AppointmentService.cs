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

public interface IAppointmentService
{
    Task<PagedResult<AppointmentResponse>> GetPagedAsync(AppointmentSearchObject search, CancellationToken ct = default);
    Task<AppointmentResponse> GetByIdAsync(int id, CancellationToken ct = default);
    /// <summary>Slobodni slotovi učiteljа prijavljenog učenika za dati dan (fiksni raspored akademije).</summary>
    Task<List<FreeSlotResponse>> GetFreeSlotsAsync(DateOnly date, int? appointmentTypeId, CancellationToken ct = default);
    Task<AppointmentResponse> CreateAsync(AppointmentInsertRequest request, CancellationToken ct = default);
    Task<AppointmentResponse> ConfirmAsync(int id, CancellationToken ct = default);
    Task<AppointmentResponse> RejectAsync(int id, ReasonRequest request, CancellationToken ct = default);
    Task<AppointmentResponse> CancelAsync(int id, ReasonRequest request, CancellationToken ct = default);
    Task<AppointmentResponse> CompleteAsync(int id, AppointmentCompleteRequest request, CancellationToken ct = default);
    /// <summary>Odbija zahtjeve na koje učitelj nije odgovorio do početka termina (poziva pozadinski posao).</summary>
    Task RejectExpiredAsync(CancellationToken ct = default);
}

/// <summary>
/// Termini preslušavanja i ispita: Pending → Confirmed / Rejected; Pending, Confirmed → Cancelled; Confirmed → Completed.
/// Termin mora odgovarati slotu iz fiksnog rasporeda akademije i ne smije se preklapati ni kod učitelja ni kod učenika.
/// </summary>
public class AppointmentService : IAppointmentService
{
    public static readonly TimeSpan MinLeadTime = TimeSpan.FromHours(2);
    public const int MaxDaysAhead = 30;
    public const int MaxActivePerStudent = 2;

    private readonly IrteqiDbContext _context;
    private readonly IAccessService _access;
    private readonly IStatusChangeService _statusChange;
    private readonly INotificationService _notifications;
    private readonly IMessagePublisher _publisher;
    private readonly AcademyClock _clock;

    public AppointmentService(IrteqiDbContext context, IAccessService access, IStatusChangeService statusChange,
        INotificationService notifications, IMessagePublisher publisher, AcademyClock clock)
    {
        _context = context;
        _access = access;
        _statusChange = statusChange;
        _notifications = notifications;
        _publisher = publisher;
        _clock = clock;
    }

    private Expression<Func<Appointment, AppointmentResponse>> ToResponse(DateTime cancelLimit) => x => new AppointmentResponse
    {
        Id = x.Id,
        StudentId = x.StudentId,
        StudentName = x.Student.FirstName + " " + x.Student.LastName,
        StudentImagePath = x.Student.ImagePath,
        TeacherId = x.TeacherId,
        TeacherName = x.Teacher.FirstName + " " + x.Teacher.LastName,
        TeacherImagePath = x.Teacher.ImagePath,
        AppointmentTypeId = x.AppointmentTypeId,
        AppointmentTypeName = x.AppointmentType.Name,
        StartAt = x.StartAt,
        EndAt = x.EndAt,
        Status = x.Status,
        StudentNote = x.StudentNote,
        TeacherNote = x.TeacherNote,
        CancelReason = x.CancelReason,
        CancelledById = _context.StatusChangeLogs
            .Where(l => l.EntityType == AuditEntityType.Appointment && l.EntityId == x.Id && l.ToStatus == (int)AppointmentStatus.Cancelled)
            .Select(l => l.ChangedById).FirstOrDefault(),
        CreatedAt = x.CreatedAt,
        CanStudentCancel = (x.Status == AppointmentStatus.Pending || x.Status == AppointmentStatus.Confirmed) && x.StartAt > cancelLimit,
    };

    public async Task<PagedResult<AppointmentResponse>> GetPagedAsync(AppointmentSearchObject search, CancellationToken ct = default)
    {
        var now = DateTime.UtcNow;
        var query = VisibleAppointments();
        if (search.Status.HasValue)
            query = query.Where(x => x.Status == search.Status);
        if (search.OnlyActive)
            query = query.Where(x => x.Status == AppointmentStatus.Pending || x.Status == AppointmentStatus.Confirmed);
        if (search.AppointmentTypeId.HasValue)
            query = query.Where(x => x.AppointmentTypeId == search.AppointmentTypeId);
        if (search.StudentId.HasValue)
            query = query.Where(x => x.StudentId == search.StudentId);
        if (search.TeacherId.HasValue)
            query = query.Where(x => x.TeacherId == search.TeacherId);
        // Od–do su datumi u vremenu akademije (oba uključena); u bazi je UTC.
        if (search.From is { } from)
        {
            var start = _clock.StartOfDayUtc(from);
            query = query.Where(x => x.StartAt >= start);
        }
        if (search.To is { } to)
        {
            var end = _clock.StartOfDayUtc(to.AddDays(1));
            query = query.Where(x => x.StartAt < end);
        }

        var ordered = search.Upcoming switch
        {
            true => query.Where(x => x.EndAt >= now).OrderBy(x => x.StartAt),
            false => query.Where(x => x.EndAt < now).OrderByDescending(x => x.StartAt),
            _ => search.NewestFirst ? query.OrderByDescending(x => x.StartAt) : query.OrderBy(x => x.StartAt),
        };
        // Više termina može početi u isto vrijeme, pa Id daje jednoznačan redoslijed za stranice.
        return await ordered.ThenBy(x => x.Id).Select(ToResponse(now + MinLeadTime)).ToPagedResultAsync(search, ct);
    }

    public async Task<AppointmentResponse> GetByIdAsync(int id, CancellationToken ct = default) =>
        await VisibleAppointments().Where(x => x.Id == id).Select(ToResponse(DateTime.UtcNow + MinLeadTime)).FirstOrDefaultAsync(ct)
        ?? throw new NotFoundException("Termin ne postoji ili vam nije dostupan.");

    public async Task<List<FreeSlotResponse>> GetFreeSlotsAsync(DateOnly date, int? appointmentTypeId, CancellationToken ct = default)
    {
        var studentId = _access.CurrentUserId;
        var enrollment = await _access.GetActiveEnrollmentAsync(studentId, ct)
            ?? throw new ForbiddenException("Plan i termini su dostupni nakon što administrator odobri upis.");
        var teacherId = enrollment.AssignedTeacherId!.Value;

        var now = DateTime.UtcNow;
        var minutes = appointmentTypeId is null ? 0 : (await GetTypeAsync(appointmentTypeId.Value, ct)).DefaultMinutes;
        var candidates = await GenerateSlotsAsync(date, minutes, ct);
        candidates = candidates.Where(s => s.StartAt >= now + MinLeadTime && s.StartAt <= now.AddDays(MaxDaysAhead)).ToList();
        if (candidates.Count == 0)
            return candidates;

        var dayStart = candidates.Min(s => s.StartAt);
        var dayEnd = candidates.Max(s => s.EndAt);
        var busy = await _context.Appointments.AsNoTracking()
            .Where(a => (a.TeacherId == teacherId || a.StudentId == studentId) &&
                        (a.Status == AppointmentStatus.Pending || a.Status == AppointmentStatus.Confirmed) &&
                        a.StartAt < dayEnd && dayStart < a.EndAt)
            .Select(a => new { a.StartAt, a.EndAt })
            .ToListAsync(ct);

        // Zauzeti slotovi se ne prikazuju.
        return candidates.Where(s => !busy.Any(b => b.StartAt < s.EndAt && s.StartAt < b.EndAt)).ToList();
    }

    public async Task<AppointmentResponse> CreateAsync(AppointmentInsertRequest request, CancellationToken ct = default)
    {
        var studentId = _access.CurrentUserId;
        var startAt = DateTime.SpecifyKind(request.StartAt!.Value.ToUniversalTime(), DateTimeKind.Utc);
        var now = DateTime.UtcNow;
        if (startAt < now + MinLeadTime)
            throw new UserException("Termin se zakazuje najmanje 2 sata unaprijed.");
        if (startAt > now.AddDays(MaxDaysAhead))
            throw new UserException("Termin se može zakazati najviše 30 dana unaprijed.");

        var type = await GetTypeAsync(request.AppointmentTypeId, ct);

        // Termin mora biti tačno jedan od slotova iz rasporeda akademije za taj dan.
        var localDate = _clock.DateOf(startAt);
        var slot = (await GenerateSlotsAsync(localDate, type.DefaultMinutes, ct)).FirstOrDefault(s => s.StartAt == startAt)
            ?? throw new UserException("Odabrano vrijeme ne odgovara rasporedu termina akademije.");

        // Serializable: dva istovremena zahtjeva za isti slot ne mogu oba proći provjeru preklapanja.
        await using var transaction = await _context.Database.BeginTransactionAsync(IsolationLevel.Serializable, ct);
        var enrollment = await _context.EnrollmentRequests.Include(x => x.AssignedTeacher).Include(x => x.Student)
            .FirstOrDefaultAsync(x => x.StudentId == studentId && x.Status == EnrollmentStatus.Confirmed, ct)
            ?? throw new ForbiddenException("Plan i termini su dostupni nakon što administrator odobri upis.");
        var teacherId = enrollment.AssignedTeacherId!.Value;

        var active = await _context.Appointments.CountAsync(a => a.StudentId == studentId && a.StartAt > now &&
            (a.Status == AppointmentStatus.Pending || a.Status == AppointmentStatus.Confirmed), ct);
        if (active >= MaxActivePerStudent)
            throw new UserException($"Možete imati najviše {MaxActivePerStudent} aktivna termina unaprijed.");

        var overlaps = await _context.Appointments.Where(a =>
                (a.Status == AppointmentStatus.Pending || a.Status == AppointmentStatus.Confirmed) &&
                a.StartAt < slot.EndAt && startAt < a.EndAt)
            .Select(a => new { a.TeacherId, a.StudentId })
            .ToListAsync(ct);
        if (overlaps.Any(a => a.TeacherId == teacherId))
            throw new UserException("Ovaj termin je u međuvremenu zauzet. Odaberite drugi.");
        if (overlaps.Any(a => a.StudentId == studentId))
            throw new UserException("U to vrijeme već imate zakazan termin.");

        var appointment = new Appointment
        {
            StudentId = studentId,
            TeacherId = teacherId,
            AppointmentTypeId = type.Id,
            ScheduleSlotId = slot.ScheduleSlotId,
            StartAt = startAt,
            EndAt = slot.EndAt,
            Status = AppointmentStatus.Pending,
            StudentNote = request.StudentNote,
            CreatedAt = now,
        };
        _context.Appointments.Add(appointment);
        await _context.SaveChangesAsync(ct);

        var studentName = $"{enrollment.Student.FirstName} {enrollment.Student.LastName}";
        var when = _clock.Format(startAt);
        _notifications.Add(teacherId, "Novi zahtjev za termin", $"{studentName}: {type.Name}, {when}.",
            NotificationType.Appointment, AuditEntityType.Appointment, appointment.Id);
        await _context.SaveChangesAsync(ct);
        await transaction.CommitAsync(ct);

        await _publisher.PublishAsync(new AppointmentRequested
        {
            Email = enrollment.AssignedTeacher!.Email,
            TeacherName = $"{enrollment.AssignedTeacher.FirstName} {enrollment.AssignedTeacher.LastName}",
            StudentName = studentName,
            AppointmentType = type.Name,
            When = when,
            StudentNote = request.StudentNote,
        }, ct);
        return await GetByIdAsync(appointment.Id, ct);
    }

    public async Task<AppointmentResponse> ConfirmAsync(int id, CancellationToken ct = default)
    {
        var a = await LoadAsync(id, ct);
        EnsureOwnTeacher(a);
        if (a.StartAt <= DateTime.UtcNow)
            throw new UserException("Termin koji je već počeo ne može se potvrditi.");
        await ChangeAsync(a, AppointmentStatus.Confirmed, null, notifyStudent: true, notifyTeacher: false, ct, "Učitelj je potvrdio termin.");
        return await GetByIdAsync(id, ct);
    }

    public async Task<AppointmentResponse> RejectAsync(int id, ReasonRequest request, CancellationToken ct = default)
    {
        var a = await LoadAsync(id, ct);
        EnsureOwnTeacher(a);
        a.CancelReason = request.Reason;
        await ChangeAsync(a, AppointmentStatus.Rejected, request.Reason, notifyStudent: true, notifyTeacher: false, ct);
        return await GetByIdAsync(id, ct);
    }

    public async Task<AppointmentResponse> CancelAsync(int id, ReasonRequest request, CancellationToken ct = default)
    {
        var a = await LoadAsync(id, ct);
        bool notifyStudent, notifyTeacher;
        if (_access.IsStudent)
        {
            if (a.StudentId != _access.CurrentUserId)
                throw new ForbiddenException();
            if (a.StartAt < DateTime.UtcNow + MinLeadTime)
                throw new UserException("Otkazivanje je moguće najkasnije 2 sata prije termina.");
            (notifyStudent, notifyTeacher) = (false, true);
        }
        else if (_access.IsAdmin)
        {
            (notifyStudent, notifyTeacher) = (true, true);
        }
        else
        {
            EnsureOwnTeacher(a);
            (notifyStudent, notifyTeacher) = (true, false);
        }
        a.CancelReason = request.Reason;
        await ChangeAsync(a, AppointmentStatus.Cancelled, request.Reason, notifyStudent, notifyTeacher, ct);
        return await GetByIdAsync(id, ct);
    }

    public async Task<AppointmentResponse> CompleteAsync(int id, AppointmentCompleteRequest request, CancellationToken ct = default)
    {
        var a = await LoadAsync(id, ct);
        EnsureOwnTeacher(a);
        if (a.StartAt > DateTime.UtcNow)
            throw new UserException("Termin se može označiti održanim tek nakon početka.");
        a.TeacherNote = request.TeacherNote;
        await ChangeAsync(a, AppointmentStatus.Completed, null, notifyStudent: true, notifyTeacher: false, ct, request.TeacherNote ?? "Termin je održan.");
        return await GetByIdAsync(id, ct);
    }

    public async Task RejectExpiredAsync(CancellationToken ct = default)
    {
        const string reason = "Učitelj nije odgovorio na zahtjev prije početka termina.";
        var now = DateTime.UtcNow;
        var expired = await _context.Appointments.Include(x => x.Student).Include(x => x.Teacher).Include(x => x.AppointmentType)
            .Where(x => x.Status == AppointmentStatus.Pending && x.StartAt <= now)
            .OrderBy(x => x.StartAt).ThenBy(x => x.Id)
            .ToListAsync(ct);
        foreach (var a in expired)
        {
            a.CancelReason = reason;
            await ChangeAsync(a, AppointmentStatus.Rejected, reason, notifyStudent: true, notifyTeacher: true, ct);
        }
    }

    /// <summary>Zajednički dio svake promjene statusa: state machine + audit, notifikacija druge strane, poruka za e-mail.</summary>
    private async Task ChangeAsync(Appointment a, AppointmentStatus to, string? reason, bool notifyStudent,
        bool notifyTeacher, CancellationToken ct, string? logNote = null)
    {
        _statusChange.Record(AuditEntityType.Appointment, a.Id, a.Status, to, reason ?? logNote);
        a.Status = to;

        var statusName = StatusNames.Of(to);
        var when = _clock.Format(a.StartAt);
        var body = $"{a.AppointmentType.Name}, {when}: {statusName.ToLowerInvariant()}." + (reason is null ? "" : $" Razlog: {reason}");
        var recipients = new List<User>();
        if (notifyStudent) recipients.Add(a.Student);
        if (notifyTeacher) recipients.Add(a.Teacher);
        foreach (var user in recipients)
            _notifications.Add(user.Id, $"Termin: {statusName}", body, NotificationType.Appointment, AuditEntityType.Appointment, a.Id);
        await _context.SaveChangesAsync(ct);

        foreach (var user in recipients)
        {
            await _publisher.PublishAsync(new AppointmentStatusChanged
            {
                Email = user.Email,
                RecipientName = $"{user.FirstName} {user.LastName}",
                AppointmentType = a.AppointmentType.Name,
                When = when,
                NewStatus = statusName,
                Reason = reason,
            }, ct);
        }
    }

    private async Task<Appointment> LoadAsync(int id, CancellationToken ct) =>
        await _context.Appointments.Include(x => x.Student).Include(x => x.Teacher).Include(x => x.AppointmentType)
            .FirstOrDefaultAsync(x => x.Id == id, ct) ?? throw new NotFoundException("Termin ne postoji.");

    private void EnsureOwnTeacher(Appointment a)
    {
        if (!_access.IsTeacher || a.TeacherId != _access.CurrentUserId)
            throw new ForbiddenException("Ovo nije vaš termin.");
    }

    private async Task<AppointmentType> GetTypeAsync(int id, CancellationToken ct) =>
        await _context.AppointmentTypes.FindAsync([id], ct) ?? throw new UserException("Odabrani tip termina ne postoji.");

    /// <summary>
    /// Svi mogući slotovi za dan prema rasporedu akademije (lokalno vrijeme → UTC). Termin traje koliko i slot, a vrsta termina
    /// koja traži više vremena (npr. ispit od 30 minuta) zauzima i dio sljedećeg slota.
    /// </summary>
    private async Task<List<FreeSlotResponse>> GenerateSlotsAsync(DateOnly localDate, int typeMinutes, CancellationToken ct)
    {
        var blocks = await _context.ScheduleSlots.AsNoTracking()
            .Where(x => x.DayOfWeek == localDate.DayOfWeek)
            .OrderBy(x => x.StartTime)
            .ToListAsync(ct);

        var result = new List<FreeSlotResponse>();
        foreach (var block in blocks)
        {
            var duration = Math.Max(block.SlotMinutes, typeMinutes);
            for (var t = block.StartTime; t >= block.StartTime && (block.EndTime - t).TotalMinutes >= duration && t < block.EndTime; t = t.AddMinutes(block.SlotMinutes))
            {
                var startUtc = _clock.ToUtc(localDate, t);
                result.Add(new FreeSlotResponse
                {
                    StartAt = startUtc,
                    EndAt = startUtc.AddMinutes(duration),
                    LocalTime = t.ToString("HH:mm"),
                    ScheduleSlotId = block.Id,
                });
            }
        }
        return result;
    }

    /// <summary>Učenik vidi svoje termine, učitelj svoje, administrator sve.</summary>
    private IQueryable<Appointment> VisibleAppointments()
    {
        var query = _context.Appointments.AsNoTracking();
        if (_access.IsAdmin)
            return query;
        var userId = _access.CurrentUserId;
        return _access.IsStudent ? query.Where(x => x.StudentId == userId) : query.Where(x => x.TeacherId == userId);
    }
}
