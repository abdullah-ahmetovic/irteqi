namespace Irteqi.Model.Enums;

/// <summary>Zapis na koji se odnosi promjena statusa ili notifikacija (News, Submission i Plan samo za notifikacije).</summary>
public enum AuditEntityType
{
    Enrollment = 0,
    Task = 1,
    Appointment = 2,
    News = 3,
    Submission = 4,
    Plan = 5
}
