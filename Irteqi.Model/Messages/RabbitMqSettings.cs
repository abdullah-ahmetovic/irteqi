namespace Irteqi.Model.Messages;

/// <summary>Podaci za spajanje na RabbitMQ iz .env; koriste ih API (šalje poruke) i Worker (prima ih).</summary>
public record RabbitMqSettings(string Host, int Port, string User, string Password)
{
    public static RabbitMqSettings FromEnvironment() => new(
        EnvironmentSettings.Required("RABBITMQ_HOST"),
        int.Parse(EnvironmentSettings.Required("RABBITMQ_PORT")),
        EnvironmentSettings.Required("RABBITMQ_USER"),
        EnvironmentSettings.Required("RABBITMQ_PASSWORD"));
}
