using System.ComponentModel.DataAnnotations;

namespace Irteqi.Model.Requests;

/// <summary>Obavijest (multipart: polja + slika).</summary>
public class NewsUpsertRequest
{
    [Required(ErrorMessage = "Naslov je obavezan.")]
    [StringLength(150, MinimumLength = 3, ErrorMessage = "Naslov mora imati od 3 do 150 znakova.")]
    public string Title { get; set; } = null!;

    [Required(ErrorMessage = "Tekst obavijesti je obavezan.")]
    [StringLength(5000, MinimumLength = 10, ErrorMessage = "Tekst mora imati od 10 do 5000 znakova.")]
    public string Content { get; set; } = null!;

    [Required(ErrorMessage = "Datum objave je obavezan.")]
    public DateTime? PublishedAt { get; set; }

    public bool IsPublished { get; set; }
}
