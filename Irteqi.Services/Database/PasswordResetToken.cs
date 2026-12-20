namespace Irteqi.Services.Database;

/// <summary>Kod za reset lozinke: čuva se samo hash, vrijedi 15 minuta, koristi se jednom.</summary>
public class PasswordResetToken
{
    public int Id { get; set; }
    public int UserId { get; set; }
    public User User { get; set; } = null!;
    public string CodeHash { get; set; } = null!;
    public DateTime ExpiresAt { get; set; }
    public DateTime? UsedAt { get; set; }
    public DateTime CreatedAt { get; set; }
}
