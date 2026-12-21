namespace Irteqi.Model;

/// <summary>Konfiguracija iz .env fajla. Vrijednosti se ne podrazumijevaju u kodu: ako neka nedostaje, aplikacija to jasno javi pri pokretanju.</summary>
public static class EnvironmentSettings
{
    public static string Required(string name) => Environment.GetEnvironmentVariable(name)
        ?? throw new InvalidOperationException($"U .env fajlu nedostaje {name}.");
}
