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
