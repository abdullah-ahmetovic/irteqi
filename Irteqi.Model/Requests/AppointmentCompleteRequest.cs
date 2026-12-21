using System.ComponentModel.DataAnnotations;

namespace Irteqi.Model.Requests;

public class AppointmentCompleteRequest
{
    [StringLength(500, ErrorMessage = "Napomena može imati najviše 500 znakova.")]
    public string? TeacherNote { get; set; }
}
