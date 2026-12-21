namespace Irteqi.Model.Responses;

public class FreeSlotResponse
{
    public DateTime StartAt { get; set; }
    public DateTime EndAt { get; set; }
    /// <summary>Lokalno vrijeme akademije za prikaz, npr. „17:20“.</summary>
    public string LocalTime { get; set; } = null!;
    public int ScheduleSlotId { get; set; }
}
