using Irteqi.Model;
using Irteqi.Model.Exceptions;
using Irteqi.Model.Requests;
using Irteqi.Model.Responses;
using Irteqi.Model.SearchObjects;
using Irteqi.Services;
using Irteqi.Services.Storage;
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

    /// <summary>Ponovna aktivacija deaktiviranog naloga.</summary>
    [HttpPut("{id:int}/activate")]
    [Authorize(Roles = Roles.Admin)]
    public Task<UserResponse> Activate(int id, CancellationToken ct) => _service.ActivateAsync(id, ct);

    [HttpPut("{id:int}/blocked")]
    [Authorize(Roles = Roles.Admin)]
    public Task<UserResponse> SetBlocked(int id, [FromQuery] bool value, CancellationToken ct) =>
        _service.SetBlockedAsync(id, value, ct);

    [HttpGet("me")]
    public Task<UserResponse> GetMe(CancellationToken ct) => _service.GetMeAsync(ct);

    [HttpPut("me")]
    public Task<UserResponse> UpdateMe([FromBody] ProfileUpdateRequest request, CancellationToken ct) =>
        _service.UpdateMeAsync(request, ct);

    /// <summary>Vlastita slika profila (multipart: image); korisnik se čita iz tokena.</summary>
    [HttpPut("me/image")]
    [RequestSizeLimit(ImageFileValidator.MaxBytes + 512 * 1024)]
    public Task<UserResponse> SetMyImage(IFormFile? image, CancellationToken ct) => SaveImageAsync(null, image, ct);

    /// <summary>Administrator mijenja sliku učitelja ili administratora.</summary>
    [HttpPut("{id:int}/image")]
    [Authorize(Roles = Roles.Admin)]
    [RequestSizeLimit(ImageFileValidator.MaxBytes + 512 * 1024)]
    public Task<UserResponse> SetImage(int id, IFormFile? image, CancellationToken ct) => SaveImageAsync(id, image, ct);

    private async Task<UserResponse> SaveImageAsync(int? id, IFormFile? image, CancellationToken ct)
    {
        if (image is null)
            throw new UserException("Odaberite sliku.");
        await using var stream = image.OpenReadStream();
        return await _service.SetImageAsync(id, stream, image.ContentType, image.Length, ct);
    }

    [HttpGet("{id:int}/image")]
    public async Task<IActionResult> GetImage(int id, CancellationToken ct)
    {
        var (stream, mimeType) = await _service.OpenImageAsync(id, ct);
        return File(stream, mimeType);
    }

    [HttpPut("me/password")]
    public async Task<IActionResult> ChangeMyPassword([FromBody] ChangePasswordRequest request, CancellationToken ct)
    {
        await _service.ChangeMyPasswordAsync(request, ct);
        return Ok(new { message = "Lozinka je promijenjena." });
    }
}
