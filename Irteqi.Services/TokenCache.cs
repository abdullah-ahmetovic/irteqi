namespace Irteqi.Services;

/// <summary>
/// Ključevi za provjeru tokena koja se radi pri svakom zahtjevu. Rezultat se kratko čuva u memoriji (IMemoryCache),
/// a odjava, blokiranje i deaktivacija ga odmah mijenjaju, pa vrijede bez čekanja.
/// </summary>
public static class TokenCache
{
    public static readonly TimeSpan Duration = TimeSpan.FromMinutes(1);

    public static string Revoked(string jti) => $"token-revoked:{jti}";

    public static string ActiveUser(int userId) => $"user-active:{userId}";
}
