using System.Text.Json;
using Microsoft.Extensions.Logging;

namespace Irteqi.Services.Messaging;

/// <summary>Privremena implementacija do uvođenja RabbitMQ-a (faza 5): poruku samo upisuje u log.</summary>
public class LoggingMessagePublisher : IMessagePublisher
{
    private readonly ILogger<LoggingMessagePublisher> _logger;

    public LoggingMessagePublisher(ILogger<LoggingMessagePublisher> logger)
    {
        _logger = logger;
    }

    public Task PublishAsync<T>(T message, CancellationToken ct = default) where T : class
    {
        _logger.LogInformation("Poruka {Type}: {Body}", typeof(T).Name, JsonSerializer.Serialize(message));
        return Task.CompletedTask;
    }
}
