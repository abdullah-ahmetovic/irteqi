using Irteqi.Model.Requests;
using Irteqi.Model.Responses;
using Irteqi.Model.SearchObjects;
using Irteqi.Services;
using Microsoft.AspNetCore.Authorization;

namespace Irteqi.API.Controllers;

[Authorize]
public class ScheduleSlotsController : BaseCRUDController<ScheduleSlotResponse, ScheduleSlotSearchObject, ScheduleSlotUpsertRequest, ScheduleSlotUpsertRequest>
{
    public ScheduleSlotsController(IScheduleSlotService service) : base(service) { }
}
