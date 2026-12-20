namespace Irteqi.Model.Responses;

/// <summary>Odgovor nakon prijave ili registracije: token i osnovni podaci o korisniku.</summary>
public class AuthResponse
{
    public string Token { get; set; } = null!;
    public DateTime ExpiresAt { get; set; }
    public UserResponse User { get; set; } = null!;
}
