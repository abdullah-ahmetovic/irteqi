namespace Irteqi.Services.Messaging;

/// <summary>Objavljuje poruku za Worker servis (e-mail). Naziv reda je naziv klase poruke.</summary>
public interface IMessagePublisher
{
    Task PublishAsync<T>(T message, CancellationToken ct = default) where T : class;
}
