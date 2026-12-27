namespace Irteqi.Services.Interfaces;

/// <summary>Ko šalje zahtjev — uvijek iz JWT tokena, nikad iz tijela zahtjeva.</summary>
public interface ICurrentUserService
{
    int UserId { get; }
    /// <summary>Null kad promjenu ne pravi korisnik nego pozadinski posao na serveru.</summary>
    int? UserIdOrSystem { get; }
    bool IsInRole(string role);
}
