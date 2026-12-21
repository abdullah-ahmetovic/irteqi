using Irteqi.Model.Enums;

namespace Irteqi.Model.SearchObjects;

public class EnrollmentSearchObject : BaseSearchObject
{
    /// <summary>Ime ili prezime učenika.</summary>
    public string? Text { get; set; }
    public EnrollmentStatus? Status { get; set; }
    public DateOnly? From { get; set; }
    public DateOnly? To { get; set; }
}
