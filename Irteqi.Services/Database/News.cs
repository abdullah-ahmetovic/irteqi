namespace Irteqi.Services.Database;

/// <summary>Obavijest akademije (naslov, tekst, slika, datum).</summary>
public class News
{
    public int Id { get; set; }
    public string Title { get; set; } = null!;
    public string Content { get; set; } = null!;
    public string ImagePath { get; set; } = null!;
    public DateTime PublishedAt { get; set; }
    public bool IsPublished { get; set; }
    public int AuthorId { get; set; }
    public User Author { get; set; } = null!;
}
