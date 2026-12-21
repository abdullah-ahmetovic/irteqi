using System.ComponentModel.DataAnnotations;
using Irteqi.Model.Enums;

namespace Irteqi.Model.Requests;

/// <summary>Upitnik za upis (mobilna aplikacija, M1).</summary>
public class EnrollmentInsertRequest
{
    [Required(ErrorMessage = "Datum rođenja je obavezan.")]
    public DateOnly? DateOfBirth { get; set; }

    [Required(ErrorMessage = "Odaberite grad.")]
    public int? CityId { get; set; }

    [Range(1, int.MaxValue, ErrorMessage = "Odaberite nivo.")]
    public int LevelId { get; set; }

    [EnumDataType(typeof(StudyGoal), ErrorMessage = "Odaberite cilj.")]
    [Required(ErrorMessage = "Odaberite cilj.")]
    public StudyGoal? Goal { get; set; }

    [StringLength(300, ErrorMessage = "Opis cilja može imati najviše 300 znakova.")]
    public string? GoalNote { get; set; }

    [Range(10, 120, ErrorMessage = "Vrijeme učenja mora biti od 10 do 120 minuta dnevno.")]
    public int DailyMinutes { get; set; }

    [StringLength(500, ErrorMessage = "Napomena može imati najviše 500 znakova.")]
    public string? Note { get; set; }

    public List<SegmentRequest> PriorSegments { get; set; } = new();
}
