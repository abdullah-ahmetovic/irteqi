using Irteqi.Model.Enums;
using Irteqi.Model.Exceptions;
using Irteqi.Model.Messages;
using Irteqi.Services.Database;
using Irteqi.Services.Messaging;
using Irteqi.Services.StateMachine;
using Microsoft.EntityFrameworkCore;

namespace Irteqi.Services;

/// <summary>E-mail poruke o otkazanim zadacima i terminima; šalju se tek kad je transakcija potvrđena.</summary>
public record MembershipEmails(List<TaskCancelled> Tasks, List<AppointmentStatusChanged> Appointments);

public interface IMembershipCloser
{
    /// <summary>
    /// Završava članstvo: upis dobija status Completed, aktivni plan se arhivira, a nepredani zadaci i budući termini otkazuju.
    /// Isti postupak koriste dugme „Završi članstvo“ i deaktivacija učenika. Poziva se u transakciji.
    /// </summary>
    Task<MembershipEmails> CloseAsync(int enrollmentId, string reason, CancellationToken ct = default);
    Task SendEmailsAsync(MembershipEmails emails, CancellationToken ct = default);
}

public class MembershipCloser : IMembershipCloser
{
    private readonly IrteqiDbContext _context;
    private readonly IStatusChangeService _statusChange;
    private readonly INotificationService _notifications;
    private readonly IPlanArchiver _archiver;
    private readonly IMessagePublisher _publisher;
    private readonly AcademyClock _clock;

    public MembershipCloser(IrteqiDbContext context, IStatusChangeService statusChange, INotificationService notifications,
        IPlanArchiver archiver, IMessagePublisher publisher, AcademyClock clock)
    {
        _context = context;
        _statusChange = statusChange;
        _notifications = notifications;
        _archiver = archiver;
        _publisher = publisher;
        _clock = clock;
    }

    public async Task<MembershipEmails> CloseAsync(int enrollmentId, string reason, CancellationToken ct = default)
    {
        var enrollment = await _context.EnrollmentRequests.Include(x => x.Student).Include(x => x.AssignedTeacher)
            .FirstOrDefaultAsync(x => x.Id == enrollmentId, ct) ?? throw new NotFoundException("Zahtjev za upis ne postoji.");

        // Predan zadatak se ne može otkazati, a poslije završetka članstva ga učitelj više ne bi mogao ocijeniti.
        if (await _context.PlanTasks.AnyAsync(x => x.Plan.StudentId == enrollment.StudentId && !x.Plan.IsArchived &&
                x.Status == PlanTaskStatus.Submitted, ct))
            throw new UserException("Učenik ima predaju koja čeka pregled. Učitelj je prvo treba ocijeniti, pa se članstvo može završiti.");

        _statusChange.Record(AuditEntityType.Enrollment, enrollmentId, enrollment.Status, EnrollmentStatus.Completed, reason);
        enrollment.Status = EnrollmentStatus.Completed;

        const string cancelReason = "Završeno članstvo u akademiji.";
        var student = enrollment.Student;
        var teacher = enrollment.AssignedTeacher!;
        var cancelledTasks = await _archiver.ArchiveActivePlanAsync(student.Id, cancelReason, ct);

        var cancelledAppointments = new List<AppointmentStatusChanged>();
        var openAppointments = await _context.Appointments.Include(x => x.AppointmentType)
            .Where(x => x.StudentId == student.Id && x.StartAt > DateTime.UtcNow &&
                        (x.Status == AppointmentStatus.Pending || x.Status == AppointmentStatus.Confirmed))
            .ToListAsync(ct);
        foreach (var a in openAppointments)
        {
            _statusChange.Record(AuditEntityType.Appointment, a.Id, a.Status, AppointmentStatus.Cancelled, cancelReason);
            a.Status = AppointmentStatus.Cancelled;
            a.CancelReason = cancelReason;
            var when = _clock.Format(a.StartAt);
            foreach (var user in new[] { student, teacher })
            {
                _notifications.Add(user.Id, "Termin: Otkazano", $"{a.AppointmentType.Name}, {when}: otkazano. Razlog: {cancelReason}",
                    NotificationType.Appointment, AuditEntityType.Appointment, a.Id);
                cancelledAppointments.Add(new AppointmentStatusChanged
                {
                    Email = user.Email,
                    RecipientName = $"{user.FirstName} {user.LastName}",
                    AppointmentType = a.AppointmentType.Name,
                    When = when,
                    NewStatus = StatusNames.Of(AppointmentStatus.Cancelled),
                    Reason = cancelReason,
                });
            }
        }

        _notifications.Add(student.Id, "Članstvo je završeno", reason, NotificationType.Enrollment, AuditEntityType.Enrollment, enrollmentId);
        _notifications.Add(teacher.Id, "Članstvo je završeno", $"{student.FirstName} {student.LastName}: {reason}",
            NotificationType.Enrollment, AuditEntityType.Enrollment, enrollmentId);
        await _context.SaveChangesAsync(ct);
        return new MembershipEmails(cancelledTasks, cancelledAppointments);
    }

    public async Task SendEmailsAsync(MembershipEmails emails, CancellationToken ct = default)
    {
        foreach (var message in emails.Tasks)
            await _publisher.PublishAsync(message, ct);
        foreach (var message in emails.Appointments)
            await _publisher.PublishAsync(message, ct);
    }
}
