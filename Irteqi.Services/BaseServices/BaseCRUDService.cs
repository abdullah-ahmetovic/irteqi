using Irteqi.Model.Exceptions;
using Irteqi.Model.SearchObjects;
using Irteqi.Services.Database;
using Irteqi.Services.Interfaces;
using Mapster;

namespace Irteqi.Services.BaseServices;

/// <summary>
/// Generički CRUD servis. Naslijeđeni servis provjerava poslovna pravila u Before* metodama
/// i u <see cref="CountUsagesAsync"/> kaže koliko zapisa koristi stavku koja se briše.
/// </summary>
public abstract class BaseCRUDService<TModel, TSearch, TDbEntity, TInsert, TUpdate>
    : BaseService<TModel, TSearch, TDbEntity>, ICRUDService<TModel, TSearch, TInsert, TUpdate>
    where TSearch : BaseSearchObject
    where TDbEntity : class, new()
{
    protected BaseCRUDService(IrteqiDbContext context) : base(context) { }

    public virtual async Task<TModel> InsertAsync(TInsert request, CancellationToken ct = default)
    {
        var entity = request.Adapt<TDbEntity>()!;
        await BeforeInsertAsync(request, entity, ct);
        Context.Add(entity);
        await Context.SaveChangesAsync(ct);
        return await GetByIdAsync(GetId(entity), ct);
    }

    public virtual async Task<TModel> UpdateAsync(int id, TUpdate request, CancellationToken ct = default)
    {
        var entity = await Context.Set<TDbEntity>().FindAsync([id], ct) ?? throw new NotFoundException();
        await BeforeUpdateAsync(request, entity, ct);
        request.Adapt(entity);
        await Context.SaveChangesAsync(ct);
        return await GetByIdAsync(id, ct);
    }

    public virtual async Task DeleteAsync(int id, CancellationToken ct = default)
    {
        var entity = await Context.Set<TDbEntity>().FindAsync([id], ct) ?? throw new NotFoundException();
        var usages = await CountUsagesAsync(entity, ct);
        if (usages > 0)
            throw new UserException($"Nije moguće obrisati: koristi ga {usages} zapisa.");
        Context.Remove(entity);
        await Context.SaveChangesAsync(ct);
    }

    protected virtual Task BeforeInsertAsync(TInsert request, TDbEntity entity, CancellationToken ct) => Task.CompletedTask;
    protected virtual Task BeforeUpdateAsync(TUpdate request, TDbEntity entity, CancellationToken ct) => Task.CompletedTask;
    protected virtual Task<int> CountUsagesAsync(TDbEntity entity, CancellationToken ct) => Task.FromResult(0);

    private int GetId(TDbEntity entity) => (int)Context.Entry(entity).Property("Id").CurrentValue!;
}
