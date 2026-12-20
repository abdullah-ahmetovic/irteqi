namespace Irteqi.Model.Messages;

// Poruke za Worker (e-mail) — po jedna klasa za svaki događaj iz specifikacije (§6).

public class EnrollmentDecided
{
    public string Email { get; set; } = null!;
    public string StudentName { get; set; } = null!;
    public bool Approved { get; set; }
    public string? TeacherName { get; set; }
    public string? Reason { get; set; }
}

public class TaskAssigned
{
    public string Email { get; set; } = null!;
    public string StudentName { get; set; } = null!;
    public string TeacherName { get; set; } = null!;
    public string TaskType { get; set; } = null!;
    public string Segment { get; set; } = null!;
    public DateOnly DueDate { get; set; }
}

public class TaskCancelled
{
    public string Email { get; set; } = null!;
    public string StudentName { get; set; } = null!;
    public string Segment { get; set; } = null!;
    public string Reason { get; set; } = null!;
}
