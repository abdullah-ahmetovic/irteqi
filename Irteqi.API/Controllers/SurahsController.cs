using Irteqi.Model;
using Irteqi.Model.Requests;
using Irteqi.Model.Responses;
using Irteqi.Model.SearchObjects;
using Irteqi.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Irteqi.API.Controllers;

public class SurahsController : BaseController<SurahResponse, SurahSearchObject>
{
    private readonly ISurahService _surahService;

    public SurahsController(ISurahService service) : base(service)
    {
        _surahService = service;
    }

    /// <summary>Mijenjaju se samo bosanski naziv i značenje; arapski tekst se ne uređuje.</summary>
    [HttpPut("{id:int}")]
    [Authorize(Roles = Roles.Admin)]
    public Task<SurahResponse> Update(int id, [FromBody] SurahUpdateRequest request, CancellationToken ct) =>
        _surahService.UpdateAsync(id, request, ct);
}
