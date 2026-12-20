namespace Irteqi.Services.Database;

public class AppointmentType
{
    public int Id { get; set; }
    public string Name { get; set; } = null!;
    public int DefaultMinutes { get; set; }
}
