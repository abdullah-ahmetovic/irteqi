using Irteqi.Model.Enums;

namespace Irteqi.Services.Database;

/// <summary>Ocjena učitelja za predaju (najviše jedna po predaji).</summary>
public class Review
{
    public int Id { get; set; }
    public int SubmissionId { get; set; }
    public Submission Submission { get; set; } = null!;
    public int TeacherId { get; set; }
    public User Teacher { get; set; } = null!;
    public byte Grade { get; set; }
    public ReviewOutcome Outcome { get; set; }
    public string? Comment { get; set; }
    public DateTime ReviewedAt { get; set; }

    public ICollection<SubmissionMistake> Mistakes { get; set; } = new List<SubmissionMistake>();
}
