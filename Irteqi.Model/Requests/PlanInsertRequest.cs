using System.ComponentModel.DataAnnotations;

namespace Irteqi.Model.Requests;

public class PlanInsertRequest
{
    [Range(1, int.MaxValue, ErrorMessage = "Odaberite učenika.")]
    public int StudentId { get; set; }

    [Required(ErrorMessage = "Naziv plana je obavezan.")]
    [StringLength(100, MinimumLength = 3, ErrorMessage = "Naziv mora imati od 3 do 100 znakova.")]
    public string Title { get; set; } = null!;

    [Required(ErrorMessage = "Početak plana je obavezan.")]
    public DateOnly? StartDate { get; set; }

    [Required(ErrorMessage = "Kraj plana je obavezan.")]
    public DateOnly? EndDate { get; set; }

    [StringLength(500, ErrorMessage = "Napomena može imati najviše 500 znakova.")]
    public string? Note { get; set; }
}
