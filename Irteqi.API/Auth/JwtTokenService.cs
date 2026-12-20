using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using System.Text;
using Irteqi.Services.Database;
using Microsoft.IdentityModel.Tokens;

namespace Irteqi.API.Auth;

/// <summary>Podešavanja tokena iz .env (JWT_KEY, JWT_ISSUER, JWT_AUDIENCE, JWT_EXPIRES_HOURS) — čitaju se jednom.</summary>
public class JwtSettings
{
    public required string Key { get; init; }
    public required string Issuer { get; init; }
    public required string Audience { get; init; }
    public required int ExpiresHours { get; init; }

    public SymmetricSecurityKey SigningKey => new(Encoding.UTF8.GetBytes(Key));

    public static JwtSettings FromEnvironment()
    {
        static string Get(string name) => Environment.GetEnvironmentVariable(name)
            ?? throw new InvalidOperationException($"U .env fajlu nedostaje {name}.");

        var key = Get("JWT_KEY");
        if (key.Length < 32)
            throw new InvalidOperationException("JWT_KEY mora imati najmanje 32 znaka.");
        return new JwtSettings
        {
            Key = key,
            Issuer = Get("JWT_ISSUER"),
            Audience = Get("JWT_AUDIENCE"),
            ExpiresHours = int.Parse(Get("JWT_EXPIRES_HOURS")),
        };
    }
}

public class JwtTokenService
{
    private readonly JwtSettings _settings;

    public JwtTokenService(JwtSettings settings)
    {
        _settings = settings;
    }

    /// <summary>Token sadrži Id korisnika (sub), korisničko ime, uloge i jedinstveni JTI (za odjavu).</summary>
    public (string Token, DateTime ExpiresAt) Create(User user, IEnumerable<string> roles)
    {
        var expiresAt = DateTime.UtcNow.AddHours(_settings.ExpiresHours);
        var claims = new List<Claim>
        {
            new(JwtRegisteredClaimNames.Sub, user.Id.ToString()),
            new(JwtRegisteredClaimNames.UniqueName, user.Username),
            new(JwtRegisteredClaimNames.Jti, Guid.NewGuid().ToString("N")),
        };
        claims.AddRange(roles.Select(r => new Claim(ClaimTypes.Role, r)));

        var token = new JwtSecurityToken(
            issuer: _settings.Issuer,
            audience: _settings.Audience,
            claims: claims,
            expires: expiresAt,
            signingCredentials: new SigningCredentials(_settings.SigningKey, SecurityAlgorithms.HmacSha256));
        return (new JwtSecurityTokenHandler().WriteToken(token), expiresAt);
    }
}
