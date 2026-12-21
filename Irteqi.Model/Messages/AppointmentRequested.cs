namespace Irteqi.Model.Messages;

public class AppointmentRequested
{
    public string Email { get; set; } = null!;
    public string TeacherName { get; set; } = null!;
    public string StudentName { get; set; } = null!;
    public string AppointmentType { get; set; } = null!;
    /// <summary>Lokalno vrijeme akademije, npr. „22.12.2026. u 17:20“.</summary>
    public string When { get; set; } = null!;
    public string? StudentNote { get; set; }
}
