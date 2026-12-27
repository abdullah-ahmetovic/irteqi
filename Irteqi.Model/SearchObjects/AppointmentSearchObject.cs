using Irteqi.Model.Enums;

namespace Irteqi.Model.SearchObjects;

public class AppointmentSearchObject : BaseSearchObject
{
    public AppointmentStatus? Status { get; set; }
    /// <summary>Samo termini na čekanju i potvrđeni (npr. sljedeći termin na početnoj stranici).</summary>
    public bool OnlyActive { get; set; }
    public int? AppointmentTypeId { get; set; }
    public int? StudentId { get; set; }
    /// <summary>Filter za administratora; učitelj i učenik ionako vide samo svoje termine.</summary>
    public int? TeacherId { get; set; }
    public DateOnly? From { get; set; }
    public DateOnly? To { get; set; }
    /// <summary>true = nadolazeći, false = prošli, null = svi.</summary>
    public bool? Upcoming { get; set; }
}
