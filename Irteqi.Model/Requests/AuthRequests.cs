using System.ComponentModel.DataAnnotations;

namespace Irteqi.Model.Requests;

public enum ClientApp
{
    Desktop,
    Mobile
}

public class LoginRequest
{
    [Required(ErrorMessage = "Korisničko ime je obavezno.")]
    public string Username { get; set; } = null!;

    [Required(ErrorMessage = "Lozinka je obavezna.")]
    public string Password { get; set; } = null!;

    /// <summary>Desktop dozvoljava učitelje i administratore, mobilna samo učenike.</summary>
    [Required(ErrorMessage = "Navedite aplikaciju (Desktop ili Mobile).")]
    public ClientApp? Client { get; set; }
}

/// <summary>Registracija na mobilnoj aplikaciji — uvijek kreira učenika.</summary>
public class RegisterRequest : UserDataRequest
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
}

public class ForgotPasswordRequest
{
    [Required(ErrorMessage = "E-mail je obavezan.")]
    [EmailAddress(ErrorMessage = "E-mail nije u ispravnom formatu (npr. ime@domena.ba).")]
    public string Email { get; set; } = null!;
}

public class ResetPasswordRequest
{
    [Required(ErrorMessage = "E-mail je obavezan.")]
    [EmailAddress(ErrorMessage = "E-mail nije u ispravnom formatu (npr. ime@domena.ba).")]
    public string Email { get; set; } = null!;

    [Required(ErrorMessage = "Kod je obavezan.")]
    [RegularExpression(@"^\d{6}$", ErrorMessage = "Kod ima tačno 6 cifara.")]
    public string Code { get; set; } = null!;

    [Required(ErrorMessage = "Nova lozinka je obavezna.")]
    [StringLength(100, MinimumLength = 8, ErrorMessage = "Lozinka mora imati od 8 do 100 znakova.")]
    public string NewPassword { get; set; } = null!;

    [Required(ErrorMessage = "Potvrda lozinke je obavezna.")]
    [Compare(nameof(NewPassword), ErrorMessage = "Lozinke se ne podudaraju.")]
    public string NewPasswordConfirm { get; set; } = null!;
}
