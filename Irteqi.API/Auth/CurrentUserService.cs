using System.Security.Claims;
using Irteqi.Services.Interfaces;

namespace Irteqi.API.Auth;

/// <summary>Čita prijavljenog korisnika iz JWT tokena trenutnog zahtjeva.</summary>
public class CurrentUserService : ICurrentUserService
{
    private readonly IHttpContextAccessor _accessor;

    public CurrentUserService(IHttpContextAccessor accessor)
    {
        _accessor = accessor;
    }

    private ClaimsPrincipal User => _accessor.HttpContext?.User
        ?? throw new InvalidOperationException("Nema aktivnog HTTP zahtjeva.");

    public int UserId => int.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier)
        ?? throw new UnauthorizedAccessException("Korisnik nije prijavljen."));

    public int? UserIdOrSystem => _accessor.HttpContext is null ? null : UserId;

    public bool IsInRole(string role) => User.IsInRole(role);
}
