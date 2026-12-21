using Irteqi.Model.Requests;
using Irteqi.Model.Responses;
using Irteqi.Model.SearchObjects;
using Irteqi.Services;
using Microsoft.AspNetCore.Authorization;

namespace Irteqi.API.Controllers;

[Authorize]
public class MistakeTypesController : BaseCRUDController<MistakeTypeResponse, NameSearchObject, MistakeTypeUpsertRequest, MistakeTypeUpsertRequest>
{
    public MistakeTypesController(IMistakeTypeService service) : base(service) { }
}
