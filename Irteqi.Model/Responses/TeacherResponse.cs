namespace Irteqi.Model.Responses;

/// <summary>Učitelj sa popunjenošću (dodjela pri odobrenju upisa, lista „O akademiji“).</summary>
public class TeacherResponse
{
    public int Id { get; set; }
    public string FullName { get; set; } = null!;
    public string? ImagePath { get; set; }
    public string? Qualification { get; set; }
    public string? Bio { get; set; }
    public int MaxStudents { get; set; }
    public int ActiveStudents { get; set; }
    public bool IsFull => ActiveStudents >= MaxStudents;
}
