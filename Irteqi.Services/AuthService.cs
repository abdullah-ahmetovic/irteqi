using System.Security.Cryptography;
using Irteqi.Model;
using Irteqi.Model.Exceptions;
using Irteqi.Model.Messages;
using Irteqi.Model.Requests;
using Irteqi.Services.Database;
using Irteqi.Services.Messaging;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Caching.Memory;

namespace Irteqi.Services;

public interface IAuthService
{
    /// <summary>Provjerava pristupne podatke i da li korisnik smije koristiti tu aplikaciju (desktop / mobilna).</summary>
    Task<User> LoginAsync(LoginRequest request, CancellationToken ct = default);
    /// <summary>Registracija učenika (uloga se ne prima iz zahtjeva — uvijek je Student).</summary>
    Task<User> RegisterAsync(RegisterRequest request, CancellationToken ct = default);
    Task ForgotPasswordAsync(ForgotPasswordRequest request, CancellationToken ct = default);
    Task ResetPasswordAsync(ResetPasswordRequest request, CancellationToken ct = default);
    /// <summary>Odjava: token (JTI) se upisuje u opozvane, pa ga API više ne prihvata.</summary>
    Task LogoutAsync(string jti, int userId, DateTime expiresAt, CancellationToken ct = default);
    /// <summary>Da li je token još važeći: nije opozvan, a korisnik je aktivan i nije blokiran.</summary>
    Task<bool> IsTokenActiveAsync(string jti, int userId, CancellationToken ct = default);
}

public class AuthService : IAuthService
{
    private const int ResetCodeMinutes = 15;
    private const int MaxResetAttempts = 5;
    private readonly IrteqiDbContext _context;
    private readonly IPasswordHasher<User> _hasher;
    private readonly IMessagePublisher _publisher;
    private readonly IMemoryCache _cache;

    public AuthService(IrteqiDbContext context, IPasswordHasher<User> hasher, IMessagePublisher publisher, IMemoryCache cache)
    {
        _context = context;
        _hasher = hasher;
        _publisher = publisher;
        _cache = cache;
    }

    public async Task<User> LoginAsync(LoginRequest request, CancellationToken ct = default)
    {
        var user = await _context.Users.Include(x => x.UserRoles).ThenInclude(x => x.Role)
            .FirstOrDefaultAsync(x => x.Username == request.Username, ct);
        if (user is null || _hasher.VerifyHashedPassword(user, user.PasswordHash, request.Password) == PasswordVerificationResult.Failed)
            throw new UserException("Pogrešno korisničko ime ili lozinka.");
        if (!user.IsActive)
            throw new UserException("Nalog je deaktiviran. Obratite se administratoru.");
        if (user.IsBlocked)
            throw new UserException("Nalog je blokiran. Obratite se administratoru.");

        var roles = user.UserRoles.Select(r => r.Role.Name).ToList();
        if (request.Client == ClientApp.Desktop && !roles.Contains(Roles.Admin) && !roles.Contains(Roles.Teacher))
            throw new UserException("Desktop aplikacija je namijenjena učiteljima i administratorima.");
        if (request.Client == ClientApp.Mobile && !roles.Contains(Roles.Student))
            throw new UserException("Mobilna aplikacija je namijenjena učenicima. Učitelji i administratori koriste desktop aplikaciju.");

        user.LastLoginAt = DateTime.UtcNow;
        await _context.SaveChangesAsync(ct);
        return user;
    }

    public async Task<User> RegisterAsync(RegisterRequest request, CancellationToken ct = default)
    {
        if (await _context.Users.AnyAsync(x => x.Username == request.Username, ct))
            throw new UserException("Korisničko ime je zauzeto.", nameof(request.Username));
        if (await _context.Users.AnyAsync(x => x.Email == request.Email, ct))
            throw new UserException("Nalog sa ovim e-mailom već postoji.", nameof(request.Email));
        if (request.CityId.HasValue && !await _context.Cities.AnyAsync(x => x.Id == request.CityId, ct))
            throw new UserException("Odabrani grad ne postoji.");

        var user = new User
        {
            FirstName = request.FirstName,
            LastName = request.LastName,
            Username = request.Username,
            Email = request.Email,
            Phone = request.Phone,
            CityId = request.CityId,
            IsActive = true,
            CreatedAt = DateTime.UtcNow,
            LastLoginAt = DateTime.UtcNow,
        };
        user.PasswordHash = _hasher.HashPassword(user, request.Password);
        var studentRole = await _context.Roles.SingleAsync(x => x.Name == Roles.Student, ct);
        user.UserRoles.Add(new UserRole { Role = studentRole });

        _context.Users.Add(user);
        await _context.SaveChangesAsync(ct);
        return user;
    }

    public async Task ForgotPasswordAsync(ForgotPasswordRequest request, CancellationToken ct = default)
    {
        // Odgovor je isti bez obzira postoji li e-mail, da se ne bi moglo provjeravati ko ima nalog.
        var user = await _context.Users.FirstOrDefaultAsync(x => x.Email == request.Email && x.IsActive && !x.IsBlocked, ct);
        if (user is null)
            return;

        var now = DateTime.UtcNow;
        await using var transaction = await _context.Database.BeginTransactionAsync(ct);
        // Raniji neiskorišteni kodovi prestaju važiti.
        await _context.PasswordResetTokens.Where(x => x.UserId == user.Id && x.UsedAt == null)
            .ExecuteUpdateAsync(s => s.SetProperty(x => x.UsedAt, now), ct);

        var code = RandomNumberGenerator.GetInt32(0, 1_000_000).ToString("D6");
        _context.PasswordResetTokens.Add(new PasswordResetToken
        {
            UserId = user.Id,
            CodeHash = _hasher.HashPassword(user, code),
            CreatedAt = now,
            ExpiresAt = now.AddMinutes(ResetCodeMinutes),
        });
        await _context.SaveChangesAsync(ct);
        await transaction.CommitAsync(ct);

        await _publisher.PublishAsync(new PasswordResetRequested
        {
            Email = user.Email,
            FullName = $"{user.FirstName} {user.LastName}",
            Code = code,
            ValidMinutes = ResetCodeMinutes,
        }, ct);
    }

    public async Task ResetPasswordAsync(ResetPasswordRequest request, CancellationToken ct = default)
    {
        const string invalid = "Kod nije ispravan ili je istekao. Zatražite novi kod.";
        var now = DateTime.UtcNow;
        var user = await _context.Users.FirstOrDefaultAsync(x => x.Email == request.Email && x.IsActive && !x.IsBlocked, ct)
            ?? throw new UserException(invalid, nameof(request.Code));
        var token = await _context.PasswordResetTokens
            .Where(x => x.UserId == user.Id && x.UsedAt == null && x.ExpiresAt > now)
            .OrderByDescending(x => x.CreatedAt)
            .FirstOrDefaultAsync(ct);
        if (token is null)
            throw new UserException(invalid, nameof(request.Code));
        if (_hasher.VerifyHashedPassword(user, token.CodeHash, request.Code) == PasswordVerificationResult.Failed)
        {
            // Šestocifreni kod se ne smije moći pogađati: nakon 5 pogrešnih unosa prestaje važiti.
            var key = $"reset-attempts:{token.Id}";
            var attempts = _cache.Get<int>(key) + 1;
            _cache.Set(key, attempts, TimeSpan.FromMinutes(ResetCodeMinutes));
            if (attempts >= MaxResetAttempts)
            {
                token.UsedAt = now;
                await _context.SaveChangesAsync(ct);
            }
            throw new UserException(invalid, nameof(request.Code));
        }

        token.UsedAt = now;
        user.PasswordHash = _hasher.HashPassword(user, request.NewPassword);
        await _context.SaveChangesAsync(ct);
    }

    public async Task LogoutAsync(string jti, int userId, DateTime expiresAt, CancellationToken ct = default)
    {
        var now = DateTime.UtcNow;
        await using var transaction = await _context.Database.BeginTransactionAsync(ct);
        // Usput se brišu opozvani tokeni kojima je ionako istekao rok.
        await _context.RevokedTokens.Where(x => x.ExpiresAt < now).ExecuteDeleteAsync(ct);
        if (!await _context.RevokedTokens.AnyAsync(x => x.Jti == jti, ct))
        {
            _context.RevokedTokens.Add(new RevokedToken { Jti = jti, UserId = userId, ExpiresAt = expiresAt });
            await _context.SaveChangesAsync(ct);
        }
        await transaction.CommitAsync(ct);
        _cache.Set(TokenCache.Revoked(jti), true, TokenCache.Duration);
    }

    public async Task<bool> IsTokenActiveAsync(string jti, int userId, CancellationToken ct = default)
    {
        var revoked = await _cache.GetOrCreateAsync(TokenCache.Revoked(jti), entry =>
        {
            entry.AbsoluteExpirationRelativeToNow = TokenCache.Duration;
            return _context.RevokedTokens.AnyAsync(x => x.Jti == jti, ct);
        });
        return !revoked && await _cache.GetOrCreateAsync(TokenCache.ActiveUser(userId), entry =>
        {
            entry.AbsoluteExpirationRelativeToNow = TokenCache.Duration;
            return _context.Users.AnyAsync(x => x.Id == userId && x.IsActive && !x.IsBlocked, ct);
        });
    }
}
