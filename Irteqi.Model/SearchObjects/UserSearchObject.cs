namespace Irteqi.Model.SearchObjects;

public class UserSearchObject : BaseSearchObject
{
    /// <summary>Ime, prezime, korisničko ime ili e-mail.</summary>
    public string? Text { get; set; }
    public string? Role { get; set; }
    public bool? IsBlocked { get; set; }
    /// <summary>false = deaktivirani korisnici.</summary>
    public bool? IsActive { get; set; }
}
