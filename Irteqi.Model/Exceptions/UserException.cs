namespace Irteqi.Model.Exceptions;

/// <summary>Kršenje poslovnog pravila — poruka se prikazuje korisniku (HTTP 400).</summary>
public class UserException : Exception
{
    public UserException(string message, string? field = null) : base(message)
    {
        Field = field;
    }

    /// <summary>Polje zahtjeva na koje se greška odnosi; aplikacija tada poruku prikaže ispod tog polja.</summary>
    public string? Field { get; }
}
