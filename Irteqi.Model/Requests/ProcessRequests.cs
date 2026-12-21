using System.ComponentModel.DataAnnotations;
using Irteqi.Model.Enums;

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

/// <summary>Upitnik za upis (mobilna aplikacija, M1).</summary>
public class EnrollmentInsertRequest
{
    [Required(ErrorMessage = "Datum rođenja je obavezan.")]
    public DateOnly? DateOfBirth { get; set; }

    public int? CityId { get; set; }

    [Range(1, int.MaxValue, ErrorMessage = "Odaberite nivo.")]
    public int LevelId { get; set; }

    [EnumDataType(typeof(StudyGoal), ErrorMessage = "Odaberite cilj.")]
    [Required(ErrorMessage = "Odaberite cilj.")]
    public StudyGoal? Goal { get; set; }

    [StringLength(300, ErrorMessage = "Opis cilja može imati najviše 300 znakova.")]
    public string? GoalNote { get; set; }

    [Range(10, 120, ErrorMessage = "Vrijeme učenja mora biti od 10 do 120 minuta dnevno.")]
    public int DailyMinutes { get; set; }

    [StringLength(500, ErrorMessage = "Napomena može imati najviše 500 znakova.")]
    public string? Note { get; set; }

    public List<SegmentRequest> PriorSegments { get; set; } = new();
}

public class EnrollmentApproveRequest
{
    [Range(1, int.MaxValue, ErrorMessage = "Odaberite učitelja.")]
    public int TeacherId { get; set; }
}

/// <summary>Razlog odbijanja ili otkazivanja (obavezan, 10–500 znakova).</summary>
public class ReasonRequest
{
    [Required(ErrorMessage = "Razlog je obavezan.")]
    [StringLength(500, MinimumLength = 10, ErrorMessage = "Razlog mora imati od 10 do 500 znakova.")]
    public string Reason { get; set; } = null!;
}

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

public class PlanUpdateRequest
{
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

public class PlanTaskUpsertRequest : SegmentRequest
{
    /// <summary>Plan kojem zadatak pripada (kod izmjene se ne mijenja).</summary>
    public int PlanId { get; set; }

    [EnumDataType(typeof(TaskType), ErrorMessage = "Odaberite tip zadatka.")]
    [Required(ErrorMessage = "Odaberite tip zadatka.")]
    public TaskType? Type { get; set; }

    [Required(ErrorMessage = "Rok je obavezan.")]
    public DateOnly? DueDate { get; set; }

    [StringLength(500, ErrorMessage = "Uputa može imati najviše 500 znakova.")]
    public string? Instructions { get; set; }

    /// <summary>Kod ponavljanja: segment iz naučenog koji se ponavlja (npr. iz prijedloga sistema).</summary>
    public int? MemorizedSegmentId { get; set; }
}
