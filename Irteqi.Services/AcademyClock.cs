namespace Irteqi.Services;

/// <summary>Vremenska zona akademije (ACADEMY_TIMEZONE, npr. Europe/Sarajevo): raspored je u lokalnom vremenu, baza u UTC.</summary>
public class AcademyClock
{
    private readonly TimeZoneInfo _zone;

    public AcademyClock(string timeZoneId)
    {
        _zone = TimeZoneInfo.FindSystemTimeZoneById(timeZoneId);
    }

    /// <summary>Današnji datum po vremenu akademije (UTC datum kasni do ponoći po lokalnom vremenu).</summary>
    public DateOnly Today => DateOf(DateTime.UtcNow);

    public DateOnly DateOf(DateTime utc) => DateOnly.FromDateTime(ToLocal(utc));

    public DateTime ToUtc(DateOnly date, TimeOnly time) =>
        TimeZoneInfo.ConvertTimeToUtc(date.ToDateTime(time, DateTimeKind.Unspecified), _zone);

    /// <summary>Početak dana (00:00 po vremenu akademije) u UTC-u.</summary>
    public DateTime StartOfDayUtc(DateOnly date) => ToUtc(date, TimeOnly.MinValue);

    public DateTime ToLocal(DateTime utc) => TimeZoneInfo.ConvertTimeFromUtc(DateTime.SpecifyKind(utc, DateTimeKind.Utc), _zone);

    public string Format(DateTime utc) => ToLocal(utc).ToString("dd.MM.yyyy. 'u' HH:mm");
}
