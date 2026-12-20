using Irteqi.Model.Enums;
using Irteqi.Model.Exceptions;

namespace Irteqi.Services.StateMachine;

/// <summary>
/// Centralna state machine: jedino mjesto gdje su definisani dozvoljeni prelazi statusa.
/// Servisi prije svake promjene pozivaju <see cref="EnsureAllowed{TStatus}"/>; kontroleri statuse ne mijenjaju.
/// </summary>
public static class StatusTransitions
{
    private static readonly Dictionary<EnrollmentStatus, EnrollmentStatus[]> Enrollment = new()
    {
        [EnrollmentStatus.Pending] = [EnrollmentStatus.Confirmed, EnrollmentStatus.Rejected, EnrollmentStatus.Cancelled],
        [EnrollmentStatus.Confirmed] = [EnrollmentStatus.Completed],
        [EnrollmentStatus.Rejected] = [],
        [EnrollmentStatus.Cancelled] = [],
        [EnrollmentStatus.Completed] = [],
    };

    private static readonly Dictionary<PlanTaskStatus, PlanTaskStatus[]> Task = new()
    {
        [PlanTaskStatus.Pending] = [PlanTaskStatus.Submitted, PlanTaskStatus.Cancelled],
        [PlanTaskStatus.Submitted] = [PlanTaskStatus.Completed, PlanTaskStatus.Returned],
        [PlanTaskStatus.Returned] = [PlanTaskStatus.Submitted, PlanTaskStatus.Cancelled],
        [PlanTaskStatus.Completed] = [],
        [PlanTaskStatus.Cancelled] = [],
    };

    private static readonly Dictionary<AppointmentStatus, AppointmentStatus[]> Appointment = new()
    {
        [AppointmentStatus.Pending] = [AppointmentStatus.Confirmed, AppointmentStatus.Rejected, AppointmentStatus.Cancelled],
        [AppointmentStatus.Confirmed] = [AppointmentStatus.Cancelled, AppointmentStatus.Completed],
        [AppointmentStatus.Rejected] = [],
        [AppointmentStatus.Cancelled] = [],
        [AppointmentStatus.Completed] = [],
    };

    public static bool IsAllowed<TStatus>(TStatus from, TStatus to) where TStatus : struct, Enum =>
        (from, to) switch
        {
            (EnrollmentStatus f, EnrollmentStatus t) => Enrollment[f].Contains(t),
            (PlanTaskStatus f, PlanTaskStatus t) => Task[f].Contains(t),
            (AppointmentStatus f, AppointmentStatus t) => Appointment[f].Contains(t),
            _ => throw new ArgumentException($"Za {typeof(TStatus).Name} nije definisana state machine."),
        };

    public static void EnsureAllowed<TStatus>(TStatus from, TStatus to) where TStatus : struct, Enum
    {
        if (!IsAllowed(from, to))
            throw new UserException($"Promjena statusa iz „{StatusNames.Of(from)}“ u „{StatusNames.Of(to)}“ nije dozvoljena.");
    }
}

/// <summary>Nazivi statusa na bosanskom (poruke, audit, e-mail).</summary>
public static class StatusNames
{
    public static string Of<TStatus>(TStatus status) where TStatus : struct, Enum => (object)status switch
    {
        EnrollmentStatus.Pending or PlanTaskStatus.Pending or AppointmentStatus.Pending => "Na čekanju",
        EnrollmentStatus.Confirmed => "Odobreno",
        AppointmentStatus.Confirmed => "Potvrđeno",
        EnrollmentStatus.Rejected or AppointmentStatus.Rejected => "Odbijeno",
        EnrollmentStatus.Cancelled or PlanTaskStatus.Cancelled or AppointmentStatus.Cancelled => "Otkazano",
        EnrollmentStatus.Completed => "Završeno",
        AppointmentStatus.Completed => "Održano",
        PlanTaskStatus.Submitted => "Predano",
        PlanTaskStatus.Completed => "Odobreno",
        PlanTaskStatus.Returned => "Vraćeno na ponavljanje",
        _ => status.ToString(),
    };
}
