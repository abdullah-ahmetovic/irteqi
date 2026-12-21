using Irteqi.Model;
using MailKit.Net.Smtp;
using MailKit.Security;
using MimeKit;

namespace Irteqi.Worker.Email;

/// <summary>SMTP podešavanja iz .env (SMTP_HOST, SMTP_PORT, SMTP_USE_SSL, SMTP_USER, SMTP_PASSWORD, SMTP_FROM).</summary>
public record SmtpSettings(string Host, int Port, bool UseSsl, string? User, string? Password, string From)
{
    public static SmtpSettings FromEnvironment() => new(
        EnvironmentSettings.Required("SMTP_HOST"),
        int.Parse(EnvironmentSettings.Required("SMTP_PORT")),
        bool.Parse(EnvironmentSettings.Required("SMTP_USE_SSL")),
        Environment.GetEnvironmentVariable("SMTP_USER"),
        Environment.GetEnvironmentVariable("SMTP_PASSWORD"),
        EnvironmentSettings.Required("SMTP_FROM"));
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
        // Lokalni smtp4dev radi bez enkripcije. Kod pravih servera port 465 koristi SSL od početka, a ostali (587) STARTTLS.
        var security = !_settings.UseSsl ? SecureSocketOptions.None
            : _settings.Port == 465 ? SecureSocketOptions.SslOnConnect
            : SecureSocketOptions.StartTls;
        await client.ConnectAsync(_settings.Host, _settings.Port, security, ct);
        if (!string.IsNullOrEmpty(_settings.User))
            await client.AuthenticateAsync(_settings.User, _settings.Password ?? "", ct);
        await client.SendAsync(message, ct);
        await client.DisconnectAsync(true, ct);
    }
}
