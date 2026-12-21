using Irteqi.Model.Requests;
using Irteqi.Model.Responses;
using Irteqi.Model.SearchObjects;
using Irteqi.Services;
using Microsoft.AspNetCore.Authorization;

namespace Irteqi.API.Controllers;

// Referentni podaci: čitanje za sve prijavljene korisnike (trebaju za padajuće liste),
// dodavanje, izmjena i brisanje samo za administratora.

[Authorize]
public class CountriesController : BaseCRUDController<CountryResponse, NameSearchObject, CountryUpsertRequest, CountryUpsertRequest>
{
    public CountriesController(ICountryService service) : base(service) { }
}
