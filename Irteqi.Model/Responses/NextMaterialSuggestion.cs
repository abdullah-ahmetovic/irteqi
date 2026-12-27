namespace Irteqi.Model.Responses;

/// <summary>Prvi dio sure koji učenik još nije naučio i koji mu nije zadan (pomoć pri unosu zadatka, nije dio sistema preporuke).</summary>
public class NextMaterialSuggestion
{
    public int SurahId { get; set; }
    public string SurahName { get; set; } = null!;
    public int AyahFrom { get; set; }
    /// <summary>Kraj slobodnog dijela; učitelj obično zadaje samo njegov početak.</summary>
    public int AyahTo { get; set; }
}
