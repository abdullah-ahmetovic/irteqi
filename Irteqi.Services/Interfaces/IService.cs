using Irteqi.Model;
using Irteqi.Model.SearchObjects;

namespace Irteqi.Services.Interfaces;

/// <summary>Čitanje: lista sa pretragom i paginacijom, te jedan zapis po Id-u.</summary>
public interface IService<TModel, TSearch> where TSearch : BaseSearchObject
{
    Task<PagedResult<TModel>> GetPagedAsync(TSearch search, CancellationToken ct = default);
    Task<TModel> GetByIdAsync(int id, CancellationToken ct = default);
}

/// <summary>Čitanje + dodavanje, izmjena i brisanje.</summary>
public interface ICRUDService<TModel, TSearch, TInsert, TUpdate> : IService<TModel, TSearch>
    where TSearch : BaseSearchObject
{
    Task<TModel> InsertAsync(TInsert request, CancellationToken ct = default);
    Task<TModel> UpdateAsync(int id, TUpdate request, CancellationToken ct = default);
    Task DeleteAsync(int id, CancellationToken ct = default);
}
