namespace Irteqi.Model.Exceptions;

/// <summary>Traženi zapis ne postoji (HTTP 404).</summary>
public class NotFoundException : Exception
{
    public NotFoundException(string message = "Traženi zapis ne postoji.") : base(message) { }
}
