namespace Irteqi.Model.SearchObjects;

public class StudentSearchObject : BaseSearchObject
{
    public string? Text { get; set; }
    public int? LevelId { get; set; }
    /// <summary>Samo učenici bez aktivnosti duže od 7 dana.</summary>
    public bool? InactiveOver7Days { get; set; }
    /// <summary>Samo učenici koji imaju zadatke sa isteklim rokom.</summary>
    public bool? HasOverdueTasks { get; set; }
}
