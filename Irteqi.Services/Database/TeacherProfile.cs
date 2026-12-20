namespace Irteqi.Services.Database;

/// <summary>Dodatni podaci učitelja (1:1 sa User).</summary>
public class TeacherProfile
{
    public int UserId { get; set; }
    public User User { get; set; } = null!;
    public string? Bio { get; set; }
    public string? Qualification { get; set; }
    /// <summary>Kapacitet: koliko učenika učitelj može imati (1–50).</summary>
    public int MaxStudents { get; set; }
}
