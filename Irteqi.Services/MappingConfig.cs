using Irteqi.Model.Responses;
using Irteqi.Services.Database;
using Mapster;

namespace Irteqi.Services;

/// <summary>
/// Mapster mapiranja koja se ne mogu izvesti po nazivima polja.
/// (Npr. CityName se mapira sam iz City.Name, ali listu uloga treba objasniti.)
/// </summary>
public static class MappingConfig
{
    public static void Register()
    {
        TypeAdapterConfig<User, UserResponse>.NewConfig()
            .Map(d => d.Roles, s => s.UserRoles.Select(r => r.Role.Name).ToList());

        TypeAdapterConfig<Ayah, AyahResponse>.NewConfig()
            .Map(d => d.Words, s => AyahWords.Split(s.ArabicText));
    }
}
