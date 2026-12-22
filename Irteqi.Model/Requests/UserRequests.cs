using System.ComponentModel.DataAnnotations;

namespace Irteqi.Model.Requests;

/// <summary>Zajednička pravila za lične podatke korisnika.</summary>
public abstract class UserDataRequest
{
    [Required(ErrorMessage = "Ime je obavezno.")]
    [StringLength(50, MinimumLength = 2, ErrorMessage = "Ime mora imati od 2 do 50 znakova.")]
    public string FirstName { get; set; } = null!;

    [Required(ErrorMessage = "Prezime je obavezno.")]
    [StringLength(50, MinimumLength = 2, ErrorMessage = "Prezime mora imati od 2 do 50 znakova.")]
    public string LastName { get; set; } = null!;

    [Required(ErrorMessage = "E-mail je obavezan.")]
    [EmailAddress(ErrorMessage = "E-mail nije u ispravnom formatu (npr. ime@domena.ba).")]
    [StringLength(100, ErrorMessage = "E-mail može imati najviše 100 znakova.")]
    public string Email { get; set; } = null!;

    [RegularExpression(@"^\+387 6\d \d{3} \d{3,4}$", ErrorMessage = "Unesite ispravan broj mobitela, npr. +387 61 222 333 ili 061 222 333.")]
    public string? Phone { get => _phone; set => _phone = PhoneNumber.Format(value); }
    private string? _phone;

    public int? CityId { get; set; }
}

/// <summary>Administrator dodaje učitelja ili administratora.</summary>
public class UserInsertRequest : UserDataRequest
{
    [Required(ErrorMessage = "Korisničko ime je obavezno.")]
    [RegularExpression(@"^[a-zA-Z0-9._]{3,50}$", ErrorMessage = "Korisničko ime: 3–50 znakova, samo slova, brojevi, tačka i donja crta.")]
    public string Username { get; set; } = null!;

    [Required(ErrorMessage = "Lozinka je obavezna.")]
    [StringLength(100, MinimumLength = 8, ErrorMessage = "Lozinka mora imati od 8 do 100 znakova.")]
    public string Password { get; set; } = null!;

    [Required(ErrorMessage = "Potvrda lozinke je obavezna.")]
    [Compare(nameof(Password), ErrorMessage = "Lozinke se ne podudaraju.")]
    public string PasswordConfirm { get; set; } = null!;

    /// <summary>Teacher ili Admin (učenik se registruje sam).</summary>
    [Required(ErrorMessage = "Uloga je obavezna.")]
    public string Role { get; set; } = null!;

    public TeacherProfileRequest? TeacherProfile { get; set; }
}

/// <summary>Administrator uređuje korisnika. Lozinka se mijenja samo ako je uključeno „Izmijeni lozinku“.</summary>
public class UserUpdateRequest : UserDataRequest
{
    public bool ChangePassword { get; set; }

    [StringLength(100, MinimumLength = 8, ErrorMessage = "Lozinka mora imati od 8 do 100 znakova.")]
    public string? Password { get; set; }

    [Compare(nameof(Password), ErrorMessage = "Lozinke se ne podudaraju.")]
    public string? PasswordConfirm { get; set; }

    public TeacherProfileRequest? TeacherProfile { get; set; }
}

public class TeacherProfileRequest
{
    [StringLength(500, ErrorMessage = "Biografija može imati najviše 500 znakova.")]
    public string? Bio { get; set; }

    [StringLength(200, ErrorMessage = "Kvalifikacija može imati najviše 200 znakova.")]
    public string? Qualification { get; set; }

    [Range(1, 50, ErrorMessage = "Kapacitet mora biti od 1 do 50 učenika.")]
    public int MaxStudents { get; set; }
}

/// <summary>Korisnik mijenja svoje podatke (profil).</summary>
public class ProfileUpdateRequest : UserDataRequest
{
}

/// <summary>Korisnik mijenja svoju lozinku — stara lozinka je obavezna.</summary>
public class ChangePasswordRequest
{
    [Required(ErrorMessage = "Stara lozinka je obavezna.")]
    public string OldPassword { get; set; } = null!;

    [Required(ErrorMessage = "Nova lozinka je obavezna.")]
    [StringLength(100, MinimumLength = 8, ErrorMessage = "Lozinka mora imati od 8 do 100 znakova.")]
    public string NewPassword { get; set; } = null!;

    [Required(ErrorMessage = "Potvrda lozinke je obavezna.")]
    [Compare(nameof(NewPassword), ErrorMessage = "Lozinke se ne podudaraju.")]
    public string NewPasswordConfirm { get; set; } = null!;
}
