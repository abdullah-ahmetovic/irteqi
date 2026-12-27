using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace Irteqi.Services.Database.Configurations;

// Statusi su enumi sačuvani kao int: Pending = 0, Confirmed = 1 (vidi Irteqi.Model.Enums).
// Filtrirani jedinstveni indeksi koriste te brojeve.

public class EnrollmentRequestConfiguration : IEntityTypeConfiguration<EnrollmentRequest>
{
    public void Configure(EntityTypeBuilder<EnrollmentRequest> b)
    {
        b.Property(x => x.Note).HasMaxLength(500);
        b.Property(x => x.GoalNote).HasMaxLength(300);
        b.HasOne(x => x.City).WithMany().HasForeignKey(x => x.CityId);
        b.HasOne(x => x.Level).WithMany().HasForeignKey(x => x.LevelId);
        b.Property(x => x.RejectionReason).HasMaxLength(500);
        b.HasOne(x => x.Student).WithMany().HasForeignKey(x => x.StudentId);
        b.HasOne(x => x.DecidedBy).WithMany().HasForeignKey(x => x.DecidedById);
        b.HasOne(x => x.AssignedTeacher).WithMany().HasForeignKey(x => x.AssignedTeacherId);
        // Učenik može imati najviše jedan zahtjev koji je na čekanju ili odobren.
        b.HasIndex(x => x.StudentId).IsUnique().HasFilter("[Status] IN (0, 1)");
        b.HasIndex(x => new { x.AssignedTeacherId, x.Status });
        // Status se mijenja samo ako je u bazi još onaj koji je pročitan (dvije istovremene odluke ne mogu obje proći).
        b.Property(x => x.Status).IsConcurrencyToken();
    }
}

public class EnrollmentPriorSegmentConfiguration : IEntityTypeConfiguration<EnrollmentPriorSegment>
{
    public void Configure(EntityTypeBuilder<EnrollmentPriorSegment> b)
    {
        b.HasOne(x => x.EnrollmentRequest).WithMany(x => x.PriorSegments).HasForeignKey(x => x.EnrollmentRequestId);
        b.HasOne(x => x.Surah).WithMany().HasForeignKey(x => x.SurahId);
        b.ToTable(t => t.HasCheckConstraint("CK_EnrollmentPriorSegments_Range", "[AyahFrom] >= 1 AND [AyahFrom] <= [AyahTo]"));
    }
}

public class PlanConfiguration : IEntityTypeConfiguration<Plan>
{
    public void Configure(EntityTypeBuilder<Plan> b)
    {
        b.Property(x => x.Title).HasMaxLength(100).IsRequired();
        b.Property(x => x.Note).HasMaxLength(500);
        b.HasOne(x => x.Student).WithMany().HasForeignKey(x => x.StudentId);
        b.HasOne(x => x.Teacher).WithMany().HasForeignKey(x => x.TeacherId);
        // Jedan aktivan plan po učeniku.
        b.HasIndex(x => x.StudentId).IsUnique().HasFilter("[IsArchived] = 0");
        b.ToTable(t => t.HasCheckConstraint("CK_Plans_Dates", "[EndDate] >= [StartDate]"));
    }
}

public class PlanTaskConfiguration : IEntityTypeConfiguration<PlanTask>
{
    public void Configure(EntityTypeBuilder<PlanTask> b)
    {
        b.Property(x => x.Instructions).HasMaxLength(500);
        b.Property(x => x.CancelReason).HasMaxLength(500);
        b.HasOne(x => x.Plan).WithMany(x => x.Tasks).HasForeignKey(x => x.PlanId);
        b.HasOne(x => x.Surah).WithMany().HasForeignKey(x => x.SurahId);
        b.HasIndex(x => new { x.PlanId, x.Status });
        // Npr. učitelj otkazuje zadatak u istom trenutku kad ga učenik predaje: uspijeva samo jedan.
        b.Property(x => x.Status).IsConcurrencyToken();
        b.ToTable(t => t.HasCheckConstraint("CK_PlanTasks_Range", "[AyahFrom] >= 1 AND [AyahFrom] <= [AyahTo]"));
    }
}

public class SubmissionConfiguration : IEntityTypeConfiguration<Submission>
{
    public void Configure(EntityTypeBuilder<Submission> b)
    {
        b.Property(x => x.AudioPath).HasMaxLength(260).IsRequired();
        b.Property(x => x.MimeType).HasMaxLength(50).IsRequired();
        b.Property(x => x.StudentNote).HasMaxLength(300);
        b.HasOne(x => x.PlanTask).WithMany(x => x.Submissions).HasForeignKey(x => x.PlanTaskId);
        b.HasIndex(x => new { x.PlanTaskId, x.AttemptNo }).IsUnique();
    }
}

public class ReviewConfiguration : IEntityTypeConfiguration<Review>
{
    public void Configure(EntityTypeBuilder<Review> b)
    {
        b.Property(x => x.Comment).HasMaxLength(1000);
        // Jedna ocjena po predaji.
        b.HasOne(x => x.Submission).WithOne(x => x.Review).HasForeignKey<Review>(x => x.SubmissionId);
        b.HasIndex(x => x.SubmissionId).IsUnique();
        b.HasOne(x => x.Teacher).WithMany().HasForeignKey(x => x.TeacherId);
        b.ToTable(t => t.HasCheckConstraint("CK_Reviews_Grade", "[Grade] BETWEEN 1 AND 5"));
    }
}

public class SubmissionMistakeConfiguration : IEntityTypeConfiguration<SubmissionMistake>
{
    public void Configure(EntityTypeBuilder<SubmissionMistake> b)
    {
        b.Property(x => x.Comment).HasMaxLength(300);
        b.HasOne(x => x.Review).WithMany(x => x.Mistakes).HasForeignKey(x => x.ReviewId);
        b.HasOne(x => x.Ayah).WithMany().HasForeignKey(x => x.AyahId);
        b.HasOne(x => x.MistakeType).WithMany().HasForeignKey(x => x.MistakeTypeId);
    }
}

public class MemorizedSegmentConfiguration : IEntityTypeConfiguration<MemorizedSegment>
{
    public void Configure(EntityTypeBuilder<MemorizedSegment> b)
    {
        b.Property(x => x.EaseFactor).HasPrecision(4, 2);
        b.HasOne(x => x.Student).WithMany().HasForeignKey(x => x.StudentId);
        b.HasOne(x => x.Surah).WithMany().HasForeignKey(x => x.SurahId);
        b.HasIndex(x => new { x.StudentId, x.SurahId });
        b.ToTable(t => t.HasCheckConstraint("CK_MemorizedSegments_Range", "[AyahFrom] >= 1 AND [AyahFrom] <= [AyahTo]"));
    }
}

public class AppointmentConfiguration : IEntityTypeConfiguration<Appointment>
{
    public void Configure(EntityTypeBuilder<Appointment> b)
    {
        b.Property(x => x.StudentNote).HasMaxLength(300);
        b.Property(x => x.TeacherNote).HasMaxLength(500);
        b.Property(x => x.CancelReason).HasMaxLength(500);
        b.HasOne(x => x.Student).WithMany().HasForeignKey(x => x.StudentId);
        b.HasOne(x => x.Teacher).WithMany().HasForeignKey(x => x.TeacherId);
        b.HasOne(x => x.AppointmentType).WithMany().HasForeignKey(x => x.AppointmentTypeId);
        b.HasOne(x => x.ScheduleSlot).WithMany().HasForeignKey(x => x.ScheduleSlotId);
        // Učitelj ne može imati dva aktivna termina u istom trenutku (preklapanje se dodatno provjerava u servisu).
        b.HasIndex(x => new { x.TeacherId, x.StartAt }).IsUnique().HasFilter("[Status] IN (0, 1)");
        b.HasIndex(x => new { x.StudentId, x.Status });
        // Npr. učitelj potvrđuje termin u istom trenutku kad ga učenik otkazuje: uspijeva samo jedan.
        b.Property(x => x.Status).IsConcurrencyToken();
        b.ToTable(t => t.HasCheckConstraint("CK_Appointments_Time", "[EndAt] > [StartAt]"));
    }
}

public class StatusChangeLogConfiguration : IEntityTypeConfiguration<StatusChangeLog>
{
    public void Configure(EntityTypeBuilder<StatusChangeLog> b)
    {
        b.Property(x => x.Reason).HasMaxLength(500);
        b.HasOne(x => x.ChangedBy).WithMany().HasForeignKey(x => x.ChangedById);
        b.HasIndex(x => new { x.EntityType, x.EntityId });
    }
}

public class NotificationConfiguration : IEntityTypeConfiguration<Notification>
{
    public void Configure(EntityTypeBuilder<Notification> b)
    {
        b.Property(x => x.Title).HasMaxLength(100).IsRequired();
        b.Property(x => x.Body).HasMaxLength(500).IsRequired();
        b.HasOne(x => x.User).WithMany().HasForeignKey(x => x.UserId);
        b.HasIndex(x => new { x.UserId, x.IsRead, x.CreatedAt }).IsDescending(false, false, true);
    }
}

public class NewsConfiguration : IEntityTypeConfiguration<News>
{
    public void Configure(EntityTypeBuilder<News> b)
    {
        b.Property(x => x.Title).HasMaxLength(150).IsRequired();
        b.Property(x => x.Content).IsRequired();
        b.Property(x => x.ImagePath).HasMaxLength(260).IsRequired();
        b.HasOne(x => x.Author).WithMany().HasForeignKey(x => x.AuthorId);
        b.HasIndex(x => x.PublishedAt);
    }
}
