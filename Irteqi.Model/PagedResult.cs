namespace Irteqi.Model;

/// <summary>Jedna stranica rezultata i (opcionalno) ukupan broj zapisa.</summary>
public class PagedResult<T>
{
    public List<T> ResultList { get; set; } = new();
    public int? Count { get; set; }
}
