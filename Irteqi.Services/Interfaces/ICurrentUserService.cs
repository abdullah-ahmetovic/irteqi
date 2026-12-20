namespace Irteqi.Services.Interfaces;

/// <summary>Ko šalje zahtjev — uvijek iz JWT tokena, nikad iz tijela zahtjeva.</summary>
public interface ICurrentUserService
{
    int UserId { get; }
    bool IsInRole(string role);
}
