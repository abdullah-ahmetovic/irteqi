using System.Security.Claims;
using Irteqi.Model.Exceptions;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Data.SqlClient;
using Microsoft.EntityFrameworkCore;
using Microsoft.AspNetCore.Mvc.Filters;

namespace Irteqi.API.Filters;

/// <summary>
/// Pretvara izuzetke u HTTP odgovor sa porukom. Format je isti kao kod greške validacije:
/// { "errors": { "userError": ["poruka"] } }. Klijent nikad ne dobija stack trace.
/// </summary>
public class ExceptionFilter : ExceptionFilterAttribute
{
    private const int DeadlockVictim = 1205;
    private readonly ILogger<ExceptionFilter> _logger;

    public ExceptionFilter(ILogger<ExceptionFilter> logger)
    {
        _logger = logger;
    }

    public override void OnException(ExceptionContext context)
    {
        var (status, message) = context.Exception switch
        {
            UserException e => (StatusCodes.Status400BadRequest, e.Message),
            NotFoundException e => (StatusCodes.Status404NotFound, e.Message),
            ForbiddenException e => (StatusCodes.Status403Forbidden, e.Message),
            // Jedinstveni indeks u bazi je spriječio duplikat (npr. dva istovremena zahtjeva).
            DbUpdateException { InnerException: SqlException { Number: 2601 or 2627 } } =>
                (StatusCodes.Status400BadRequest, "Isti zapis već postoji. Osvježite prikaz i pokušajte ponovo."),
            // Neko drugi je u istom trenutku promijenio iste podatke, pa je ova promjena poništena.
            var e when IsConcurrencyConflict(e) =>
                (StatusCodes.Status409Conflict, "Podaci su u međuvremenu promijenjeni. Osvježite prikaz i pokušajte ponovo."),
            _ => (StatusCodes.Status500InternalServerError, "Došlo je do greške na serveru. Pokušajte ponovo."),
        };

        if (status == StatusCodes.Status500InternalServerError)
        {
            var request = context.HttpContext.Request;
            _logger.LogError(context.Exception, "Neobrađena greška: {Method} {Path}{Query}, korisnik {UserId}", request.Method, request.Path,
                request.QueryString, context.HttpContext.User.FindFirstValue(ClaimTypes.NameIdentifier) ?? "neprijavljen");
        }

        var field = (context.Exception as UserException)?.Field ?? "userError";
        context.Result = new ObjectResult(new { errors = new Dictionary<string, string[]> { [field] = [message] } })
        {
            StatusCode = status,
        };
        context.ExceptionHandled = true;
    }

    /// <summary>Status je u međuvremenu promijenjen ili je SQL Server prekinuo jednu od dvije transakcije koje čekaju jedna drugu (greška 1205).</summary>
    private static bool IsConcurrencyConflict(Exception? exception)
    {
        for (var e = exception; e is not null; e = e.InnerException)
            if (e is DbUpdateConcurrencyException or SqlException { Number: DeadlockVictim })
                return true;
        return false;
    }
}
