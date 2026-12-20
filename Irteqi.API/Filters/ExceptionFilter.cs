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
            _ => (StatusCodes.Status500InternalServerError, "Došlo je do greške na serveru. Pokušajte ponovo."),
        };

        if (status == StatusCodes.Status500InternalServerError)
            _logger.LogError(context.Exception, "Neobrađena greška: {Path}", context.HttpContext.Request.Path);

        context.Result = new ObjectResult(new { errors = new Dictionary<string, string[]> { ["userError"] = [message] } })
        {
            StatusCode = status,
        };
        context.ExceptionHandled = true;
    }
}
