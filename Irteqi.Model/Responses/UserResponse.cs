namespace Irteqi.Model.Responses;

public class UserResponse
{
    public int Id { get; set; }
    public string FirstName { get; set; } = null!;
    public string LastName { get; set; } = null!;
    public string Username { get; set; } = null!;
    public string Email { get; set; } = null!;
    public string? Phone { get; set; }
    public string? ImagePath { get; set; }
    public int? CityId { get; set; }
    public string? CityName { get; set; }
    public bool IsActive { get; set; }
    public bool IsBlocked { get; set; }
    public DateTime CreatedAt { get; set; }
    public DateTime? LastLoginAt { get; set; }
    public List<string> Roles { get; set; } = new();
    public TeacherProfileResponse? TeacherProfile { get; set; }
}

public class TeacherProfileResponse
{
    public string? Bio { get; set; }
    public string? Qualification { get; set; }
    public int MaxStudents { get; set; }
    /// <summary>Trenutni učenici (odobreni upisi).</summary>
    public int ActiveStudents { get; set; }
}
