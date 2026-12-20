using Irteqi.Model;
using Irteqi.Model.Enums;
using Irteqi.Model.Exceptions;
using Irteqi.Services.Database;
using Irteqi.Services.Interfaces;
using Microsoft.EntityFrameworkCore;

namespace Irteqi.Services;

/// <summary>
/// Zajedničke provjere pristupa: učitelj vidi i mijenja samo učenike koji su mu trenutno dodijeljeni,
/// a učenik bez odobrenog upisa nema plan ni termine. Id korisnika je uvijek iz tokena.
/// </summary>
public interface IAccessService
{
    int CurrentUserId { get; }
    bool IsAdmin { get; }
    bool IsTeacher { get; }
    bool IsStudent { get; }

    /// <summary>Odobren (Confirmed) upis učenika ili null.</summary>
    Task<EnrollmentRequest?> GetActiveEnrollmentAsync(int studentId, CancellationToken ct = default);
    Task EnsureTeacherOfStudentAsync(int studentId, CancellationToken ct = default);
    Task EnsureStudentEnrolledAsync(int studentId, CancellationToken ct = default);
    /// <summary>Učitelj: smije vidjeti ako mu je učenik dodijeljen; učenik: samo sebe; administrator: sve.</summary>
    Task EnsureCanViewStudentAsync(int studentId, CancellationToken ct = default);
}

public class AccessService : IAccessService
{
    private readonly IrteqiDbContext _context;
    private readonly ICurrentUserService _currentUser;

    public AccessService(IrteqiDbContext context, ICurrentUserService currentUser)
    {
        _context = context;
        _currentUser = currentUser;
    }

    public int CurrentUserId => _currentUser.UserId;
    public bool IsAdmin => _currentUser.IsInRole(Roles.Admin);
    public bool IsTeacher => _currentUser.IsInRole(Roles.Teacher);
    public bool IsStudent => _currentUser.IsInRole(Roles.Student);

    public Task<EnrollmentRequest?> GetActiveEnrollmentAsync(int studentId, CancellationToken ct = default) =>
        _context.EnrollmentRequests.FirstOrDefaultAsync(x => x.StudentId == studentId && x.Status == EnrollmentStatus.Confirmed, ct);

    public async Task EnsureTeacherOfStudentAsync(int studentId, CancellationToken ct = default)
    {
        var enrollment = await GetActiveEnrollmentAsync(studentId, ct);
        if (enrollment?.AssignedTeacherId != CurrentUserId)
            throw new ForbiddenException("Ovaj učenik vam nije dodijeljen.");
    }

    public async Task EnsureStudentEnrolledAsync(int studentId, CancellationToken ct = default)
    {
        if (await GetActiveEnrollmentAsync(studentId, ct) is null)
            throw new ForbiddenException("Plan i termini su dostupni nakon što administrator odobri upis.");
    }

    public async Task EnsureCanViewStudentAsync(int studentId, CancellationToken ct = default)
    {
        if (IsAdmin)
            return;
        if (IsStudent)
        {
            if (studentId != CurrentUserId)
                throw new ForbiddenException();
            return;
        }
        await EnsureTeacherOfStudentAsync(studentId, ct);
    }
}
