namespace Irteqi.Services.Database;

/// <summary>Nivo učenika (Početnik, Srednji, Napredni, Hafiz u ponavljanju).</summary>
public class Level
{
    public int Id { get; set; }
    public string Name { get; set; } = null!;
    public string? Description { get; set; }
}
