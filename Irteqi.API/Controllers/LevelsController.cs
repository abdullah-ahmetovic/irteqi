using Irteqi.Model.Requests;
using Irteqi.Model.Responses;
using Irteqi.Model.SearchObjects;
using Irteqi.Services;
using Microsoft.AspNetCore.Authorization;

namespace Irteqi.API.Controllers;

[Authorize]
public class LevelsController : BaseCRUDController<LevelResponse, NameSearchObject, LevelUpsertRequest, LevelUpsertRequest>
{
    public LevelsController(ILevelService service) : base(service) { }
}
