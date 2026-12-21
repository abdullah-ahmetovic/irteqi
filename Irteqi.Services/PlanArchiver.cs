using Irteqi.Model.Enums;
using Irteqi.Model.Messages;
using Irteqi.Services.Database;
using Irteqi.Services.StateMachine;
using Microsoft.EntityFrameworkCore;

namespace Irteqi.Services;

public interface IPlanArchiver
{
    /// <summary>
    /// Arhivira aktivni plan učenika i otkazuje zadatke koji nisu predani (inače bi zauvijek ostali otvoreni).
    /// Poziva se u transakciji; vraćene poruke za e-mail pozivalac šalje nakon što je transakcija potvrđena.
    /// </summary>
    Task<List<TaskCancelled>> ArchiveActivePlanAsync(int studentId, string reason, CancellationToken ct = default);
}

public class PlanArchiver : IPlanArchiver
{
    private readonly IrteqiDbContext _context;
    private readonly IStatusChangeService _statusChange;
    private readonly INotificationService _notifications;

    public PlanArchiver(IrteqiDbContext context, IStatusChangeService statusChange, INotificationService notifications)
    {
        _context = context;
        _statusChange = statusChange;
        _notifications = notifications;
    }

    public async Task<List<TaskCancelled>> ArchiveActivePlanAsync(int studentId, string reason, CancellationToken ct = default)
    {
        var messages = new List<TaskCancelled>();
        var plan = await _context.Plans.Include(x => x.Student).FirstOrDefaultAsync(x => x.StudentId == studentId && !x.IsArchived, ct);
        if (plan is null)
            return messages;

        plan.IsArchived = true;
        var openTasks = await _context.PlanTasks.Include(x => x.Surah)
            .Where(x => x.PlanId == plan.Id && (x.Status == PlanTaskStatus.Pending || x.Status == PlanTaskStatus.Returned))
            .ToListAsync(ct);
        foreach (var task in openTasks)
        {
            _statusChange.Record(AuditEntityType.Task, task.Id, task.Status, PlanTaskStatus.Cancelled, reason);
            task.Status = PlanTaskStatus.Cancelled;
            task.CancelReason = reason;
            var segment = SegmentValidator.Describe(task.Surah.NameBosnian, task.AyahFrom, task.AyahTo);
            _notifications.Add(studentId, "Zadatak je otkazan", $"{segment}. Razlog: {reason}",
                NotificationType.Task, AuditEntityType.Task, task.Id);
            messages.Add(new TaskCancelled
            {
                Email = plan.Student.Email,
                StudentName = $"{plan.Student.FirstName} {plan.Student.LastName}",
                Segment = segment,
                Reason = reason,
            });
        }
        await _context.SaveChangesAsync(ct);
        return messages;
    }
}
