using System.ComponentModel.DataAnnotations;

namespace Irteqi.Model.Requests;

/// <summary>Podaci uz audio fajl kod predaje (multipart/form-data).</summary>
public class SubmissionInsertRequest
{
    [Range(1, int.MaxValue, ErrorMessage = "Odaberite zadatak.")]
    public int PlanTaskId { get; set; }

    /// <summary>Trajanje snimka u sekundama (mjeri ga aplikacija); najviše 10 minuta.</summary>
    [Range(1, 600, ErrorMessage = "Snimak može trajati najviše 10 minuta.")]
    public int DurationSeconds { get; set; }

    [StringLength(300, ErrorMessage = "Napomena može imati najviše 300 znakova.")]
    public string? StudentNote { get; set; }
}
