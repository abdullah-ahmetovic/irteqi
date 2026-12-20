using Microsoft.EntityFrameworkCore;

namespace Irteqi.Services.Database;

public class IrteqiDbContext : DbContext
{
    public IrteqiDbContext(DbContextOptions<IrteqiDbContext> options) : base(options) { }

    // Glavne tabele
    public DbSet<User> Users => Set<User>();
    public DbSet<TeacherProfile> TeacherProfiles => Set<TeacherProfile>();
    public DbSet<StudentProfile> StudentProfiles => Set<StudentProfile>();
    public DbSet<EnrollmentRequest> EnrollmentRequests => Set<EnrollmentRequest>();
    public DbSet<EnrollmentPriorSegment> EnrollmentPriorSegments => Set<EnrollmentPriorSegment>();
    public DbSet<Plan> Plans => Set<Plan>();
    public DbSet<PlanTask> PlanTasks => Set<PlanTask>();
    public DbSet<Submission> Submissions => Set<Submission>();
    public DbSet<Review> Reviews => Set<Review>();
    public DbSet<SubmissionMistake> SubmissionMistakes => Set<SubmissionMistake>();
    public DbSet<MemorizedSegment> MemorizedSegments => Set<MemorizedSegment>();
    public DbSet<Appointment> Appointments => Set<Appointment>();
    public DbSet<StatusChangeLog> StatusChangeLogs => Set<StatusChangeLog>();
    public DbSet<Notification> Notifications => Set<Notification>();
    public DbSet<News> News => Set<News>();

    // Sigurnosne pomoćne tabele
    public DbSet<PasswordResetToken> PasswordResetTokens => Set<PasswordResetToken>();
    public DbSet<RevokedToken> RevokedTokens => Set<RevokedToken>();

    // Referentni podaci
    public DbSet<Role> Roles => Set<Role>();
    public DbSet<UserRole> UserRoles => Set<UserRole>();
    public DbSet<Country> Countries => Set<Country>();
    public DbSet<City> Cities => Set<City>();
    public DbSet<Level> Levels => Set<Level>();
    public DbSet<MistakeType> MistakeTypes => Set<MistakeType>();
    public DbSet<AppointmentType> AppointmentTypes => Set<AppointmentType>();
    public DbSet<ScheduleSlot> ScheduleSlots => Set<ScheduleSlot>();
    public DbSet<Surah> Surahs => Set<Surah>();
    public DbSet<Ayah> Ayahs => Set<Ayah>();

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        // Sve konfiguracije (ključevi, FK, indeksi, seed) su u folderu Configurations.
        modelBuilder.ApplyConfigurationsFromAssembly(typeof(IrteqiDbContext).Assembly);

        // Podrazumijevano: zapis koji se koristi ne smije se obrisati (Restrict).
        // Kaskadno brisanje je uključeno samo za dijelove roditelja (prijavljeno gradivo, greške uz ocjenu).
        foreach (var fk in modelBuilder.Model.GetEntityTypes().SelectMany(e => e.GetForeignKeys()))
        {
            var child = fk.DeclaringEntityType.ClrType;
            var parent = fk.PrincipalEntityType.ClrType;
            var isPartOfParent =
                (child == typeof(EnrollmentPriorSegment) && parent == typeof(EnrollmentRequest)) ||
                (child == typeof(SubmissionMistake) && parent == typeof(Review));
            fk.DeleteBehavior = isPartOfParent ? DeleteBehavior.Cascade : DeleteBehavior.Restrict;
        }
    }
}
