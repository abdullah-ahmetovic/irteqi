using Irteqi.Model.Enums;

namespace Irteqi.Services.Database;

public class Appointment
{
    public int Id { get; set; }
    public int StudentId { get; set; }
    public User Student { get; set; } = null!;
    public int TeacherId { get; set; }
    public User Teacher { get; set; } = null!;
    public int AppointmentTypeId { get; set; }
    public AppointmentType AppointmentType { get; set; } = null!;
    public int ScheduleSlotId { get; set; }
    public ScheduleSlot ScheduleSlot { get; set; } = null!;
    public DateTime StartAt { get; set; }
    public DateTime EndAt { get; set; }
    public AppointmentStatus Status { get; set; }
    public string? StudentNote { get; set; }
    public string? TeacherNote { get; set; }
    public string? CancelReason { get; set; }
    public DateTime CreatedAt { get; set; }
}
