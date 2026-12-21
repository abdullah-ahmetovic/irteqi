using System.Linq.Expressions;
using Irteqi.Model;
using Irteqi.Model.Enums;
using Irteqi.Model.Exceptions;
using Irteqi.Model.Requests;
using Irteqi.Model.Responses;
using Irteqi.Model.SearchObjects;
using Irteqi.Services.BaseServices;
using Irteqi.Services.Database;
using Irteqi.Services.Storage;
using Microsoft.EntityFrameworkCore;

namespace Irteqi.Services;

public interface INewsService
{
    Task<PagedResult<NewsResponse>> GetPagedAsync(NewsSearchObject search, CancellationToken ct = default);
    Task<NewsResponse> GetByIdAsync(int id, CancellationToken ct = default);
    /// <summary>Nova obavijest — slika je obavezna.</summary>
    Task<NewsResponse> InsertAsync(NewsUpsertRequest request, Stream image, string contentType, long length, CancellationToken ct = default);
    /// <summary>Izmjena; slika se mijenja samo ako je poslana nova.</summary>
    Task<NewsResponse> UpdateAsync(int id, NewsUpsertRequest request, Stream? image, string? contentType, long length, CancellationToken ct = default);
    Task DeleteAsync(int id, CancellationToken ct = default);
    Task<(Stream Stream, string MimeType)> OpenImageAsync(int id, CancellationToken ct = default);
}

/// <summary>Obavijesti akademije (D12, M10). Učenici vide samo objavljene obavijesti čiji je datum objave prošao.</summary>
public class NewsService : INewsService
{
    private readonly IrteqiDbContext _context;
    private readonly IAccessService _access;
    private readonly IFileStorage _storage;
    private readonly INotificationService _notifications;

    public NewsService(IrteqiDbContext context, IAccessService access, IFileStorage storage, INotificationService notifications)
    {
        _context = context;
        _access = access;
        _storage = storage;
        _notifications = notifications;
    }

    private static readonly Expression<Func<News, NewsResponse>> ToResponse = x => new NewsResponse
    {
        Id = x.Id,
        Title = x.Title,
        Content = x.Content,
        PublishedAt = x.PublishedAt,
        IsPublished = x.IsPublished,
        AuthorName = x.Author.FirstName + " " + x.Author.LastName,
    };

    public Task<PagedResult<NewsResponse>> GetPagedAsync(NewsSearchObject search, CancellationToken ct = default)
    {
        var query = Visible();
        if (!string.IsNullOrWhiteSpace(search.Title))
            query = query.Where(x => x.Title.Contains(search.Title));
        return query.OrderByDescending(x => x.PublishedAt).ThenByDescending(x => x.Id).Select(ToResponse).ToPagedResultAsync(search, ct);
    }

    public async Task<NewsResponse> GetByIdAsync(int id, CancellationToken ct = default) =>
        await Visible().Where(x => x.Id == id).Select(ToResponse).FirstOrDefaultAsync(ct)
        ?? throw new NotFoundException("Obavijest ne postoji.");

    public async Task<NewsResponse> InsertAsync(NewsUpsertRequest request, Stream image, string contentType, long length, CancellationToken ct = default)
    {
        var path = await ImageFileValidator.ValidateAndSaveAsync(_storage, image, contentType, length, "news", ct);
        var news = new News
        {
            Title = request.Title,
            Content = request.Content,
            PublishedAt = DateTime.SpecifyKind(request.PublishedAt!.Value.ToUniversalTime(), DateTimeKind.Utc),
            IsPublished = request.IsPublished,
            ImagePath = path,
            AuthorId = _access.CurrentUserId,
        };
        _context.News.Add(news);
        await _context.SaveChangesAsync(ct);
        if (news.IsPublished)
            await NotifyStudentsAsync(news, ct);
        return await GetByIdAsync(news.Id, ct);
    }

    public async Task<NewsResponse> UpdateAsync(int id, NewsUpsertRequest request, Stream? image, string? contentType, long length,
        CancellationToken ct = default)
    {
        var news = await _context.News.FindAsync([id], ct) ?? throw new NotFoundException("Obavijest ne postoji.");
        var wasPublished = news.IsPublished;
        string? oldPath = null;
        if (image is not null)
        {
            oldPath = news.ImagePath;
            news.ImagePath = await ImageFileValidator.ValidateAndSaveAsync(_storage, image, contentType ?? "", length, "news", ct);
        }
        news.Title = request.Title;
        news.Content = request.Content;
        news.PublishedAt = DateTime.SpecifyKind(request.PublishedAt!.Value.ToUniversalTime(), DateTimeKind.Utc);
        news.IsPublished = request.IsPublished;
        await _context.SaveChangesAsync(ct);

        if (oldPath is not null)
            _storage.Delete(oldPath);
        if (!wasPublished && news.IsPublished)
            await NotifyStudentsAsync(news, ct);
        return await GetByIdAsync(id, ct);
    }

    public async Task DeleteAsync(int id, CancellationToken ct = default)
    {
        var news = await _context.News.FindAsync([id], ct) ?? throw new NotFoundException("Obavijest ne postoji.");
        _context.News.Remove(news);
        await _context.SaveChangesAsync(ct);
        _storage.Delete(news.ImagePath);
    }

    public async Task<(Stream Stream, string MimeType)> OpenImageAsync(int id, CancellationToken ct = default)
    {
        var path = await Visible().Where(x => x.Id == id).Select(x => x.ImagePath).FirstOrDefaultAsync(ct)
            ?? throw new NotFoundException("Obavijest ne postoji.");
        return (_storage.OpenRead(path), ImageFileValidator.MimeTypeOf(path));
    }

    /// <summary>Notifikacija svim učenicima kada je obavijest objavljena (ako joj je datum objave već nastupio).</summary>
    private async Task NotifyStudentsAsync(News news, CancellationToken ct)
    {
        if (news.PublishedAt > DateTime.UtcNow)
            return;
        await _notifications.AddForRoleAsync(Roles.Student, "Nova obavijest", news.Title, NotificationType.News, ct: ct);
        await _context.SaveChangesAsync(ct);
    }

    private IQueryable<News> Visible()
    {
        var query = _context.News.AsNoTracking();
        if (_access.IsAdmin || _access.IsTeacher)
            return query;
        var now = DateTime.UtcNow;
        return query.Where(x => x.IsPublished && x.PublishedAt <= now);
    }
}
