using Irteqi.Model.Enums;

namespace Irteqi.Model.Responses;

/// <summary>Red u tabeli „Moji učenici“.</summary>
public class StudentOverviewResponse
{
    public int Id { get; set; }
    public string FullName { get; set; } = null!;
    public string Username { get; set; } = null!;
    public string? ImagePath { get; set; }
    public int LevelId { get; set; }
    public string LevelName { get; set; } = null!;
    public StudyGoal Goal { get; set; }
    public string? GoalNote { get; set; }
    public int DailyMinutes { get; set; }
    public DateOnly DateOfBirth { get; set; }
    public string? CityName { get; set; }
    public int? TeacherId { get; set; }
    public string? TeacherName { get; set; }
    public DateTime EnrolledAt { get; set; }
    public int MemorizedAyahs { get; set; }
    public decimal MemorizedPercent { get; set; }
    public DateTime? LastActivityAt { get; set; }
    public double? AverageGrade30Days { get; set; }
    public int OpenTasks { get; set; }
    public int OverdueTasks { get; set; }
}
