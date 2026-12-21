namespace Irteqi.Model.Responses;

/// <summary>Prijedlog nastavka za novo gradivo (pomoć pri unosu zadatka, nije dio sistema preporuke).</summary>
public class NextMaterialSuggestion
{
    public int SurahId { get; set; }
    public string SurahName { get; set; } = null!;
    public int AyahFrom { get; set; }
    public int AyahCount { get; set; }
}
