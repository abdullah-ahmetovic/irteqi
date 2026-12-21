using System.ComponentModel.DataAnnotations;

namespace Irteqi.Model.Requests;

public class CountryUpsertRequest
{
    [Required(ErrorMessage = "Naziv države je obavezan.")]
    [StringLength(60, MinimumLength = 2, ErrorMessage = "Naziv mora imati od 2 do 60 znakova.")]
    public string Name { get; set; } = null!;
}

public class CityUpsertRequest
{
    [Required(ErrorMessage = "Naziv grada je obavezan.")]
    [StringLength(60, MinimumLength = 2, ErrorMessage = "Naziv mora imati od 2 do 60 znakova.")]
    public string Name { get; set; } = null!;

    [Range(1, int.MaxValue, ErrorMessage = "Odaberite državu.")]
    public int CountryId { get; set; }
}

public class LevelUpsertRequest
{
    [Required(ErrorMessage = "Naziv nivoa je obavezan.")]
    [StringLength(50, MinimumLength = 2, ErrorMessage = "Naziv mora imati od 2 do 50 znakova.")]
    public string Name { get; set; } = null!;

    [StringLength(300, ErrorMessage = "Opis može imati najviše 300 znakova.")]
    public string? Description { get; set; }
}

public class MistakeTypeUpsertRequest
{
    [Required(ErrorMessage = "Naziv tipa greške je obavezan.")]
    [StringLength(50, MinimumLength = 2, ErrorMessage = "Naziv mora imati od 2 do 50 znakova.")]
    public string Name { get; set; } = null!;

    [StringLength(300, ErrorMessage = "Opis može imati najviše 300 znakova.")]
    public string? Description { get; set; }

    [Required(ErrorMessage = "Boja je obavezna.")]
    [RegularExpression("^#[0-9A-Fa-f]{6}$", ErrorMessage = "Boja mora biti u formatu #RRGGBB, npr. #C0392B.")]
    public string ColorHex { get; set; } = null!;
}

public class AppointmentTypeUpsertRequest
{
    [Required(ErrorMessage = "Naziv tipa termina je obavezan.")]
    [StringLength(50, MinimumLength = 2, ErrorMessage = "Naziv mora imati od 2 do 50 znakova.")]
    public string Name { get; set; } = null!;

    [Range(10, 120, ErrorMessage = "Trajanje mora biti od 10 do 120 minuta.")]
    public int DefaultMinutes { get; set; }
}

public class ScheduleSlotUpsertRequest
{
    [EnumDataType(typeof(DayOfWeek), ErrorMessage = "Odaberite dan u sedmici.")]
    [Required(ErrorMessage = "Odaberite dan u sedmici.")]
    public DayOfWeek? DayOfWeek { get; set; }

    [Required(ErrorMessage = "Početak je obavezan.")]
    public TimeOnly? StartTime { get; set; }

    [Required(ErrorMessage = "Kraj je obavezan.")]
    public TimeOnly? EndTime { get; set; }

    [AllowedValues(15, 20, 30, ErrorMessage = "Trajanje termina može biti 15, 20 ili 30 minuta.")]
    public int SlotMinutes { get; set; }
}

/// <summary>Kod sure se mijenjaju samo bosanski naziv i značenje; arapski tekst je nepromjenjiv.</summary>
public class SurahUpdateRequest
{
    [Required(ErrorMessage = "Bosanski naziv je obavezan.")]
    [StringLength(50, MinimumLength = 2, ErrorMessage = "Naziv mora imati od 2 do 50 znakova.")]
    public string NameBosnian { get; set; } = null!;

    [Required(ErrorMessage = "Značenje naziva je obavezno.")]
    [StringLength(100, MinimumLength = 2, ErrorMessage = "Značenje mora imati od 2 do 100 znakova.")]
    public string Meaning { get; set; } = null!;
}
