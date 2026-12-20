using Irteqi.Model;
using Irteqi.Model.SearchObjects;
using Irteqi.Services.Interfaces;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Irteqi.API.Controllers;

/// <summary>Generički kontroler za čitanje (kao na vježbama). Svi endpointi traže prijavu.</summary>
[ApiController]
[Route("[controller]")]
[Authorize]
public abstract class BaseController<TModel, TSearch> : ControllerBase where TSearch : BaseSearchObject
{
    protected readonly IService<TModel, TSearch> Service;

    protected BaseController(IService<TModel, TSearch> service)
    {
        Service = service;
    }

    [HttpGet]
    public virtual Task<PagedResult<TModel>> Get([FromQuery] TSearch search, CancellationToken ct) =>
        Service.GetPagedAsync(search, ct);

    [HttpGet("{id:int}")]
    public virtual Task<TModel> GetById(int id, CancellationToken ct) => Service.GetByIdAsync(id, ct);
}

/// <summary>Generički CRUD kontroler. Izmjene su podrazumijevano samo za administratora.</summary>
public abstract class BaseCRUDController<TModel, TSearch, TInsert, TUpdate> : BaseController<TModel, TSearch>
    where TSearch : BaseSearchObject
{
    protected new readonly ICRUDService<TModel, TSearch, TInsert, TUpdate> Service;

    protected BaseCRUDController(ICRUDService<TModel, TSearch, TInsert, TUpdate> service) : base(service)
    {
        Service = service;
    }

    [HttpPost]
    [Authorize(Roles = Roles.Admin)]
    public virtual Task<TModel> Insert([FromBody] TInsert request, CancellationToken ct) => Service.InsertAsync(request, ct);

    [HttpPut("{id:int}")]
    [Authorize(Roles = Roles.Admin)]
    public virtual Task<TModel> Update(int id, [FromBody] TUpdate request, CancellationToken ct) => Service.UpdateAsync(id, request, ct);

    [HttpDelete("{id:int}")]
    [Authorize(Roles = Roles.Admin)]
    public virtual async Task<IActionResult> Delete(int id, CancellationToken ct)
    {
        await Service.DeleteAsync(id, ct);
        return NoContent();
    }
}
