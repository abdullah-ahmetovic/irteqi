namespace Irteqi.Services.Database;

/// <summary>Gradivo koje je učenik naučio prije upisa; pri odobrenju se kopira u MemorizedSegments.</summary>
public class EnrollmentPriorSegment
{
    public int Id { get; set; }
    public int EnrollmentRequestId { get; set; }
    public EnrollmentRequest EnrollmentRequest { get; set; } = null!;
    public int SurahId { get; set; }
    public Surah Surah { get; set; } = null!;
    public int AyahFrom { get; set; }
    public int AyahTo { get; set; }
}
