namespace Irteqi.Model.Messages;

/// <summary>Poruka koju API objavljuje na RabbitMQ, a Worker iz nje šalje e-mail.</summary>
public class PasswordResetRequested
{
    public string Email { get; set; } = null!;
    public string FullName { get; set; } = null!;
    public string Code { get; set; } = null!;
    public int ValidMinutes { get; set; }
}
