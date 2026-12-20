using System.Text.Json;
using Irteqi.Model.Messages;
using Microsoft.Extensions.Logging;
using RabbitMQ.Client;

namespace Irteqi.Services.Messaging;

/// <summary>Podaci za spajanje na RabbitMQ iz .env (RABBITMQ_HOST, RABBITMQ_PORT, RABBITMQ_USER, RABBITMQ_PASSWORD).</summary>
public record RabbitMqSettings(string Host, int Port, string User, string Password)
{
    public static RabbitMqSettings FromEnvironment() => new(
        Environment.GetEnvironmentVariable("RABBITMQ_HOST") ?? "localhost",
        int.Parse(Environment.GetEnvironmentVariable("RABBITMQ_PORT") ?? "5672"),
        Environment.GetEnvironmentVariable("RABBITMQ_USER") ?? throw new InvalidOperationException("U .env fajlu nedostaje RABBITMQ_USER."),
        Environment.GetEnvironmentVariable("RABBITMQ_PASSWORD") ?? throw new InvalidOperationException("U .env fajlu nedostaje RABBITMQ_PASSWORD."));
}

/// <summary>
/// Objavljuje poruke za Worker. Jedna (singleton) konekcija za cijeli API; ako RabbitMQ nije dostupan,
/// greška se loguje, a korisnikova akcija (koja je već snimljena u bazu) ne pada — e-mail je dodatno obavještenje.
/// </summary>
public sealed class RabbitMqPublisher : IMessagePublisher, IAsyncDisposable
{
    private readonly RabbitMqSettings _settings;
    private readonly ILogger<RabbitMqPublisher> _logger;
    private readonly SemaphoreSlim _lock = new(1, 1);
    private IConnection? _connection;
    private IChannel? _channel;

    public RabbitMqPublisher(RabbitMqSettings settings, ILogger<RabbitMqPublisher> logger)
    {
        _settings = settings;
        _logger = logger;
    }

    public async Task PublishAsync<T>(T message, CancellationToken ct = default) where T : class
    {
        var queue = MessageQueues.NameOf(typeof(T));
        try
        {
            await _lock.WaitAsync(ct);
            try
            {
                var channel = await GetChannelAsync(ct);
                var body = JsonSerializer.SerializeToUtf8Bytes(message);
                var properties = new BasicProperties { Persistent = true, ContentType = "application/json", Type = typeof(T).Name };
                await channel.BasicPublishAsync("", queue, mandatory: false, properties, body, ct);
            }
            finally
            {
                _lock.Release();
            }
            _logger.LogInformation("Objavljena poruka {Queue}.", queue);
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            _logger.LogError(ex, "Poruka {Queue} nije objavljena na RabbitMQ.", queue);
            await ResetAsync();
        }
    }

    private async Task<IChannel> GetChannelAsync(CancellationToken ct)
    {
        if (_channel is { IsOpen: true })
            return _channel;

        var factory = new ConnectionFactory
        {
            HostName = _settings.Host,
            Port = _settings.Port,
            UserName = _settings.User,
            Password = _settings.Password,
        };
        _connection = await factory.CreateConnectionAsync("irteqi-api", ct);
        _channel = await _connection.CreateChannelAsync(cancellationToken: ct);
        foreach (var type in MessageQueues.MessageTypes)
        {
            var queue = MessageQueues.NameOf(type);
            await _channel.QueueDeclareAsync(MessageQueues.DeadLetterOf(queue), durable: true, exclusive: false, autoDelete: false, cancellationToken: ct);
            await _channel.QueueDeclareAsync(queue, durable: true, exclusive: false, autoDelete: false,
                arguments: MessageQueues.Arguments(queue), cancellationToken: ct);
        }
        return _channel;
    }

    private async Task ResetAsync()
    {
        try
        {
            if (_channel is not null) await _channel.DisposeAsync();
            if (_connection is not null) await _connection.DisposeAsync();
        }
        catch (Exception ex)
        {
            _logger.LogDebug(ex, "Zatvaranje neispravne RabbitMQ konekcije.");
        }
        _channel = null;
        _connection = null;
    }

    public async ValueTask DisposeAsync()
    {
        await ResetAsync();
        _lock.Dispose();
    }
}
