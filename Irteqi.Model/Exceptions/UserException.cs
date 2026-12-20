namespace Irteqi.Model.Exceptions;

/// <summary>Kršenje poslovnog pravila — poruka se prikazuje korisniku (HTTP 400).</summary>
public class UserException : Exception
{
    public UserException(string message) : base(message) { }
}
