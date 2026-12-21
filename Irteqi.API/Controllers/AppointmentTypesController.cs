using Irteqi.Model.Requests;
using Irteqi.Model.Responses;
using Irteqi.Model.SearchObjects;
using Irteqi.Services;
using Microsoft.AspNetCore.Authorization;

namespace Irteqi.API.Controllers;

[Authorize]
public class AppointmentTypesController : BaseCRUDController<AppointmentTypeResponse, NameSearchObject, AppointmentTypeUpsertRequest, AppointmentTypeUpsertRequest>
{
    public AppointmentTypesController(IAppointmentTypeService service) : base(service) { }
}
