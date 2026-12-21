using System.ComponentModel.DataAnnotations;
using Irteqi.Model.Enums;

namespace Irteqi.Model.Requests;

public class PlanTaskUpsertRequest : SegmentRequest
{
    /// <summary>Plan kojem zadatak pripada (kod izmjene se ne mijenja).</summary>
    public int PlanId { get; set; }

    [EnumDataType(typeof(TaskType), ErrorMessage = "Odaberite tip zadatka.")]
    [Required(ErrorMessage = "Odaberite tip zadatka.")]
    public TaskType? Type { get; set; }

    [Required(ErrorMessage = "Rok je obavezan.")]
    public DateOnly? DueDate { get; set; }

    [StringLength(500, ErrorMessage = "Uputa može imati najviše 500 znakova.")]
    public string? Instructions { get; set; }

    /// <summary>Kod ponavljanja: segment iz naučenog koji se ponavlja (npr. iz prijedloga sistema).</summary>
    public int? MemorizedSegmentId { get; set; }
}
