using Irteqi.Model;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace Irteqi.Services.Database.Configurations;

// Referentni podaci: mala količina, pa se seedaju kroz migraciju (HasData).
// Sure i ajeti (6236 redova) se seedaju pri pokretanju iz Seed/quran.json (QuranSeeder).

public class RoleConfiguration : IEntityTypeConfiguration<Role>
{
    public void Configure(EntityTypeBuilder<Role> b)
    {
        b.Property(x => x.Name).HasMaxLength(30).IsRequired();
        b.HasIndex(x => x.Name).IsUnique();
        b.HasData(
            new Role { Id = 1, Name = Roles.Admin },
            new Role { Id = 2, Name = Roles.Teacher },
            new Role { Id = 3, Name = Roles.Student });
    }
}

public class CountryConfiguration : IEntityTypeConfiguration<Country>
{
    public void Configure(EntityTypeBuilder<Country> b)
    {
        b.Property(x => x.Name).HasMaxLength(60).IsRequired();
        b.HasIndex(x => x.Name).IsUnique();
        b.HasData(
            new Country { Id = 1, Name = "Bosna i Hercegovina" },
            new Country { Id = 2, Name = "Hrvatska" },
            new Country { Id = 3, Name = "Srbija" },
            new Country { Id = 4, Name = "Crna Gora" },
            new Country { Id = 5, Name = "Njemačka" });
    }
}

public class CityConfiguration : IEntityTypeConfiguration<City>
{
    public void Configure(EntityTypeBuilder<City> b)
    {
        b.Property(x => x.Name).HasMaxLength(60).IsRequired();
        b.HasOne(x => x.Country).WithMany(x => x.Cities).HasForeignKey(x => x.CountryId);
        b.HasIndex(x => new { x.CountryId, x.Name }).IsUnique();
        b.HasData(
            new City { Id = 1, Name = "Mostar", CountryId = 1 },
            new City { Id = 2, Name = "Sarajevo", CountryId = 1 },
            new City { Id = 3, Name = "Tuzla", CountryId = 1 },
            new City { Id = 4, Name = "Zenica", CountryId = 1 },
            new City { Id = 5, Name = "Bihać", CountryId = 1 },
            new City { Id = 6, Name = "Konjic", CountryId = 1 },
            new City { Id = 7, Name = "Travnik", CountryId = 1 },
            new City { Id = 8, Name = "Zagreb", CountryId = 2 },
            new City { Id = 9, Name = "Rijeka", CountryId = 2 },
            new City { Id = 10, Name = "Novi Pazar", CountryId = 3 },
            new City { Id = 11, Name = "Beograd", CountryId = 3 },
            new City { Id = 12, Name = "Podgorica", CountryId = 4 },
            new City { Id = 13, Name = "Rožaje", CountryId = 4 },
            new City { Id = 14, Name = "Berlin", CountryId = 5 },
            new City { Id = 15, Name = "München", CountryId = 5 });
    }
}

public class LevelConfiguration : IEntityTypeConfiguration<Level>
{
    public void Configure(EntityTypeBuilder<Level> b)
    {
        b.Property(x => x.Name).HasMaxLength(50).IsRequired();
        b.Property(x => x.Description).HasMaxLength(300);
        b.HasIndex(x => x.Name).IsUnique();
        b.HasData(
            new Level { Id = 1, Name = "Početnik", Description = "Uči čitanje i prve kratke sure." },
            new Level { Id = 2, Name = "Srednji", Description = "Zna Amme džuz ili veći dio kratkih sura." },
            new Level { Id = 3, Name = "Napredni", Description = "Uči duže sure i više džuzeva." },
            new Level { Id = 4, Name = "Hafiz u ponavljanju", Description = "Naučio je Kur'an i održava hifz ponavljanjem." });
    }
}

public class MistakeTypeConfiguration : IEntityTypeConfiguration<MistakeType>
{
    public void Configure(EntityTypeBuilder<MistakeType> b)
    {
        b.Property(x => x.Name).HasMaxLength(50).IsRequired();
        b.Property(x => x.Description).HasMaxLength(300);
        b.Property(x => x.ColorHex).HasMaxLength(7).IsRequired();
        b.HasIndex(x => x.Name).IsUnique();
        b.HasData(
            new MistakeType { Id = 1, Name = "Izostavljena riječ", Description = "Riječ nije proučena.", ColorHex = "#C0392B" },
            new MistakeType { Id = 2, Name = "Pogrešna riječ", Description = "Proučena je druga riječ.", ColorHex = "#D35400" },
            new MistakeType { Id = 3, Name = "Hareket", Description = "Pogrešan hareket (fetha, kesra, damma, sukun).", ColorHex = "#8E44AD" },
            new MistakeType { Id = 4, Name = "Tedžvid", Description = "Pravilo tedžvida nije ispoštovano (medd, gunna, idgam…).", ColorHex = "#2980B9" },
            new MistakeType { Id = 5, Name = "Zastoj/ponavljanje", Description = "Zastoj ili ponavljanje dijela ajeta.", ColorHex = "#7F8C8D" },
            new MistakeType { Id = 6, Name = "Dodana riječ", Description = "Proučena je riječ koje nema u ajetu.", ColorHex = "#16A085" });
    }
}

public class AppointmentTypeConfiguration : IEntityTypeConfiguration<AppointmentType>
{
    public void Configure(EntityTypeBuilder<AppointmentType> b)
    {
        b.Property(x => x.Name).HasMaxLength(50).IsRequired();
        b.HasIndex(x => x.Name).IsUnique();
        b.HasData(
            new AppointmentType { Id = 1, Name = "Preslušavanje", DefaultMinutes = 20 },
            new AppointmentType { Id = 2, Name = "Ispit džuza", DefaultMinutes = 30 });
    }
}

public class ScheduleSlotConfiguration : IEntityTypeConfiguration<ScheduleSlot>
{
    public void Configure(EntityTypeBuilder<ScheduleSlot> b)
    {
        b.ToTable(t =>
        {
            t.HasCheckConstraint("CK_ScheduleSlots_Time", "[EndTime] > [StartTime]");
            t.HasCheckConstraint("CK_ScheduleSlots_Minutes", "[SlotMinutes] IN (15, 20, 30)");
        });
        b.HasData(
            new ScheduleSlot { Id = 1, DayOfWeek = DayOfWeek.Monday, StartTime = new TimeOnly(17, 0), EndTime = new TimeOnly(19, 0), SlotMinutes = 20 },
            new ScheduleSlot { Id = 2, DayOfWeek = DayOfWeek.Wednesday, StartTime = new TimeOnly(17, 0), EndTime = new TimeOnly(19, 0), SlotMinutes = 20 },
            new ScheduleSlot { Id = 3, DayOfWeek = DayOfWeek.Friday, StartTime = new TimeOnly(17, 0), EndTime = new TimeOnly(19, 0), SlotMinutes = 20 },
            new ScheduleSlot { Id = 4, DayOfWeek = DayOfWeek.Saturday, StartTime = new TimeOnly(10, 0), EndTime = new TimeOnly(12, 0), SlotMinutes = 30 });
    }
}

public class SurahConfiguration : IEntityTypeConfiguration<Surah>
{
    public void Configure(EntityTypeBuilder<Surah> b)
    {
        b.Property(x => x.Id).ValueGeneratedNever(); // Id = redni broj sure
        b.Property(x => x.NameArabic).HasMaxLength(50).IsRequired();
        b.Property(x => x.NameBosnian).HasMaxLength(50).IsRequired();
        b.Property(x => x.Meaning).HasMaxLength(100).IsRequired();
        b.Property(x => x.RevelationType).HasMaxLength(20).IsRequired();
    }
}

public class AyahConfiguration : IEntityTypeConfiguration<Ayah>
{
    public void Configure(EntityTypeBuilder<Ayah> b)
    {
        b.Property(x => x.ArabicText).IsRequired();
        b.HasOne(x => x.Surah).WithMany(x => x.Ayahs).HasForeignKey(x => x.SurahId);
        b.HasIndex(x => new { x.SurahId, x.NumberInSurah }).IsUnique();
        b.HasIndex(x => x.JuzNumber);
    }
}
