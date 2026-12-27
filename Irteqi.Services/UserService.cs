using System.Data;
using Irteqi.Model;
using Irteqi.Model.Enums;
using Irteqi.Model.Exceptions;
using Irteqi.Model.Requests;
using Irteqi.Model.Responses;
using Irteqi.Model.SearchObjects;
using Irteqi.Services.BaseServices;
using Irteqi.Services.Database;
using Irteqi.Services.Interfaces;
using Irteqi.Services.StateMachine;
using Irteqi.Services.Storage;
using Mapster;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Caching.Memory;

namespace Irteqi.Services;

public interface IUserService : IService<UserResponse, UserSearchObject>
{
    Task<UserResponse> InsertAsync(UserInsertRequest request, CancellationToken ct = default);
    Task<UserResponse> UpdateAsync(int id, UserUpdateRequest request, CancellationToken ct = default);
    /// <summary>
    /// Briše korisnika bez zapisa; korisnika sa zapisima deaktivira. Vraća poruku šta je urađeno.
    /// Učitelj sa aktivnim učenicima se ne može deaktivirati, a učeniku se deaktivacijom završava članstvo.
    /// </summary>
    Task<string> DeleteOrDeactivateAsync(int id, CancellationToken ct = default);
    /// <summary>Ponovo aktivira deaktiviran nalog; korisnik se prijavljuje postojećim podacima.</summary>
    Task<UserResponse> ActivateAsync(int id, CancellationToken ct = default);
    Task<UserResponse> SetBlockedAsync(int id, bool blocked, CancellationToken ct = default);

    Task<UserResponse> GetMeAsync(CancellationToken ct = default);
    Task<UserResponse> UpdateMeAsync(ProfileUpdateRequest request, CancellationToken ct = default);
    Task ChangeMyPasswordAsync(ChangePasswordRequest request, CancellationToken ct = default);

    /// <summary>Slika profila: korisnik mijenja svoju, administrator i slike učitelja/administratora.</summary>
    Task<UserResponse> SetImageAsync(int? id, Stream content, string contentType, long length, CancellationToken ct = default);
    /// <summary>Slika profila uz provjeru prava (vlastita, učitelja i administratora svima, učenika njegovom učitelju i administratoru).</summary>
    Task<(Stream Stream, string MimeType)> OpenImageAsync(int userId, CancellationToken ct = default);
}

/// <summary>
/// Upravljanje korisnicima. Administrator kreira učitelje i administratore (učenik se registruje sam);
/// svaki korisnik mijenja samo svoj profil i lozinku (Id uvijek iz tokena).
/// </summary>
public class UserService : BaseService<UserResponse, UserSearchObject, User>, IUserService
{
    private readonly ICurrentUserService _currentUser;
    private readonly IPasswordHasher<User> _hasher;
    private readonly IFileStorage _storage;
    private readonly IAccessService _access;
    private readonly IStatusChangeService _statusChange;
    private readonly IMembershipCloser _membership;
    private readonly IMemoryCache _cache;

    public UserService(IrteqiDbContext context, ICurrentUserService currentUser, IPasswordHasher<User> hasher, IFileStorage storage,
        IAccessService access, IStatusChangeService statusChange, IMembershipCloser membership, IMemoryCache cache) : base(context)
    {
        _currentUser = currentUser;
        _hasher = hasher;
        _storage = storage;
        _access = access;
        _statusChange = statusChange;
        _membership = membership;
        _cache = cache;
    }

    protected override IQueryable<User> AddInclude(IQueryable<User> query) =>
        query.Include(x => x.City).Include(x => x.TeacherProfile).Include(x => x.UserRoles).ThenInclude(x => x.Role);

    protected override IQueryable<User> AddFilter(UserSearchObject search, IQueryable<User> query)
    {
        if (!string.IsNullOrWhiteSpace(search.Text))
            query = query.Where(x => (x.FirstName + " " + x.LastName).Contains(search.Text) ||
                                     x.Username.Contains(search.Text) || x.Email.Contains(search.Text));
        if (!string.IsNullOrWhiteSpace(search.Role))
            query = query.Where(x => x.UserRoles.Any(r => r.Role.Name == search.Role));
        if (search.IsBlocked.HasValue)
            query = query.Where(x => x.IsBlocked == search.IsBlocked);
        if (search.IsActive.HasValue)
            query = query.Where(x => x.IsActive == search.IsActive);
        return query;
    }

    protected override IQueryable<User> ApplyOrder(IQueryable<User> query) =>
        query.OrderBy(x => x.LastName).ThenBy(x => x.FirstName).ThenBy(x => x.Id);

    public override async Task<PagedResult<UserResponse>> GetPagedAsync(UserSearchObject search, CancellationToken ct = default)
    {
        var page = await base.GetPagedAsync(search, ct);
        await FillActiveStudentsAsync(page.ResultList, ct);
        return page;
    }

    public override async Task<UserResponse> GetByIdAsync(int id, CancellationToken ct = default)
    {
        var user = await base.GetByIdAsync(id, ct);
        await FillActiveStudentsAsync([user], ct);
        return user;
    }

    /// <summary>Učiteljima upisuje broj trenutnih učenika (jednim upitom za cijelu stranicu).</summary>
    private async Task FillActiveStudentsAsync(List<UserResponse> users, CancellationToken ct)
    {
        var teachers = users.Where(x => x.TeacherProfile is not null).ToList();
        var ids = teachers.Select(x => x.Id).ToList();
        var counts = await ActiveStudents().Where(x => ids.Contains(x.AssignedTeacherId!.Value))
            .GroupBy(x => x.AssignedTeacherId!.Value)
            .Select(g => new { TeacherId = g.Key, Count = g.Count() })
            .ToDictionaryAsync(x => x.TeacherId, x => x.Count, ct);
        foreach (var teacher in teachers)
            teacher.TeacherProfile!.ActiveStudents = counts.GetValueOrDefault(teacher.Id);
    }

    /// <summary>Odobreni upisi: učenici koji trenutno imaju učitelja.</summary>
    private IQueryable<EnrollmentRequest> ActiveStudents() => Context.EnrollmentRequests.Where(x => x.Status == EnrollmentStatus.Confirmed);

    public async Task<UserResponse> InsertAsync(UserInsertRequest request, CancellationToken ct = default)
    {
        if (request.Role != Roles.Teacher && request.Role != Roles.Admin)
            throw new UserException("Administrator može dodati samo učitelja ili administratora. Učenik se registruje sam.");
        if (request.Role == Roles.Teacher && request.TeacherProfile is null)
            throw new UserException("Za učitelja je potrebno unijeti kapacitet (broj učenika).");
        await EnsureUniqueAsync(request.Username, request.Email, 0, ct);
        await EnsureCityExistsAsync(request.CityId, ct);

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
        };
        user.PasswordHash = _hasher.HashPassword(user, request.Password);
        var role = await Context.Roles.SingleAsync(x => x.Name == request.Role, ct);
        user.UserRoles.Add(new UserRole { Role = role });
        if (request.Role == Roles.Teacher)
            user.TeacherProfile = request.TeacherProfile!.Adapt<TeacherProfile>();

        Context.Users.Add(user);
        await Context.SaveChangesAsync(ct);
        return await GetByIdAsync(user.Id, ct);
    }

    public async Task<UserResponse> UpdateAsync(int id, UserUpdateRequest request, CancellationToken ct = default)
    {
        var user = await Context.Users.Include(x => x.TeacherProfile).Include(x => x.UserRoles).ThenInclude(x => x.Role)
            .FirstOrDefaultAsync(x => x.Id == id, ct) ?? throw new NotFoundException("Korisnik ne postoji.");
        if (user.UserRoles.Any(r => r.Role.Name == Roles.Student))
            throw new UserException("Podatke učenika mijenja sam učenik kroz mobilnu aplikaciju.");
        await EnsureUniqueAsync(user.Username, request.Email, id, ct);
        await EnsureCityExistsAsync(request.CityId, ct);

        ApplyPersonalData(user, request);

        // Administrator ne unosi staru lozinku; nova se postavlja samo ako je uključeno „Izmijeni lozinku“.
        if (request.ChangePassword)
        {
            if (string.IsNullOrEmpty(request.Password))
                throw new UserException("Unesite novu lozinku.");
            user.PasswordHash = _hasher.HashPassword(user, request.Password);
        }

        if (user.TeacherProfile is not null && request.TeacherProfile is not null)
        {
            var activeStudents = await ActiveStudents().CountAsync(x => x.AssignedTeacherId == id, ct);
            if (request.TeacherProfile.MaxStudents < activeStudents)
                throw new UserException($"Kapacitet ne može biti manji od broja trenutnih učenika ({activeStudents}).", nameof(TeacherProfileRequest.MaxStudents));
            request.TeacherProfile.Adapt(user.TeacherProfile);
        }

        await Context.SaveChangesAsync(ct);
        return await GetByIdAsync(id, ct);
    }

    public async Task<string> DeleteOrDeactivateAsync(int id, CancellationToken ct = default)
    {
        if (id == _currentUser.UserId)
            throw new UserException("Ne možete obrisati vlastiti nalog.");

        // Sve ili ništa. Serializable: dok traje deaktivacija, drugi administrator ne može ovom učitelju dodijeliti učenika.
        await using var transaction = await Context.Database.BeginTransactionAsync(IsolationLevel.Serializable, ct);
        var user = await Context.Users.Include(x => x.UserRoles).Include(x => x.TeacherProfile).Include(x => x.StudentProfile)
            .FirstOrDefaultAsync(x => x.Id == id, ct) ?? throw new NotFoundException("Korisnik ne postoji.");

        var activeStudents = await ActiveStudents().CountAsync(x => x.AssignedTeacherId == id, ct);
        if (activeStudents > 0)
            throw new UserException($"Učitelj ima aktivnih učenika: {activeStudents}. Deaktivirati se može tek kad se njihovo članstvo završi.");

        var hasRecords =
            await Context.EnrollmentRequests.AnyAsync(x => x.StudentId == id || x.AssignedTeacherId == id || x.DecidedById == id, ct) ||
            await Context.Plans.AnyAsync(x => x.StudentId == id || x.TeacherId == id, ct) ||
            await Context.Appointments.AnyAsync(x => x.StudentId == id || x.TeacherId == id, ct) ||
            await Context.Reviews.AnyAsync(x => x.TeacherId == id, ct) ||
            await Context.News.AnyAsync(x => x.AuthorId == id, ct) ||
            await Context.StatusChangeLogs.AnyAsync(x => x.ChangedById == id, ct);

        if (hasRecords)
        {
            const string reason = "Nalog učenika je deaktiviran.";
            MembershipEmails? emails = null;
            var enrollment = await Context.EnrollmentRequests.FirstOrDefaultAsync(x => x.StudentId == id &&
                (x.Status == EnrollmentStatus.Pending || x.Status == EnrollmentStatus.Confirmed), ct);
            if (enrollment?.Status == EnrollmentStatus.Confirmed)
            {
                emails = await _membership.CloseAsync(enrollment.Id, reason, ct);
            }
            else if (enrollment is not null)
            {
                _statusChange.Record(AuditEntityType.Enrollment, enrollment.Id, enrollment.Status, EnrollmentStatus.Cancelled, reason);
                enrollment.Status = EnrollmentStatus.Cancelled;
            }

            user.IsActive = false;
            await Context.SaveChangesAsync(ct);
            await transaction.CommitAsync(ct);
            _cache.Remove(TokenCache.ActiveUser(id));
            if (emails is null)
                return "Korisnik ima povezane zapise, pa je deaktiviran umjesto brisanja.";
            await _membership.SendEmailsAsync(emails, ct);
            return "Učenik je deaktiviran i članstvo je završeno: plan je arhiviran, a nepredani zadaci i budući termini otkazani.";
        }

        // Korisnik bez ikakvih zapisa: brišu se i njegove pomoćne stavke.
        await Context.Notifications.Where(x => x.UserId == id).ExecuteDeleteAsync(ct);
        await Context.PasswordResetTokens.Where(x => x.UserId == id).ExecuteDeleteAsync(ct);
        await Context.RevokedTokens.Where(x => x.UserId == id).ExecuteDeleteAsync(ct);
        Context.UserRoles.RemoveRange(user.UserRoles);
        if (user.TeacherProfile is not null) Context.TeacherProfiles.Remove(user.TeacherProfile);
        if (user.StudentProfile is not null) Context.StudentProfiles.Remove(user.StudentProfile);
        Context.Users.Remove(user);
        await Context.SaveChangesAsync(ct);
        await transaction.CommitAsync(ct);
        _cache.Remove(TokenCache.ActiveUser(id));
        return "Korisnik je obrisan.";
    }

    public async Task<UserResponse> ActivateAsync(int id, CancellationToken ct = default)
    {
        var user = await Context.Users.FindAsync([id], ct) ?? throw new NotFoundException("Korisnik ne postoji.");
        if (user.IsActive)
            throw new UserException("Nalog je već aktivan.");
        user.IsActive = true;
        await Context.SaveChangesAsync(ct);
        _cache.Remove(TokenCache.ActiveUser(id));
        return await GetByIdAsync(id, ct);
    }

    public async Task<UserResponse> SetBlockedAsync(int id, bool blocked, CancellationToken ct = default)
    {
        if (id == _currentUser.UserId)
            throw new UserException("Ne možete blokirati vlastiti nalog.");
        var user = await Context.Users.FindAsync([id], ct) ?? throw new NotFoundException("Korisnik ne postoji.");
        // Blokiranom korisniku API odbija i već izdane tokene (provjera pri svakom zahtjevu).
        user.IsBlocked = blocked;
        await Context.SaveChangesAsync(ct);
        _cache.Remove(TokenCache.ActiveUser(id));
        return await GetByIdAsync(id, ct);
    }

    public Task<UserResponse> GetMeAsync(CancellationToken ct = default) => GetByIdAsync(_currentUser.UserId, ct);

    public async Task<UserResponse> UpdateMeAsync(ProfileUpdateRequest request, CancellationToken ct = default)
    {
        var user = await Context.Users.FindAsync([_currentUser.UserId], ct) ?? throw new NotFoundException();
        await EnsureUniqueAsync(user.Username, request.Email, user.Id, ct);
        await EnsureCityExistsAsync(request.CityId, ct);
        ApplyPersonalData(user, request);
        await Context.SaveChangesAsync(ct);
        return await GetByIdAsync(user.Id, ct);
    }

    public async Task ChangeMyPasswordAsync(ChangePasswordRequest request, CancellationToken ct = default)
    {
        var user = await Context.Users.FindAsync([_currentUser.UserId], ct) ?? throw new NotFoundException();
        if (_hasher.VerifyHashedPassword(user, user.PasswordHash, request.OldPassword) == PasswordVerificationResult.Failed)
            throw new UserException("Stara lozinka nije tačna.", nameof(request.OldPassword));
        user.PasswordHash = _hasher.HashPassword(user, request.NewPassword);
        await Context.SaveChangesAsync(ct);
    }

    public async Task<UserResponse> SetImageAsync(int? id, Stream content, string contentType, long length, CancellationToken ct = default)
    {
        var userId = id ?? _currentUser.UserId;
        var user = await Context.Users.Include(x => x.UserRoles).ThenInclude(x => x.Role)
            .FirstOrDefaultAsync(x => x.Id == userId, ct) ?? throw new NotFoundException("Korisnik ne postoji.");
        var isSelf = userId == _currentUser.UserId;
        var adminEditsStaff = _currentUser.IsInRole(Roles.Admin) && !user.UserRoles.Any(r => r.Role.Name == Roles.Student);
        if (!isSelf && !adminEditsStaff)
            throw new ForbiddenException("Možete mijenjati samo svoju sliku profila.");

        var newPath = await ImageFileValidator.ValidateAndSaveAsync(_storage, content, contentType, length, "users", ct);
        var oldPath = user.ImagePath;
        user.ImagePath = newPath;
        await Context.SaveChangesAsync(ct);
        if (oldPath is not null)
            _storage.Delete(oldPath);
        return await GetByIdAsync(userId, ct);
    }

    public async Task<(Stream Stream, string MimeType)> OpenImageAsync(int userId, CancellationToken ct = default)
    {
        var user = await Context.Users.AsNoTracking()
            .Where(x => x.Id == userId)
            .Select(x => new { x.ImagePath, IsStudent = x.UserRoles.Any(r => r.Role.Name == Roles.Student) })
            .FirstOrDefaultAsync(ct) ?? throw new NotFoundException("Korisnik ne postoji.");
        if (user.IsStudent)
            await _access.EnsureCanViewStudentAsync(userId, ct);
        if (user.ImagePath is null)
            throw new NotFoundException("Korisnik nema sliku profila.");
        return (_storage.OpenRead(user.ImagePath), ImageFileValidator.MimeTypeOf(user.ImagePath));
    }

    private static void ApplyPersonalData(User user, UserDataRequest request)
    {
        user.FirstName = request.FirstName;
        user.LastName = request.LastName;
        user.Email = request.Email;
        user.Phone = request.Phone;
        user.CityId = request.CityId;
    }

    private async Task EnsureUniqueAsync(string username, string email, int id, CancellationToken ct)
    {
        if (await Context.Users.AnyAsync(x => x.Username == username && x.Id != id, ct))
            throw new UserException("Korisničko ime je zauzeto.", nameof(UserInsertRequest.Username));
        if (await Context.Users.AnyAsync(x => x.Email == email && x.Id != id, ct))
            throw new UserException("Nalog sa ovim e-mailom već postoji.", nameof(UserDataRequest.Email));
    }

    private async Task EnsureCityExistsAsync(int? cityId, CancellationToken ct)
    {
        if (cityId.HasValue && !await Context.Cities.AnyAsync(x => x.Id == cityId, ct))
            throw new UserException("Odabrani grad ne postoji.");
    }
}
