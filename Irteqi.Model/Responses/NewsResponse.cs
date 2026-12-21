namespace Irteqi.Model.Responses;

/// <summary>Obavijest akademije (slika se preuzima sa /News/{id}/image).</summary>
public class NewsResponse
{
    public int Id { get; set; }
    public string Title { get; set; } = null!;
    public string Content { get; set; } = null!;
    public DateTime PublishedAt { get; set; }
    public bool IsPublished { get; set; }
    public string AuthorName { get; set; } = null!;
}
