using System.ComponentModel.DataAnnotations;
using Irteqi.Model.Enums;

namespace Irteqi.Model.Requests;

/// <summary>Ocjena predaje: ocjena 1–5, odobri ili vrati, komentar (obavezan kod vraćanja), greške po riječima.</summary>
public class ReviewInsertRequest
{
    [Range(1, 5, ErrorMessage = "Ocjena mora biti od 1 do 5.")]
    public byte Grade { get; set; }

    [EnumDataType(typeof(ReviewOutcome), ErrorMessage = "Odaberite ishod pregleda.")]
    [Required(ErrorMessage = "Odaberite ishod pregleda.")]
    public ReviewOutcome? Outcome { get; set; }

    [StringLength(1000, ErrorMessage = "Komentar može imati najviše 1000 znakova.")]
    public string? Comment { get; set; }

    public List<MistakeRequest> Mistakes { get; set; } = new();
}
