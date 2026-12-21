namespace Irteqi.Model.Responses;

/// <summary>Jedna preporuka za ponavljanje sa objašnjenjem (zašto je predložena).</summary>
public class RecommendationResponse
{
    public int MemorizedSegmentId { get; set; }
    public int SurahId { get; set; }
    public string SurahName { get; set; } = null!;
    public int AyahFrom { get; set; }
    public int AyahTo { get; set; }
    /// <summary>Prioritet 0–1 (veći = hitnije).</summary>
    public double Priority { get; set; }
    public double OverdueFactor { get; set; }
    public double MistakesFactor { get; set; }
    public double WeakGradeFactor { get; set; }
    public DateTime? LastRevisedAt { get; set; }
    public int IntervalDays { get; set; }
    public List<string> Explanations { get; set; } = new();
}
