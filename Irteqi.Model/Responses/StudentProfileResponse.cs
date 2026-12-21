using Irteqi.Model.Enums;

namespace Irteqi.Model.Responses;

public class StudentProfileResponse
{
    public DateOnly DateOfBirth { get; set; }
    public int LevelId { get; set; }
    public string LevelName { get; set; } = null!;
    public StudyGoal Goal { get; set; }
    public string? GoalNote { get; set; }
    public int DailyMinutes { get; set; }
}
