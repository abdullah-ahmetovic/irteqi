using System.ComponentModel.DataAnnotations;
using Irteqi.Model.Enums;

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

/// <summary>Ocjena predaje (D6): ocjena 1–5, odobri ili vrati, komentar (obavezan kod vraćanja), greške po riječima.</summary>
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

/// <summary>Zakazivanje termina (M7). Početak je jedan od slobodnih slotova (UTC), kako ga vraća /Appointments/free-slots.</summary>
public class AppointmentInsertRequest
{
    [Range(1, int.MaxValue, ErrorMessage = "Odaberite tip termina.")]
    public int AppointmentTypeId { get; set; }

    [Required(ErrorMessage = "Odaberite termin.")]
    public DateTime? StartAt { get; set; }

    [StringLength(300, ErrorMessage = "Napomena može imati najviše 300 znakova.")]
    public string? StudentNote { get; set; }
}

public class AppointmentCompleteRequest
{
    [StringLength(500, ErrorMessage = "Napomena može imati najviše 500 znakova.")]
    public string? TeacherNote { get; set; }
}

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
