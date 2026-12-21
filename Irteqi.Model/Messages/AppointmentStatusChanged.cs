namespace Irteqi.Model.Messages;

public class AppointmentStatusChanged
{
    public string Email { get; set; } = null!;
    public string RecipientName { get; set; } = null!;
    public string AppointmentType { get; set; } = null!;
    public string When { get; set; } = null!;
    public string NewStatus { get; set; } = null!;
    public string? Reason { get; set; }
}
