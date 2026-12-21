using Irteqi.Model.Requests;
using Irteqi.Model.Responses;
using Irteqi.Model.SearchObjects;
using Irteqi.Services;
using Microsoft.AspNetCore.Authorization;

namespace Irteqi.API.Controllers;

[Authorize]
public class AyahsController : BaseController<AyahResponse, AyahSearchObject>
{
    public AyahsController(IAyahService service) : base(service) { }
}
