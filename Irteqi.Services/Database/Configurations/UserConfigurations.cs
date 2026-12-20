using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace Irteqi.Services.Database.Configurations;

public class UserConfiguration : IEntityTypeConfiguration<User>
{
    public void Configure(EntityTypeBuilder<User> b)
    {
        b.Property(x => x.FirstName).HasMaxLength(50).IsRequired();
        b.Property(x => x.LastName).HasMaxLength(50).IsRequired();
        b.Property(x => x.Username).HasMaxLength(50).IsRequired();
        b.Property(x => x.Email).HasMaxLength(100).IsRequired();
        b.Property(x => x.Phone).HasMaxLength(20);
        b.Property(x => x.PasswordHash).HasMaxLength(200).IsRequired();
        b.Property(x => x.ImagePath).HasMaxLength(260);
        b.HasIndex(x => x.Username).IsUnique();
        b.HasIndex(x => x.Email).IsUnique();
        b.HasOne(x => x.City).WithMany().HasForeignKey(x => x.CityId);
    }
}

public class UserRoleConfiguration : IEntityTypeConfiguration<UserRole>
{
    public void Configure(EntityTypeBuilder<UserRole> b)
    {
        b.HasKey(x => new { x.UserId, x.RoleId });
        b.HasOne(x => x.User).WithMany(x => x.UserRoles).HasForeignKey(x => x.UserId);
        b.HasOne(x => x.Role).WithMany(x => x.UserRoles).HasForeignKey(x => x.RoleId);
    }
}

public class TeacherProfileConfiguration : IEntityTypeConfiguration<TeacherProfile>
{
    public void Configure(EntityTypeBuilder<TeacherProfile> b)
    {
        b.HasKey(x => x.UserId);
        b.HasOne(x => x.User).WithOne(x => x.TeacherProfile).HasForeignKey<TeacherProfile>(x => x.UserId);
        b.Property(x => x.Bio).HasMaxLength(500);
        b.Property(x => x.Qualification).HasMaxLength(200);
        b.ToTable(t => t.HasCheckConstraint("CK_TeacherProfiles_MaxStudents", "[MaxStudents] BETWEEN 1 AND 50"));
    }
}

public class StudentProfileConfiguration : IEntityTypeConfiguration<StudentProfile>
{
    public void Configure(EntityTypeBuilder<StudentProfile> b)
    {
        b.HasKey(x => x.UserId);
        b.HasOne(x => x.User).WithOne(x => x.StudentProfile).HasForeignKey<StudentProfile>(x => x.UserId);
        b.HasOne(x => x.Level).WithMany().HasForeignKey(x => x.LevelId);
        b.Property(x => x.GoalNote).HasMaxLength(300);
        b.ToTable(t => t.HasCheckConstraint("CK_StudentProfiles_DailyMinutes", "[DailyMinutes] BETWEEN 10 AND 120"));
    }
}

public class PasswordResetTokenConfiguration : IEntityTypeConfiguration<PasswordResetToken>
{
    public void Configure(EntityTypeBuilder<PasswordResetToken> b)
    {
        b.Property(x => x.CodeHash).HasMaxLength(200).IsRequired();
        b.HasOne(x => x.User).WithMany().HasForeignKey(x => x.UserId);
    }
}

public class RevokedTokenConfiguration : IEntityTypeConfiguration<RevokedToken>
{
    public void Configure(EntityTypeBuilder<RevokedToken> b)
    {
        b.HasKey(x => x.Jti);
        b.Property(x => x.Jti).HasMaxLength(64);
        b.HasOne(x => x.User).WithMany().HasForeignKey(x => x.UserId);
    }
}
