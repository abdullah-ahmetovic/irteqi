namespace Irteqi.Model.SearchObjects;

/// <summary>Zajednički parametri pretrage: stranica, veličina stranice i da li vratiti ukupan broj.</summary>
public class BaseSearchObject
{
    public const int MaxPageSize = 100;

    /// <summary>Redni broj stranice, od 0.</summary>
    public int? Page { get; set; }
    public int? PageSize { get; set; }
    public bool IncludeTotalCount { get; set; } = true;
    /// <summary>Tabele na desktopu: najnoviji zapis na vrhu. Bez ovoga vrijedi redoslijed za padajuće liste (npr. gradovi po nazivu).</summary>
    public bool NewestFirst { get; set; }
}
