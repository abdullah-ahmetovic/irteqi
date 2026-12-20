namespace Irteqi.Model.Exceptions;

/// <summary>Korisnik je prijavljen, ali nema pravo na ovu akciju ili zapis (HTTP 403).</summary>
public class ForbiddenException : Exception
{
    public ForbiddenException(string message = "Nemate pravo pristupa ovom zapisu.") : base(message) { }
}
