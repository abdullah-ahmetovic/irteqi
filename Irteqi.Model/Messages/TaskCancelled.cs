namespace Irteqi.Model.Messages;

public class TaskCancelled
{
    public string Email { get; set; } = null!;
    public string StudentName { get; set; } = null!;
    public string Segment { get; set; } = null!;
    public string Reason { get; set; } = null!;
}
