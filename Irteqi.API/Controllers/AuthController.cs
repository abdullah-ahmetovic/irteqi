using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using Irteqi.API.Auth;
using Irteqi.Model.Requests;
using Irteqi.Model.Responses;
using Irteqi.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Irteqi.API.Controllers;

[ApiController]
[Route("[controller]")]
public class AuthController : ControllerBase
{
    private readonly IAuthService _authService;
    private readonly IUserService _userService;
    private readonly JwtTokenService _tokens;

    public AuthController(IAuthService authService, IUserService userService, JwtTokenService tokens)
    {
        _authService = authService;
        _userService = userService;
        _tokens = tokens;
    }

    /// <summary>Prijava (podaci u tijelu zahtjeva). Client = Desktop ili Mobile.</summary>
    [HttpPost("login")]
    [AllowAnonymous]
    public async Task<AuthResponse> Login([FromBody] LoginRequest request, CancellationToken ct)
    {
        var user = await _authService.LoginAsync(request, ct);
        return await CreateResponseAsync(user.Id, user, ct);
    }

    /// <summary>Registracija učenika na mobilnoj aplikaciji.</summary>
    [HttpPost("register")]
    [AllowAnonymous]
    public async Task<AuthResponse> Register([FromBody] RegisterRequest request, CancellationToken ct)
    {
        var user = await _authService.RegisterAsync(request, ct);
        return await CreateResponseAsync(user.Id, user, ct);
    }

    /// <summary>Šalje 6-cifreni kod na e-mail (ako nalog postoji).</summary>
    [HttpPost("forgot-password")]
    [AllowAnonymous]
    public async Task<IActionResult> ForgotPassword([FromBody] ForgotPasswordRequest request, CancellationToken ct)
    {
        await _authService.ForgotPasswordAsync(request, ct);
        return Ok(new { message = "Ako nalog sa tim e-mailom postoji, poslali smo kod za promjenu lozinke." });
    }

    [HttpPost("reset-password")]
    [AllowAnonymous]
    public async Task<IActionResult> ResetPassword([FromBody] ResetPasswordRequest request, CancellationToken ct)
    {
        await _authService.ResetPasswordAsync(request, ct);
        return Ok(new { message = "Lozinka je promijenjena. Prijavite se novom lozinkom." });
    }

    /// <summary>Odjava: token se poništava na serveru.</summary>
    [HttpPost("logout")]
    [Authorize]
    public async Task<IActionResult> Logout(CancellationToken ct)
    {
        var jti = User.FindFirstValue(JwtRegisteredClaimNames.Jti)!;
        var userId = int.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier)!);
        var expires = DateTimeOffset.FromUnixTimeSeconds(long.Parse(User.FindFirstValue(JwtRegisteredClaimNames.Exp)!)).UtcDateTime;
        await _authService.LogoutAsync(jti, userId, expires, ct);
        return NoContent();
    }

    private async Task<AuthResponse> CreateResponseAsync(int userId, Services.Database.User user, CancellationToken ct)
    {
        var profile = await _userService.GetByIdAsync(userId, ct);
        var (token, expiresAt) = _tokens.Create(user, profile.Roles);
        return new AuthResponse { Token = token, ExpiresAt = expiresAt, User = profile };
    }
}
