using System.ComponentModel.DataAnnotations;

namespace Irteqi.Model.Requests;

/// <summary>Razlog odbijanja ili otkazivanja (obavezan, 10–500 znakova).</summary>
public class ReasonRequest
{
    [Required(ErrorMessage = "Razlog je obavezan.")]
    [StringLength(500, MinimumLength = 10, ErrorMessage = "Razlog mora imati od 10 do 500 znakova.")]
    public string Reason { get; set; } = null!;
}
