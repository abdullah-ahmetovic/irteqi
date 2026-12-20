namespace Irteqi.Services.Database;

/// <summary>Sura (Id = redni broj 1–114). Arapski tekst je nepromjenjiv; uređuju se samo bosanski naziv i značenje.</summary>
public class Surah
{
    public int Id { get; set; }
    public string NameArabic { get; set; } = null!;
    public string NameBosnian { get; set; } = null!;
    public string Meaning { get; set; } = null!;
    public int AyahCount { get; set; }
    public string RevelationType { get; set; } = null!;

    public ICollection<Ayah> Ayahs { get; set; } = new List<Ayah>();
}
