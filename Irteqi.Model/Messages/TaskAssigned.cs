namespace Irteqi.Model.Messages;

public class TaskAssigned
{
    public string Email { get; set; } = null!;
    public string StudentName { get; set; } = null!;
    public string TeacherName { get; set; } = null!;
    public string TaskType { get; set; } = null!;
    public string Segment { get; set; } = null!;
    public DateOnly DueDate { get; set; }
}
