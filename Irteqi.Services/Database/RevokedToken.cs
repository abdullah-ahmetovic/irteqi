namespace Irteqi.Services.Database;

/// <summary>Poništen JWT (odjava ili blokiranje) — API odbija token čiji je JTI ovdje.</summary>
public class RevokedToken
{
    public string Jti { get; set; } = null!;
    public int UserId { get; set; }
    public User User { get; set; } = null!;
    public DateTime ExpiresAt { get; set; }
}
