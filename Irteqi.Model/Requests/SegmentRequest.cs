using System.ComponentModel.DataAnnotations;

namespace Irteqi.Model.Requests;

/// <summary>Raspon ajeta jedne sure (prijavljeno gradivo, zadatak).</summary>
public class SegmentRequest
{
    [Range(1, 114, ErrorMessage = "Odaberite suru.")]
    public int SurahId { get; set; }

    [Range(1, 286, ErrorMessage = "Početni ajet mora biti veći od 0.")]
    public int AyahFrom { get; set; }

    [Range(1, 286, ErrorMessage = "Završni ajet mora biti veći od 0.")]
    public int AyahTo { get; set; }
}
