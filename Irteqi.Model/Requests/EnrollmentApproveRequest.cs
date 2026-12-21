using System.ComponentModel.DataAnnotations;

namespace Irteqi.Model.Requests;

public class EnrollmentApproveRequest
{
    [Range(1, int.MaxValue, ErrorMessage = "Odaberite učitelja.")]
    public int TeacherId { get; set; }
}
