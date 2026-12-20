using Irteqi.Model;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;

namespace Irteqi.Services.Database.Seed;

/// <summary>
/// Testni nalozi iz README-a (lozinka „test“): desktop (administrator), ucitelj (učitelj), mobile (učenik).
/// Lozinke se hashiraju istim PasswordHasher-om kao u aplikaciji, pa je format hasha svuda isti.
/// </summary>
public static class UserSeeder
{
    public const string TestPassword = "test";

    public static async Task SeedAsync(IrteqiDbContext db, IPasswordHasher<User> hasher, CancellationToken ct = default)
    {
        if (await db.Users.AnyAsync(ct))
            return;

        var roles = await db.Roles.ToDictionaryAsync(x => x.Name, ct);
        var now = DateTime.UtcNow;

        User Create(string username, string first, string last, string email, string role, int cityId)
        {
            var user = new User
            {
                Username = username, FirstName = first, LastName = last, Email = email, Phone = "+387 61 000 000",
                CityId = cityId, IsActive = true, CreatedAt = now,
            };
            user.PasswordHash = hasher.HashPassword(user, TestPassword);
            user.UserRoles.Add(new UserRole { Role = roles[role] });
            return user;
        }

        var admin = Create("desktop", "Amra", "Hadžić", "admin@irteqi.ba", Roles.Admin, 1);
        var teacher = Create("ucitelj", "Haris", "Mehmedović", "ucitelj@irteqi.ba", Roles.Teacher, 1);
        teacher.TeacherProfile = new TeacherProfile
        {
            Bio = "Hafiz, vodi hifz-grupu za djecu i omladinu.",
            Qualification = "Idžaza u hifzu, Gazi Husrev-begova medresa",
            MaxStudents = 10,
        };
        var student = Create("mobile", "Emir", "Kovačević", "ucenik@irteqi.ba", Roles.Student, 1);

        db.Users.AddRange(admin, teacher, student);
        await db.SaveChangesAsync(ct);
    }
}
