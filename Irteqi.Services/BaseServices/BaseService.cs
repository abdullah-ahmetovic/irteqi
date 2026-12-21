using Irteqi.Model;
using Irteqi.Model.Exceptions;
using Irteqi.Model.SearchObjects;
using Irteqi.Services.Database;
using Irteqi.Services.Interfaces;
using Mapster;
using Microsoft.EntityFrameworkCore;

namespace Irteqi.Services.BaseServices;

/// <summary>
/// Generički servis za čitanje: naslijeđeni servis u <see cref="AddFilter"/> dodaje svoje filtere,
/// a ovdje se rade paginacija, brojanje i mapiranje u DTO (Mapster).
/// </summary>
public abstract class BaseService<TModel, TSearch, TDbEntity> : IService<TModel, TSearch>
    where TSearch : BaseSearchObject
    where TDbEntity : class
{
    protected readonly IrteqiDbContext Context;

    protected BaseService(IrteqiDbContext context)
    {
        Context = context;
    }

    public virtual async Task<PagedResult<TModel>> GetPagedAsync(TSearch search, CancellationToken ct = default)
    {
        var query = AddFilter(search, AddInclude(Context.Set<TDbEntity>().AsNoTracking()));

        var result = new PagedResult<TModel>();
        if (search.IncludeTotalCount)
            result.Count = await query.CountAsync(ct);

        var pageSize = Math.Clamp(search.PageSize ?? 20, 1, BaseSearchObject.MaxPageSize);
        var page = Math.Max(search.Page ?? 0, 0);
        var ordered = search.NewestFirst ? query.OrderByDescending(e => EF.Property<int>(e, "Id")) : ApplyOrder(query);
        var list = await ordered.Skip(page * pageSize).Take(pageSize).ToListAsync(ct);

        result.ResultList = list.Adapt<List<TModel>>();
        return result;
    }

    public virtual async Task<TModel> GetByIdAsync(int id, CancellationToken ct = default)
    {
        var entity = await AddInclude(Context.Set<TDbEntity>().AsNoTracking())
            .FirstOrDefaultAsync(e => EF.Property<int>(e, "Id") == id, ct)
            ?? throw new NotFoundException();
        return entity.Adapt<TModel>();
    }

    /// <summary>Filteri iz search objekta (npr. pretraga po nazivu).</summary>
    protected virtual IQueryable<TDbEntity> AddFilter(TSearch search, IQueryable<TDbEntity> query) => query;

    /// <summary>Povezani podaci koji trebaju za DTO (npr. naziv države uz grad).</summary>
    protected virtual IQueryable<TDbEntity> AddInclude(IQueryable<TDbEntity> query) => query;

    /// <summary>Redoslijed liste; podrazumijevano po Id-u. Stabilan redoslijed je potreban za paginaciju.</summary>
    protected virtual IQueryable<TDbEntity> ApplyOrder(IQueryable<TDbEntity> query) =>
        query.OrderBy(e => EF.Property<int>(e, "Id"));
}
