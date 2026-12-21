namespace Irteqi.Model.Responses;

public class SegmentResponse
{
    public int Id { get; set; }
    public int SurahId { get; set; }
    public string SurahName { get; set; } = null!;
    public int AyahFrom { get; set; }
    public int AyahTo { get; set; }
}
