using System.ComponentModel.DataAnnotations;

namespace Irteqi.Model.Requests;

/// <summary>Zakazivanje termina. Početak je jedan od slobodnih slotova (UTC), kako ga vraća /Appointments/free-slots.</summary>
public class AppointmentInsertRequest
{
    [Range(1, int.MaxValue, ErrorMessage = "Odaberite tip termina.")]
    public int AppointmentTypeId { get; set; }

    [Required(ErrorMessage = "Odaberite termin.")]
    public DateTime? StartAt { get; set; }

    [StringLength(300, ErrorMessage = "Napomena može imati najviše 300 znakova.")]
    public string? StudentNote { get; set; }
}
