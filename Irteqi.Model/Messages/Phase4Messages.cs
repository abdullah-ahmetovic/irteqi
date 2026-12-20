namespace Irteqi.Model.Messages;

public class SubmissionReviewed
{
    public string Email { get; set; } = null!;
    public string StudentName { get; set; } = null!;
    public string Segment { get; set; } = null!;
    public bool Approved { get; set; }
    public int Grade { get; set; }
    public string? Comment { get; set; }
    public int MistakeCount { get; set; }
}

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

public class AppointmentStatusChanged
{
    public string Email { get; set; } = null!;
    public string RecipientName { get; set; } = null!;
    public string AppointmentType { get; set; } = null!;
    public string When { get; set; } = null!;
    public string NewStatus { get; set; } = null!;
    public string? Reason { get; set; }
}
