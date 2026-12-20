using MailKit.Net.Smtp;
using MailKit.Security;
using MimeKit;

namespace Irteqi.Worker.Email;

/// <summary>SMTP podešavanja iz .env (SMTP_HOST, SMTP_PORT, SMTP_USER, SMTP_PASSWORD, SMTP_FROM).</summary>
public record SmtpSettings(string Host, int Port, string? User, string? Password, string From)
{
    public static SmtpSettings FromEnvironment() => new(
        Environment.GetEnvironmentVariable("SMTP_HOST") ?? throw new InvalidOperationException("U .env fajlu nedostaje SMTP_HOST."),
        int.Parse(Environment.GetEnvironmentVariable("SMTP_PORT") ?? "25"),
        Environment.GetEnvironmentVariable("SMTP_USER"),
        Environment.GetEnvironmentVariable("SMTP_PASSWORD"),
        Environment.GetEnvironmentVariable("SMTP_FROM") ?? "Irteqi <no-reply@irteqi.ba>");
}

public record EmailContent(string To, string ToName, string Subject, string Html);

public interface IEmailSender
{
    Task SendAsync(EmailContent email, CancellationToken ct);
}

public class EmailSender : IEmailSender
{
    private readonly SmtpSettings _settings;

    public EmailSender(SmtpSettings settings)
    {
        _settings = settings;
    }

    public async Task SendAsync(EmailContent email, CancellationToken ct)
    {
        var message = new MimeMessage();
        message.From.Add(MailboxAddress.Parse(_settings.From));
        message.To.Add(new MailboxAddress(email.ToName, email.To));
        message.Subject = email.Subject;
        message.Body = new BodyBuilder { HtmlBody = email.Html }.ToMessageBody();

        using var client = new SmtpClient();
        // 465 = SSL od početka, 587 = STARTTLS (pravi mail serveri); lokalni smtp4dev radi bez enkripcije.
        var security = _settings.Port switch
        {
            465 => SecureSocketOptions.SslOnConnect,
            587 => SecureSocketOptions.StartTls,
            _ => SecureSocketOptions.None,
        };
        await client.ConnectAsync(_settings.Host, _settings.Port, security, ct);
        if (!string.IsNullOrEmpty(_settings.User))
            await client.AuthenticateAsync(_settings.User, _settings.Password ?? "", ct);
        await client.SendAsync(message, ct);
        await client.DisconnectAsync(true, ct);
    }
}
