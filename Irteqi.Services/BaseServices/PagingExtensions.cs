using Irteqi.Model;
using Irteqi.Model.SearchObjects;
using Microsoft.EntityFrameworkCore;

namespace Irteqi.Services.BaseServices;

/// <summary>Paginacija na jednom mjestu: za generički BaseService i za servise koji sami prave projekciju (Select).</summary>
public static class PagingExtensions
{
    public static async Task<PagedResult<T>> ToPagedResultAsync<T>(this IQueryable<T> orderedQuery, BaseSearchObject search,
        CancellationToken ct = default)
    {
        var result = new PagedResult<T>();
        if (search.IncludeTotalCount)
            result.Count = await orderedQuery.CountAsync(ct);
        var pageSize = Math.Clamp(search.PageSize ?? 20, 1, BaseSearchObject.MaxPageSize);
        // Gornja granica: ogroman broj stranice ne smije preći opseg tipa int kad se pomnoži sa veličinom stranice.
        var page = Math.Clamp(search.Page ?? 0, 0, int.MaxValue / BaseSearchObject.MaxPageSize);
        result.ResultList = await orderedQuery.Skip(page * pageSize).Take(pageSize).ToListAsync(ct);
        return result;
    }
}
