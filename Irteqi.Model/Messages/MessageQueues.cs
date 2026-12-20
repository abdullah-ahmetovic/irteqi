namespace Irteqi.Model.Messages;

/// <summary>
/// Zajednički dogovor API-ja i Workera o redovima na RabbitMQ-u: svaka vrsta poruke ima svoj red
/// (npr. „irteqi.TaskAssigned“), a poruke koje ni nakon ponavljanja nisu obrađene idu u „….dead“ red.
/// </summary>
public static class MessageQueues
{
    public const string Prefix = "irteqi.";

    public static readonly Type[] MessageTypes =
    [
        typeof(PasswordResetRequested),
        typeof(EnrollmentDecided),
        typeof(TaskAssigned),
        typeof(TaskCancelled),
        typeof(SubmissionReviewed),
        typeof(AppointmentRequested),
        typeof(AppointmentStatusChanged),
    ];

    public static string NameOf(Type messageType) => Prefix + messageType.Name;

    public static string DeadLetterOf(string queue) => queue + ".dead";

    /// <summary>Argumenti reda: odbijena poruka se preusmjerava u dead-letter red (isti u API-ju i Workeru).</summary>
    public static Dictionary<string, object?> Arguments(string queue) => new()
    {
        ["x-dead-letter-exchange"] = "",
        ["x-dead-letter-routing-key"] = DeadLetterOf(queue),
    };
}
