using Irteqi.Model.Enums;

namespace Irteqi.Model.Responses;

public class AppointmentResponse
{
    public int Id { get; set; }
    public int StudentId { get; set; }
    public string StudentName { get; set; } = null!;
    public string? StudentImagePath { get; set; }
    public int TeacherId { get; set; }
    public string TeacherName { get; set; } = null!;
    public string? TeacherImagePath { get; set; }
    public int AppointmentTypeId { get; set; }
    public string AppointmentTypeName { get; set; } = null!;
    public DateTime StartAt { get; set; }
    public DateTime EndAt { get; set; }
    public AppointmentStatus Status { get; set; }
    public string? StudentNote { get; set; }
    public string? TeacherNote { get; set; }
    public string? CancelReason { get; set; }
    /// <summary>Ko je otkazao termin (učenik, učitelj ili administrator), iz evidencije promjena statusa.</summary>
    public int? CancelledById { get; set; }
    public DateTime CreatedAt { get; set; }
    /// <summary>Da li učenik još smije otkazati (najkasnije 2 sata prije).</summary>
    public bool CanStudentCancel { get; set; }
}
