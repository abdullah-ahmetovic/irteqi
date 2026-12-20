namespace Irteqi.Services.Database;

/// <summary>Blok fiksnog rasporeda akademije (isti za sve učitelje), npr. ponedjeljak 17:00–19:00 po 20 min.</summary>
public class ScheduleSlot
{
    public int Id { get; set; }
    public DayOfWeek DayOfWeek { get; set; }
    public TimeOnly StartTime { get; set; }
    public TimeOnly EndTime { get; set; }
    public int SlotMinutes { get; set; }
}
