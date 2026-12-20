namespace Irteqi.Model.Responses;

public class RoleResponse
{
    public int Id { get; set; }
    public string Name { get; set; } = null!;
}

public class CountryResponse
{
    public int Id { get; set; }
    public string Name { get; set; } = null!;
}

public class CityResponse
{
    public int Id { get; set; }
    public string Name { get; set; } = null!;
    public int CountryId { get; set; }
    public string CountryName { get; set; } = null!;
}

public class LevelResponse
{
    public int Id { get; set; }
    public string Name { get; set; } = null!;
    public string? Description { get; set; }
}

public class MistakeTypeResponse
{
    public int Id { get; set; }
    public string Name { get; set; } = null!;
    public string? Description { get; set; }
    public string ColorHex { get; set; } = null!;
}

public class AppointmentTypeResponse
{
    public int Id { get; set; }
    public string Name { get; set; } = null!;
    public int DefaultMinutes { get; set; }
}

public class ScheduleSlotResponse
{
    public int Id { get; set; }
    public DayOfWeek DayOfWeek { get; set; }
    public TimeOnly StartTime { get; set; }
    public TimeOnly EndTime { get; set; }
    public int SlotMinutes { get; set; }
}

public class SurahResponse
{
    public int Id { get; set; }
    public string NameArabic { get; set; } = null!;
    public string NameBosnian { get; set; } = null!;
    public string Meaning { get; set; } = null!;
    public int AyahCount { get; set; }
    public string RevelationType { get; set; } = null!;
}

public class AyahResponse
{
    public int Id { get; set; }
    public int SurahId { get; set; }
    public int NumberInSurah { get; set; }
    public string ArabicText { get; set; } = null!;
    public int JuzNumber { get; set; }
    public int PageNumber { get; set; }
    /// <summary>Riječi ajeta za označavanje grešaka (WordIndex = pozicija u ovoj listi).</summary>
    public List<string> Words { get; set; } = new();
}
