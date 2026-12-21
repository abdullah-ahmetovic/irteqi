using Irteqi.Model;
using Irteqi.Model.Exceptions;
using Irteqi.Model.Requests;
using Irteqi.Model.Responses;
using Irteqi.Model.SearchObjects;
using Irteqi.Services;
using Irteqi.Services.Reports;
using Irteqi.Services.Storage;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Irteqi.API.Controllers;

[ApiController]
[Route("[controller]")]
[Authorize]
public class NewsController : ControllerBase
{
    private readonly INewsService _service;

    public NewsController(INewsService service)
    {
        _service = service;
    }

    [HttpGet]
    public Task<PagedResult<NewsResponse>> Get([FromQuery] NewsSearchObject search, CancellationToken ct) => _service.GetPagedAsync(search, ct);

    [HttpGet("{id:int}")]
    public Task<NewsResponse> GetById(int id, CancellationToken ct) => _service.GetByIdAsync(id, ct);

    /// <summary>Nova obavijest (multipart: Title, Content, PublishedAt, IsPublished + image). Slika je obavezna.</summary>
    [HttpPost]
    [Authorize(Roles = Roles.Admin)]
    [RequestSizeLimit(ImageFileValidator.MaxBytes + 512 * 1024)]
    public async Task<NewsResponse> Insert([FromForm] NewsUpsertRequest request, IFormFile? image, CancellationToken ct)
    {
        if (image is null)
            throw new UserException("Slika obavijesti je obavezna.");
        await using var stream = image.OpenReadStream();
        return await _service.InsertAsync(request, stream, image.ContentType, image.Length, ct);
    }

    /// <summary>Izmjena obavijesti; nova slika je opcionalna.</summary>
    [HttpPut("{id:int}")]
    [Authorize(Roles = Roles.Admin)]
    [RequestSizeLimit(ImageFileValidator.MaxBytes + 512 * 1024)]
    public async Task<NewsResponse> Update(int id, [FromForm] NewsUpsertRequest request, IFormFile? image, CancellationToken ct)
    {
        await using var stream = image?.OpenReadStream();
        return await _service.UpdateAsync(id, request, stream, image?.ContentType, image?.Length ?? 0, ct);
    }

    [HttpDelete("{id:int}")]
    [Authorize(Roles = Roles.Admin)]
    public async Task<IActionResult> Delete(int id, CancellationToken ct)
    {
        await _service.DeleteAsync(id, ct);
        return NoContent();
    }

    [HttpGet("{id:int}/image")]
    public async Task<IActionResult> GetImage(int id, CancellationToken ct)
    {
        var (stream, mimeType) = await _service.OpenImageAsync(id, ct);
        return File(stream, mimeType);
    }
}
