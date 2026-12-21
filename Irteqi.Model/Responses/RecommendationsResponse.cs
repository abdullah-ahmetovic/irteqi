namespace Irteqi.Model.Responses;

public class RecommendationsResponse
{
    /// <summary>Poruka kad nema preporuka (npr. učenik još nema naučenog gradiva).</summary>
    public string? Message { get; set; }
    public List<RecommendationResponse> Items { get; set; } = new();
}
