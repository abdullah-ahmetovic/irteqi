using System.ComponentModel.DataAnnotations;

namespace Irteqi.Model.Requests;

public class MistakeRequest
{
    [Range(1, int.MaxValue, ErrorMessage = "Odaberite ajet.")]
    public int AyahId { get; set; }

    [Range(0, 500, ErrorMessage = "Redni broj riječi nije ispravan.")]
    public int WordIndex { get; set; }

    [Range(1, int.MaxValue, ErrorMessage = "Odaberite tip greške.")]
    public int MistakeTypeId { get; set; }

    [Range(0, 600, ErrorMessage = "Vrijeme u snimku mora biti između 0 i 600 sekundi.")]
    public int? AudioSecond { get; set; }

    [StringLength(300, ErrorMessage = "Komentar greške može imati najviše 300 znakova.")]
    public string? Comment { get; set; }
}
