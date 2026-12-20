namespace Irteqi.Services.Database;

/// <summary>Ajet (Tanzil Uthmani tekst, bez izmjena).</summary>
public class Ayah
{
    public int Id { get; set; }
    public int SurahId { get; set; }
    public Surah Surah { get; set; } = null!;
    public int NumberInSurah { get; set; }
    public string ArabicText { get; set; } = null!;
    public int JuzNumber { get; set; }
    public int PageNumber { get; set; }
}
