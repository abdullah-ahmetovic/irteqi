using Irteqi.API.Hubs;
using Irteqi.Services;

namespace Irteqi.API.Jobs;

/// <summary>
/// Pozadinski posao: svake minute (i odmah po pokretanju API-ja) odbija zahtjeve za termin na koje učitelj nije odgovorio
/// do početka termina, da učeniku ne ostanu zauvijek „na čekanju“.
/// </summary>
public class ExpiredAppointmentsJob : BackgroundService
{
    private static readonly TimeSpan Interval = TimeSpan.FromMinutes(1);

    private readonly IServiceScopeFactory _scopes;
    private readonly ILogger<ExpiredAppointmentsJob> _logger;

    public ExpiredAppointmentsJob(IServiceScopeFactory scopes, ILogger<ExpiredAppointmentsJob> logger)
    {
        _scopes = scopes;
        _logger = logger;
    }

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        using var timer = new PeriodicTimer(Interval);
        do
        {
            try
            {
                // Posao živi koliko i API, a DbContext i servisi su Scoped, pa svaki prolaz dobija svoj scope.
                await using var scope = _scopes.CreateAsyncScope();
                await scope.ServiceProvider.GetRequiredService<IAppointmentService>().RejectExpiredAsync(stoppingToken);
                await scope.ServiceProvider.GetRequiredService<NotificationPusher>().PushAsync();
            }
            catch (Exception ex) when (ex is not OperationCanceledException)
            {
                // Npr. baza kratko nije dostupna ili je učitelj odgovorio u istom trenutku: sljedeći prolaz je za minutu.
                _logger.LogWarning(ex, "Istekli zahtjevi za termin nisu obrađeni.");
            }
        }
        while (await timer.WaitForNextTickAsync(stoppingToken));
    }
}
