namespace Irteqi.Model.Responses;

public class MistakeResponse
{
    public int Id { get; set; }
    public int AyahId { get; set; }
    public int SurahId { get; set; }
    public int AyahNumber { get; set; }
    public int WordIndex { get; set; }
    public int MistakeTypeId { get; set; }
    public string MistakeTypeName { get; set; } = null!;
    public string ColorHex { get; set; } = null!;
    public int? AudioSecond { get; set; }
    public string? Comment { get; set; }
}
