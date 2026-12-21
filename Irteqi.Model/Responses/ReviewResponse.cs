using Irteqi.Model.Enums;

namespace Irteqi.Model.Responses;

public class ReviewResponse
{
    public int Id { get; set; }
    public byte Grade { get; set; }
    public ReviewOutcome Outcome { get; set; }
    public string? Comment { get; set; }
    public DateTime ReviewedAt { get; set; }
    public int TeacherId { get; set; }
    public string TeacherName { get; set; } = null!;
    public string? TeacherImagePath { get; set; }
    public List<MistakeResponse> Mistakes { get; set; } = new();
}
