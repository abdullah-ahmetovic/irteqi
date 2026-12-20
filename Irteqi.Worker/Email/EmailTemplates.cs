using System.Net;
using System.Text.Json;
using Irteqi.Model.Messages;

namespace Irteqi.Worker.Email;

/// <summary>Šablon e-maila za svaku vrstu poruke (bosanski jezik). Sav tekst iz poruke se HTML-enkodira.</summary>
public static class EmailTemplates
{
    public static EmailContent Build(string messageType, ReadOnlySpan<byte> body) => messageType switch
    {
        nameof(PasswordResetRequested) => From(Deserialize<PasswordResetRequested>(body)),
        nameof(EnrollmentDecided) => From(Deserialize<EnrollmentDecided>(body)),
        nameof(TaskAssigned) => From(Deserialize<TaskAssigned>(body)),
        nameof(TaskCancelled) => From(Deserialize<TaskCancelled>(body)),
        nameof(SubmissionReviewed) => From(Deserialize<SubmissionReviewed>(body)),
        nameof(AppointmentRequested) => From(Deserialize<AppointmentRequested>(body)),
        nameof(AppointmentStatusChanged) => From(Deserialize<AppointmentStatusChanged>(body)),
        _ => throw new InvalidOperationException($"Nepoznata vrsta poruke: {messageType}"),
    };

    private static T Deserialize<T>(ReadOnlySpan<byte> body) =>
        JsonSerializer.Deserialize<T>(body) ?? throw new InvalidOperationException($"Prazna poruka {typeof(T).Name}.");

    private static EmailContent From(PasswordResetRequested m) => new(m.Email, m.FullName, "Kod za promjenu lozinke",
        Layout(m.FullName,
            $"<p>Vaš kod za promjenu lozinke je:</p><p style=\"font-size:28px;font-weight:bold;letter-spacing:6px\">{E(m.Code)}</p>" +
            $"<p>Kod vrijedi {m.ValidMinutes} minuta. Ako niste tražili promjenu lozinke, zanemarite ovu poruku.</p>"));

    private static EmailContent From(EnrollmentDecided m) => m.Approved
        ? new(m.Email, m.StudentName, "Upis je odobren",
            Layout(m.StudentName, $"<p>Vaš zahtjev za upis u akademiju je odobren. Vaš učitelj je <b>{E(m.TeacherName)}</b>.</p>" +
                                  "<p>Plan učenja ćete vidjeti u aplikaciji čim ga učitelj napravi.</p>"))
        : new(m.Email, m.StudentName, "Upis nije odobren",
            Layout(m.StudentName, $"<p>Vaš zahtjev za upis nažalost nije odobren.</p><p>Razlog: {E(m.Reason)}</p>" +
                                  "<p>U aplikaciji možete poslati novi zahtjev.</p>"));

    private static EmailContent From(TaskAssigned m) => new(m.Email, m.StudentName, $"Novi zadatak: {m.Segment}",
        Layout(m.StudentName, $"<p>Učitelj {E(m.TeacherName)} vam je zadao novi zadatak.</p>" +
                              $"<p><b>{E(m.TaskType)}:</b> {E(m.Segment)}<br><b>Rok:</b> {m.DueDate:dd.MM.yyyy.}</p>"));

    private static EmailContent From(TaskCancelled m) => new(m.Email, m.StudentName, $"Zadatak je otkazan: {m.Segment}",
        Layout(m.StudentName, $"<p>Zadatak <b>{E(m.Segment)}</b> je otkazan.</p><p>Razlog: {E(m.Reason)}</p>"));

    private static EmailContent From(SubmissionReviewed m) => new(m.Email, m.StudentName,
        m.Approved ? $"Zadatak odobren: {m.Segment}" : $"Vraćeno na ponavljanje: {m.Segment}",
        Layout(m.StudentName, $"<p>Učitelj je pregledao vašu predaju za <b>{E(m.Segment)}</b>.</p>" +
                              $"<p><b>Ocjena:</b> {m.Grade}/5<br><b>Označenih grešaka:</b> {m.MistakeCount}</p>" +
                              (string.IsNullOrWhiteSpace(m.Comment) ? "" : $"<p><b>Komentar:</b> {E(m.Comment)}</p>") +
                              (m.Approved ? "" : "<p>Ponovite gradivo i pošaljite novi snimak iz aplikacije.</p>")));

    private static EmailContent From(AppointmentRequested m) => new(m.Email, m.TeacherName, $"Novi zahtjev za termin: {m.When}",
        Layout(m.TeacherName, $"<p>Učenik <b>{E(m.StudentName)}</b> traži termin.</p>" +
                              $"<p><b>Tip:</b> {E(m.AppointmentType)}<br><b>Vrijeme:</b> {E(m.When)}</p>" +
                              (string.IsNullOrWhiteSpace(m.StudentNote) ? "" : $"<p><b>Napomena:</b> {E(m.StudentNote)}</p>") +
                              "<p>Termin potvrdite ili odbijte u desktop aplikaciji.</p>"));

    private static EmailContent From(AppointmentStatusChanged m) => new(m.Email, m.RecipientName, $"Termin: {m.NewStatus.ToLowerInvariant()}",
        Layout(m.RecipientName, $"<p>Termin <b>{E(m.AppointmentType)}</b> ({E(m.When)}) ima novi status: <b>{E(m.NewStatus)}</b>.</p>" +
                                (string.IsNullOrWhiteSpace(m.Reason) ? "" : $"<p>Razlog: {E(m.Reason)}</p>")));

    private static string Layout(string name, string content) =>
        "<div style=\"font-family:Segoe UI,Arial,sans-serif;font-size:15px;color:#1e2b27;max-width:560px\">" +
        $"<p>Es-selamu alejkum, {E(name)},</p>{content}" +
        "<p style=\"color:#5f6e68;font-size:13px;margin-top:24px\">Irteqi — akademija za hifz<br>Ova poruka je poslana automatski.</p></div>";

    private static string E(string? text) => WebUtility.HtmlEncode(text ?? "");
}
