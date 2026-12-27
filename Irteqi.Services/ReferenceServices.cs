using Irteqi.Model.Enums;
using Irteqi.Model.Exceptions;
using Irteqi.Model.Requests;
using Irteqi.Model.Responses;
using Irteqi.Model.SearchObjects;
using Irteqi.Services.BaseServices;
using Irteqi.Services.Database;
using Irteqi.Services.Interfaces;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Caching.Memory;

namespace Irteqi.Services;

// Servisi za referentne podatke (ekran „Referentni podaci“ na desktopu). Svaki provjerava jedinstven naziv
// i ne dozvoljava brisanje stavke koju koriste drugi zapisi.

public interface ICountryService : ICRUDService<CountryResponse, NameSearchObject, CountryUpsertRequest, CountryUpsertRequest> { }

public class CountryService : BaseCRUDService<CountryResponse, NameSearchObject, Country, CountryUpsertRequest, CountryUpsertRequest>, ICountryService
{
    public CountryService(IrteqiDbContext context) : base(context) { }

    protected override IQueryable<Country> AddFilter(NameSearchObject search, IQueryable<Country> query) =>
        string.IsNullOrWhiteSpace(search.Name) ? query : query.Where(x => x.Name.Contains(search.Name));

    protected override IQueryable<Country> ApplyOrder(IQueryable<Country> query) => query.OrderBy(x => x.Name).ThenBy(x => x.Id);

    protected override Task BeforeInsertAsync(CountryUpsertRequest request, Country entity, CancellationToken ct) =>
        EnsureUniqueAsync(request.Name, 0, ct);

    protected override Task BeforeUpdateAsync(CountryUpsertRequest request, Country entity, CancellationToken ct) =>
        EnsureUniqueAsync(request.Name, entity.Id, ct);

    protected override Task<int> CountUsagesAsync(Country entity, CancellationToken ct) =>
        Context.Cities.CountAsync(x => x.CountryId == entity.Id, ct);

    private async Task EnsureUniqueAsync(string name, int id, CancellationToken ct)
    {
        if (await Context.Countries.AnyAsync(x => x.Name == name && x.Id != id, ct))
            throw new UserException("Država sa tim nazivom već postoji.", nameof(CountryUpsertRequest.Name));
    }
}

public interface ICityService : ICRUDService<CityResponse, CitySearchObject, CityUpsertRequest, CityUpsertRequest> { }

public class CityService : BaseCRUDService<CityResponse, CitySearchObject, City, CityUpsertRequest, CityUpsertRequest>, ICityService
{
    public CityService(IrteqiDbContext context) : base(context) { }

    protected override IQueryable<City> AddInclude(IQueryable<City> query) => query.Include(x => x.Country);

    protected override IQueryable<City> AddFilter(CitySearchObject search, IQueryable<City> query)
    {
        if (!string.IsNullOrWhiteSpace(search.Name))
            query = query.Where(x => x.Name.Contains(search.Name));
        if (search.CountryId.HasValue)
            query = query.Where(x => x.CountryId == search.CountryId);
        return query;
    }

    protected override IQueryable<City> ApplyOrder(IQueryable<City> query) => query.OrderBy(x => x.Name).ThenBy(x => x.Id);

    protected override Task BeforeInsertAsync(CityUpsertRequest request, City entity, CancellationToken ct) =>
        ValidateAsync(request, 0, ct);

    protected override Task BeforeUpdateAsync(CityUpsertRequest request, City entity, CancellationToken ct) =>
        ValidateAsync(request, entity.Id, ct);

    protected override async Task<int> CountUsagesAsync(City entity, CancellationToken ct) =>
        await Context.Users.CountAsync(x => x.CityId == entity.Id, ct) +
        await Context.EnrollmentRequests.CountAsync(x => x.CityId == entity.Id, ct);

    private async Task ValidateAsync(CityUpsertRequest request, int id, CancellationToken ct)
    {
        if (!await Context.Countries.AnyAsync(x => x.Id == request.CountryId, ct))
            throw new UserException("Odabrana država ne postoji.");
        if (await Context.Cities.AnyAsync(x => x.Name == request.Name && x.CountryId == request.CountryId && x.Id != id, ct))
            throw new UserException("Grad sa tim nazivom već postoji u odabranoj državi.", nameof(CountryUpsertRequest.Name));
    }
}

public interface ILevelService : ICRUDService<LevelResponse, NameSearchObject, LevelUpsertRequest, LevelUpsertRequest> { }

public class LevelService : BaseCRUDService<LevelResponse, NameSearchObject, Level, LevelUpsertRequest, LevelUpsertRequest>, ILevelService
{
    public LevelService(IrteqiDbContext context) : base(context) { }

    protected override IQueryable<Level> AddFilter(NameSearchObject search, IQueryable<Level> query) =>
        string.IsNullOrWhiteSpace(search.Name) ? query : query.Where(x => x.Name.Contains(search.Name));

    protected override Task BeforeInsertAsync(LevelUpsertRequest request, Level entity, CancellationToken ct) =>
        EnsureUniqueAsync(request.Name, 0, ct);

    protected override Task BeforeUpdateAsync(LevelUpsertRequest request, Level entity, CancellationToken ct) =>
        EnsureUniqueAsync(request.Name, entity.Id, ct);

    protected override async Task<int> CountUsagesAsync(Level entity, CancellationToken ct) =>
        await Context.StudentProfiles.CountAsync(x => x.LevelId == entity.Id, ct) +
        await Context.EnrollmentRequests.CountAsync(x => x.LevelId == entity.Id, ct);

    private async Task EnsureUniqueAsync(string name, int id, CancellationToken ct)
    {
        if (await Context.Levels.AnyAsync(x => x.Name == name && x.Id != id, ct))
            throw new UserException("Nivo sa tim nazivom već postoji.", nameof(CountryUpsertRequest.Name));
    }
}

public interface IMistakeTypeService : ICRUDService<MistakeTypeResponse, NameSearchObject, MistakeTypeUpsertRequest, MistakeTypeUpsertRequest> { }

public class MistakeTypeService : BaseCRUDService<MistakeTypeResponse, NameSearchObject, MistakeType, MistakeTypeUpsertRequest, MistakeTypeUpsertRequest>, IMistakeTypeService
{
    public MistakeTypeService(IrteqiDbContext context) : base(context) { }

    protected override IQueryable<MistakeType> AddFilter(NameSearchObject search, IQueryable<MistakeType> query) =>
        string.IsNullOrWhiteSpace(search.Name) ? query : query.Where(x => x.Name.Contains(search.Name));

    protected override Task BeforeInsertAsync(MistakeTypeUpsertRequest request, MistakeType entity, CancellationToken ct) =>
        EnsureUniqueAsync(request.Name, 0, ct);

    protected override Task BeforeUpdateAsync(MistakeTypeUpsertRequest request, MistakeType entity, CancellationToken ct) =>
        EnsureUniqueAsync(request.Name, entity.Id, ct);

    protected override Task<int> CountUsagesAsync(MistakeType entity, CancellationToken ct) =>
        Context.SubmissionMistakes.CountAsync(x => x.MistakeTypeId == entity.Id, ct);

    private async Task EnsureUniqueAsync(string name, int id, CancellationToken ct)
    {
        if (await Context.MistakeTypes.AnyAsync(x => x.Name == name && x.Id != id, ct))
            throw new UserException("Tip greške sa tim nazivom već postoji.", nameof(CountryUpsertRequest.Name));
    }
}

public interface IAppointmentTypeService : ICRUDService<AppointmentTypeResponse, NameSearchObject, AppointmentTypeUpsertRequest, AppointmentTypeUpsertRequest> { }

public class AppointmentTypeService : BaseCRUDService<AppointmentTypeResponse, NameSearchObject, AppointmentType, AppointmentTypeUpsertRequest, AppointmentTypeUpsertRequest>, IAppointmentTypeService
{
    public AppointmentTypeService(IrteqiDbContext context) : base(context) { }

    protected override IQueryable<AppointmentType> AddFilter(NameSearchObject search, IQueryable<AppointmentType> query) =>
        string.IsNullOrWhiteSpace(search.Name) ? query : query.Where(x => x.Name.Contains(search.Name));

    protected override Task BeforeInsertAsync(AppointmentTypeUpsertRequest request, AppointmentType entity, CancellationToken ct) =>
        EnsureUniqueAsync(request.Name, 0, ct);

    protected override Task BeforeUpdateAsync(AppointmentTypeUpsertRequest request, AppointmentType entity, CancellationToken ct) =>
        EnsureUniqueAsync(request.Name, entity.Id, ct);

    protected override Task<int> CountUsagesAsync(AppointmentType entity, CancellationToken ct) =>
        Context.Appointments.CountAsync(x => x.AppointmentTypeId == entity.Id, ct);

    private async Task EnsureUniqueAsync(string name, int id, CancellationToken ct)
    {
        if (await Context.AppointmentTypes.AnyAsync(x => x.Name == name && x.Id != id, ct))
            throw new UserException("Tip termina sa tim nazivom već postoji.", nameof(CountryUpsertRequest.Name));
    }
}

public interface IScheduleSlotService : ICRUDService<ScheduleSlotResponse, ScheduleSlotSearchObject, ScheduleSlotUpsertRequest, ScheduleSlotUpsertRequest> { }

/// <summary>Fiksni raspored akademije: blokovi istog dana se ne smiju preklapati.</summary>
public class ScheduleSlotService : BaseCRUDService<ScheduleSlotResponse, ScheduleSlotSearchObject, ScheduleSlot, ScheduleSlotUpsertRequest, ScheduleSlotUpsertRequest>, IScheduleSlotService
{
    public ScheduleSlotService(IrteqiDbContext context) : base(context) { }

    protected override IQueryable<ScheduleSlot> AddFilter(ScheduleSlotSearchObject search, IQueryable<ScheduleSlot> query) =>
        search.DayOfWeek.HasValue ? query.Where(x => x.DayOfWeek == search.DayOfWeek) : query;

    protected override IQueryable<ScheduleSlot> ApplyOrder(IQueryable<ScheduleSlot> query) =>
        query.OrderBy(x => x.DayOfWeek).ThenBy(x => x.StartTime).ThenBy(x => x.Id);

    protected override Task BeforeInsertAsync(ScheduleSlotUpsertRequest request, ScheduleSlot entity, CancellationToken ct) =>
        ValidateAsync(request, 0, ct);

    protected override async Task BeforeUpdateAsync(ScheduleSlotUpsertRequest request, ScheduleSlot entity, CancellationToken ct)
    {
        await ValidateAsync(request, entity.Id, ct);
        var future = await CountFutureActiveAppointmentsAsync(entity.Id, ct);
        if (future > 0)
            throw new UserException($"Blok se ne može mijenjati: u njemu postoji {future} budućih aktivnih termina.");
    }

    public override async Task DeleteAsync(int id, CancellationToken ct = default)
    {
        var future = await CountFutureActiveAppointmentsAsync(id, ct);
        if (future > 0)
            throw new UserException($"Blok se ne može obrisati: u njemu postoji {future} budućih aktivnih termina.");
        await base.DeleteAsync(id, ct);
    }

    // Prošli termini ostaju u historiji, pa ni blok koji koriste ne smije nestati.
    protected override Task<int> CountUsagesAsync(ScheduleSlot entity, CancellationToken ct) =>
        Context.Appointments.CountAsync(x => x.ScheduleSlotId == entity.Id, ct);

    private Task<int> CountFutureActiveAppointmentsAsync(int slotId, CancellationToken ct)
    {
        var now = DateTime.UtcNow;
        return Context.Appointments.CountAsync(x => x.ScheduleSlotId == slotId && x.StartAt > now &&
            (x.Status == AppointmentStatus.Pending || x.Status == AppointmentStatus.Confirmed), ct);
    }

    private async Task ValidateAsync(ScheduleSlotUpsertRequest request, int id, CancellationToken ct)
    {
        if (request.EndTime <= request.StartTime)
            throw new UserException("Kraj bloka mora biti nakon početka.");
        if ((request.EndTime!.Value - request.StartTime!.Value).TotalMinutes < request.SlotMinutes)
            throw new UserException("Blok mora biti dovoljno dug za barem jedan termin.");
        var overlaps = await Context.ScheduleSlots.AnyAsync(x => x.Id != id && x.DayOfWeek == request.DayOfWeek &&
            x.StartTime < request.EndTime && request.StartTime < x.EndTime, ct);
        if (overlaps)
            throw new UserException("Blok se preklapa sa postojećim blokom istog dana.");
    }
}

public interface ISurahService : IService<SurahResponse, SurahSearchObject>
{
    Task<SurahResponse> UpdateAsync(int id, SurahUpdateRequest request, CancellationToken ct = default);
}

/// <summary>Sure se ne dodaju i ne brišu; mijenjaju se samo bosanski naziv i značenje naziva.</summary>
public class SurahService : BaseService<SurahResponse, SurahSearchObject, Surah>, ISurahService
{
    private readonly IMemoryCache _cache;

    public SurahService(IrteqiDbContext context, IMemoryCache cache) : base(context)
    {
        _cache = cache;
    }

    protected override IQueryable<Surah> AddFilter(SurahSearchObject search, IQueryable<Surah> query)
    {
        if (string.IsNullOrWhiteSpace(search.Text))
            return query;
        if (int.TryParse(search.Text, out var number))
            return query.Where(x => x.Id == number);
        return query.Where(x => x.NameBosnian.Contains(search.Text) || x.NameArabic.Contains(search.Text) || x.Meaning.Contains(search.Text));
    }

    public async Task<SurahResponse> UpdateAsync(int id, SurahUpdateRequest request, CancellationToken ct = default)
    {
        var surah = await Context.Surahs.FindAsync([id], ct) ?? throw new NotFoundException();
        surah.NameBosnian = request.NameBosnian;
        surah.Meaning = request.Meaning;
        await Context.SaveChangesAsync(ct);
        _cache.Remove(StatisticsService.SurahsCacheKey);
        return await GetByIdAsync(id, ct);
    }
}

public interface IAyahService : IService<AyahResponse, AyahSearchObject> { }

public class AyahService : BaseService<AyahResponse, AyahSearchObject, Ayah>, IAyahService
{
    public AyahService(IrteqiDbContext context) : base(context) { }

    protected override IQueryable<Ayah> AddFilter(AyahSearchObject search, IQueryable<Ayah> query)
    {
        if (search.SurahId.HasValue)
            query = query.Where(x => x.SurahId == search.SurahId);
        if (search.AyahFrom.HasValue)
            query = query.Where(x => x.NumberInSurah >= search.AyahFrom);
        if (search.AyahTo.HasValue)
            query = query.Where(x => x.NumberInSurah <= search.AyahTo);
        if (search.JuzNumber.HasValue)
            query = query.Where(x => x.JuzNumber == search.JuzNumber);
        return query;
    }
}
