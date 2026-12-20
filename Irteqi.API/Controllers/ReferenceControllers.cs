using Irteqi.Model;
using Irteqi.Model.Requests;
using Irteqi.Model.Responses;
using Irteqi.Model.SearchObjects;
using Irteqi.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Irteqi.API.Controllers;

// Referentni podaci: čitanje za sve prijavljene korisnike (trebaju za padajuće liste),
// dodavanje, izmjena i brisanje samo za administratora.

public class CountriesController : BaseCRUDController<CountryResponse, NameSearchObject, CountryUpsertRequest, CountryUpsertRequest>
{
    public CountriesController(ICountryService service) : base(service) { }
}

public class CitiesController : BaseCRUDController<CityResponse, CitySearchObject, CityUpsertRequest, CityUpsertRequest>
{
    public CitiesController(ICityService service) : base(service) { }
}

public class LevelsController : BaseCRUDController<LevelResponse, NameSearchObject, LevelUpsertRequest, LevelUpsertRequest>
{
    public LevelsController(ILevelService service) : base(service) { }
}

public class MistakeTypesController : BaseCRUDController<MistakeTypeResponse, NameSearchObject, MistakeTypeUpsertRequest, MistakeTypeUpsertRequest>
{
    public MistakeTypesController(IMistakeTypeService service) : base(service) { }
}

public class AppointmentTypesController : BaseCRUDController<AppointmentTypeResponse, NameSearchObject, AppointmentTypeUpsertRequest, AppointmentTypeUpsertRequest>
{
    public AppointmentTypesController(IAppointmentTypeService service) : base(service) { }
}

public class ScheduleSlotsController : BaseCRUDController<ScheduleSlotResponse, ScheduleSlotSearchObject, ScheduleSlotUpsertRequest, ScheduleSlotUpsertRequest>
{
    public ScheduleSlotsController(IScheduleSlotService service) : base(service) { }
}

public class RolesController : BaseController<RoleResponse, BaseSearchObject>
{
    public RolesController(IRoleService service) : base(service) { }
}

public class AyahsController : BaseController<AyahResponse, AyahSearchObject>
{
    public AyahsController(IAyahService service) : base(service) { }
}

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
