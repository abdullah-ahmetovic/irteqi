using Irteqi.Model;
using Irteqi.Model.Requests;
using Irteqi.Model.Responses;
using Irteqi.Model.SearchObjects;
using Irteqi.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Irteqi.API.Controllers;

/// <summary>Upravljanje korisnicima (administrator) i vlastiti profil (svaki prijavljeni korisnik).</summary>
[ApiController]
[Route("[controller]")]
[Authorize]
public class UsersController : ControllerBase
{
    private readonly IUserService _service;

    public UsersController(IUserService service)
    {
        _service = service;
    }

    [HttpGet]
    [Authorize(Roles = Roles.Admin)]
    public Task<PagedResult<UserResponse>> Get([FromQuery] UserSearchObject search, CancellationToken ct) =>
        _service.GetPagedAsync(search, ct);

    [HttpGet("{id:int}")]
    [Authorize(Roles = Roles.Admin)]
    public Task<UserResponse> GetById(int id, CancellationToken ct) => _service.GetByIdAsync(id, ct);

    [HttpPost]
    [Authorize(Roles = Roles.Admin)]
    public Task<UserResponse> Insert([FromBody] UserInsertRequest request, CancellationToken ct) => _service.InsertAsync(request, ct);

    [HttpPut("{id:int}")]
    [Authorize(Roles = Roles.Admin)]
    public Task<UserResponse> Update(int id, [FromBody] UserUpdateRequest request, CancellationToken ct) =>
        _service.UpdateAsync(id, request, ct);

    [HttpDelete("{id:int}")]
    [Authorize(Roles = Roles.Admin)]
    public async Task<IActionResult> Delete(int id, CancellationToken ct) =>
        Ok(new { message = await _service.DeleteOrDeactivateAsync(id, ct) });

    [HttpPut("{id:int}/blocked")]
    [Authorize(Roles = Roles.Admin)]
    public Task<UserResponse> SetBlocked(int id, [FromQuery] bool value, CancellationToken ct) =>
        _service.SetBlockedAsync(id, value, ct);

    [HttpGet("me")]
    public Task<UserResponse> GetMe(CancellationToken ct) => _service.GetMeAsync(ct);

    [HttpPut("me")]
    public Task<UserResponse> UpdateMe([FromBody] ProfileUpdateRequest request, CancellationToken ct) =>
        _service.UpdateMeAsync(request, ct);

    [HttpPut("me/password")]
    public async Task<IActionResult> ChangeMyPassword([FromBody] ChangePasswordRequest request, CancellationToken ct)
    {
        await _service.ChangeMyPasswordAsync(request, ct);
        return Ok(new { message = "Lozinka je promijenjena." });
    }
}
