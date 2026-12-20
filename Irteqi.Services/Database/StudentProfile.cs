using Irteqi.Model.Enums;

namespace Irteqi.Services.Database;

/// <summary>Podaci učenika iz upitnika (1:1 sa User).</summary>
public class StudentProfile
{
    public int UserId { get; set; }
    public User User { get; set; } = null!;
    public DateOnly DateOfBirth { get; set; }
    public int LevelId { get; set; }
    public Level Level { get; set; } = null!;
    public StudyGoal Goal { get; set; }
    public string? GoalNote { get; set; }
    public int DailyMinutes { get; set; }
}
