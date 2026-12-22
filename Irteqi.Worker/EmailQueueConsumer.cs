using Irteqi.Model.Messages;
using Irteqi.Worker.Email;
using RabbitMQ.Client;
using RabbitMQ.Client.Events;

namespace Irteqi.Worker;

/// <summary>
/// Prima poruke iz svih Irteqi redova na RabbitMQ-u i za svaku šalje e-mail.
/// Neuspjelo slanje se ponavlja nakon 1, 2, 4 i 8 sekundi; ako ni tada ne uspije, poruka ide u „….dead“ red.
/// </summary>
public sealed class EmailQueueConsumer : BackgroundService
{
    private static readonly int[] RetryDelaysSeconds = [1, 2, 4, 8];

    private readonly RabbitMqSettings _settings;
    private readonly IEmailSender _sender;
    private readonly ILogger<EmailQueueConsumer> _logger;
    private IConnection? _connection;
    private IChannel? _channel;

    public EmailQueueConsumer(RabbitMqSettings settings, IEmailSender sender, ILogger<EmailQueueConsumer> logger)
    {
        _settings = settings;
        _sender = sender;
        _logger = logger;
    }

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        await ConnectWithRetryAsync(stoppingToken);
        await _channel!.BasicQosAsync(prefetchSize: 0, prefetchCount: 5, global: false, stoppingToken);

        foreach (var type in MessageQueues.MessageTypes)
        {
            var queue = MessageQueues.NameOf(type);
            await _channel.QueueDeclareAsync(MessageQueues.DeadLetterOf(queue), durable: true, exclusive: false, autoDelete: false,
                cancellationToken: stoppingToken);
            await _channel.QueueDeclareAsync(queue, durable: true, exclusive: false, autoDelete: false,
                arguments: MessageQueues.Arguments(queue), cancellationToken: stoppingToken);

            var consumer = new AsyncEventingBasicConsumer(_channel);
            var messageType = type.Name;
            consumer.ReceivedAsync += (_, args) => HandleAsync(messageType, args, stoppingToken);
            await _channel.BasicConsumeAsync(queue, autoAck: false, consumer, stoppingToken);
            _logger.LogInformation("Worker sluša red {Queue}.", queue);
        }

        await Task.Delay(Timeout.Infinite, stoppingToken);
    }

    private async Task HandleAsync(string messageType, BasicDeliverEventArgs args, CancellationToken ct)
    {
        EmailContent email;
        try
        {
            email = EmailTemplates.Build(messageType, args.Body.Span);
        }
        catch (Exception ex)
        {
            // Neispravna poruka se ne može popraviti ponavljanjem — odmah u dead-letter red.
            _logger.LogError(ex, "Poruka {Type} nije ispravna i premještena je u dead-letter red.", messageType);
            await _channel!.BasicNackAsync(args.DeliveryTag, multiple: false, requeue: false, ct);
            return;
        }

        for (var attempt = 0; ; attempt++)
        {
            try
            {
                await _sender.SendAsync(email, ct);
                await _channel!.BasicAckAsync(args.DeliveryTag, multiple: false, ct);
                _logger.LogInformation("E-mail „{Subject}“ poslan na {To} ({Type}).", email.Subject, email.To, messageType);
                return;
            }
            catch (Exception ex) when (attempt < RetryDelaysSeconds.Length && !ct.IsCancellationRequested)
            {
                _logger.LogWarning(ex, "Slanje e-maila {Type} nije uspjelo (pokušaj {Attempt}), ponavljam za {Delay} s.",
                    messageType, attempt + 1, RetryDelaysSeconds[attempt]);
                await Task.Delay(TimeSpan.FromSeconds(RetryDelaysSeconds[attempt]), ct);
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "E-mail {Type} nije poslan ni nakon ponavljanja; poruka ide u dead-letter red.", messageType);
                await _channel!.BasicNackAsync(args.DeliveryTag, multiple: false, requeue: false, ct);
                return;
            }
        }
    }

    /// <summary>RabbitMQ se u Dockeru diže sporije od Workera, pa se spajanje ponavlja (1, 2, 4, 8 … najviše 30 s).</summary>
    private async Task ConnectWithRetryAsync(CancellationToken ct)
    {
        var factory = new ConnectionFactory
        {
            HostName = _settings.Host,
            Port = _settings.Port,
            UserName = _settings.User,
            Password = _settings.Password,
            AutomaticRecoveryEnabled = true,
        };
        var delay = TimeSpan.FromSeconds(1);
        while (true)
        {
            try
            {
                _connection = await factory.CreateConnectionAsync("irteqi-worker", ct);
                LogConnectionChanges(_connection);
                _channel = await _connection.CreateChannelAsync(cancellationToken: ct);
                _logger.LogInformation("Worker je spojen na RabbitMQ ({Host}:{Port}).", _settings.Host, _settings.Port);
                return;
            }
            catch (Exception ex) when (!ct.IsCancellationRequested)
            {
                _logger.LogWarning("RabbitMQ još nije dostupan ({Message}). Novi pokušaj za {Delay} s.", ex.Message, delay.TotalSeconds);
                await Task.Delay(delay, ct);
                delay = TimeSpan.FromSeconds(Math.Min(delay.TotalSeconds * 2, 30));
            }
        }
    }

    /// <summary>Biblioteka se poslije prekida sama ponovo spaja; ovdje se u log upisuje zašto e-mailovi u međuvremenu ne idu.</summary>
    private void LogConnectionChanges(IConnection connection)
    {
        connection.ConnectionShutdownAsync += (_, args) =>
        {
            if (args.Initiator != ShutdownInitiator.Application)
                _logger.LogWarning("Veza sa RabbitMQ-om je prekinuta: {Reason}. Worker se ponovo spaja.", args.ReplyText);
            return Task.CompletedTask;
        };
        connection.ConnectionRecoveryErrorAsync += (_, args) =>
        {
            _logger.LogWarning("Ponovno spajanje na RabbitMQ nije uspjelo: {Message}", args.Exception.Message);
            return Task.CompletedTask;
        };
        connection.RecoverySucceededAsync += (_, _) =>
        {
            _logger.LogInformation("Worker je ponovo spojen na RabbitMQ.");
            return Task.CompletedTask;
        };
    }

    public override async Task StopAsync(CancellationToken cancellationToken)
    {
        await base.StopAsync(cancellationToken);
        if (_channel is not null) await _channel.DisposeAsync();
        if (_connection is not null) await _connection.DisposeAsync();
    }
}
