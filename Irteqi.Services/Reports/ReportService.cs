using System.Globalization;
using Irteqi.Model.Enums;
using Irteqi.Model.Exceptions;
using Irteqi.Services.Database;
using Irteqi.Services.StateMachine;
using Microsoft.EntityFrameworkCore;
using QuestPDF.Fluent;
using QuestPDF.Helpers;
using QuestPDF.Infrastructure;

namespace Irteqi.Services.Reports;

public interface IReportService
{
    /// <summary>„Izvještaj o napretku učenika“ za period (učitelj za svog učenika, administrator za svakog).</summary>
    Task<byte[]> StudentProgressAsync(int studentId, DateOnly from, DateOnly to, CancellationToken ct = default);
    /// <summary>„Izvještaj o radu učitelja / grupe“ za period (administrator bira učitelja, učitelj vidi sebe).</summary>
    Task<byte[]> TeacherWorkAsync(int? teacherId, DateOnly from, DateOnly to, CancellationToken ct = default);
}

/// <summary>PDF izvještaji. Podaci se računaju u bazi, a PDF crta QuestPDF.</summary>
public class ReportService : IReportService
{
    /// <summary>Decimalni zarez kao u aplikacijama, bez obzira na jezik računara ili kontejnera.</summary>
    private static readonly NumberFormatInfo Decimals = new() { NumberDecimalSeparator = "," };

    private const string Accent = "#1F6F5C";
    private readonly IrteqiDbContext _context;
    private readonly IAccessService _access;
    private readonly AcademyClock _clock;

    public ReportService(IrteqiDbContext context, IAccessService access, AcademyClock clock)
    {
        _context = context;
        _access = access;
        _clock = clock;
    }

    public async Task<byte[]> StudentProgressAsync(int studentId, DateOnly from, DateOnly to, CancellationToken ct = default)
    {
        await _access.EnsureCanViewStudentAsync(studentId, ct);
        var (start, end) = Range(from, to);

        var student = await _context.Users.AsNoTracking()
            .Where(u => u.Id == studentId && u.StudentProfile != null)
            .Select(u => new
            {
                Name = u.FirstName + " " + u.LastName,
                Level = u.StudentProfile!.Level.Name,
                u.StudentProfile.Goal,
                u.StudentProfile.DailyMinutes,
            })
            .FirstOrDefaultAsync(ct) ?? throw new NotFoundException("Učenik ne postoji.");
        var enrollment = await _context.EnrollmentRequests.AsNoTracking()
            .Where(e => e.StudentId == studentId && (e.Status == EnrollmentStatus.Confirmed || e.Status == EnrollmentStatus.Completed))
            .OrderByDescending(e => e.DecidedAt)
            .Select(e => new { e.DecidedAt, Teacher = e.AssignedTeacher!.FirstName + " " + e.AssignedTeacher.LastName })
            .FirstOrDefaultAsync(ct);

        var memorizedAyahs = await _context.MemorizedSegments.Where(m => m.StudentId == studentId).SumAsync(m => m.AyahTo - m.AyahFrom + 1, ct);
        var newMaterial = await _context.PlanTasks.AsNoTracking()
            .Where(t => t.Plan.StudentId == studentId && t.Type == TaskType.NewMaterial && t.Status == PlanTaskStatus.Completed &&
                        t.CompletedAt >= start && t.CompletedAt < end)
            .OrderBy(t => t.CompletedAt)
            .Select(t => new
            {
                t.Surah.NameBosnian, t.AyahFrom, t.AyahTo, t.CompletedAt,
                Grade = t.Submissions.Where(s => s.Review!.Outcome == ReviewOutcome.Approved).Select(s => (int?)s.Review!.Grade).FirstOrDefault(),
            })
            .ToListAsync(ct);
        // Novo gradivo zadano u periodu koje još nije odobreno.
        var inProgress = await _context.PlanTasks.AsNoTracking()
            .Where(t => t.Plan.StudentId == studentId && !t.Plan.IsArchived && t.Type == TaskType.NewMaterial && t.CreatedAt >= start && t.CreatedAt < end &&
                        (t.Status == PlanTaskStatus.Pending || t.Status == PlanTaskStatus.Submitted || t.Status == PlanTaskStatus.Returned))
            .OrderBy(t => t.CreatedAt)
            .Select(t => new { t.Surah.NameBosnian, t.AyahFrom, t.AyahTo })
            .ToListAsync(ct);
        var submissionCount = await _context.Submissions.CountAsync(s => s.PlanTask.Plan.StudentId == studentId &&
            s.SubmittedAt >= start && s.SubmittedAt < end, ct);
        var reviews = await _context.Reviews.AsNoTracking()
            .Where(r => r.Submission.PlanTask.Plan.StudentId == studentId && r.ReviewedAt >= start && r.ReviewedAt < end)
            .Select(r => new
            {
                r.ReviewedAt, r.Grade, r.Outcome, r.Comment, r.Submission.AttemptNo,
                Segment = r.Submission.PlanTask.Surah.NameBosnian + " " + r.Submission.PlanTask.AyahFrom + "–" + r.Submission.PlanTask.AyahTo +
                    (r.Submission.PlanTask.Type == TaskType.Revision ? " (ponavljanje)" : ""),
            })
            .OrderBy(r => r.ReviewedAt)
            .ToListAsync(ct);
        var approved = reviews.Where(r => r.Outcome == ReviewOutcome.Approved).ToList();
        var mistakes = await _context.SubmissionMistakes
            .Where(m => m.Review.Submission.PlanTask.Plan.StudentId == studentId && m.Review.ReviewedAt >= start && m.Review.ReviewedAt < end)
            .GroupBy(m => new { m.MistakeType.Name, m.MistakeType.ColorHex })
            .Select(g => new { g.Key.Name, g.Key.ColorHex, Count = g.Count() })
            .OrderByDescending(x => x.Count)
            .ToListAsync(ct);
        var allAppointments = await _context.Appointments.AsNoTracking()
            .Where(a => a.StudentId == studentId && a.StartAt >= start && a.StartAt < end)
            .OrderBy(a => a.StartAt)
            .Select(a => new { a.StartAt, a.Status, Type = a.AppointmentType.Name, a.TeacherNote })
            .ToListAsync(ct);
        var appointments = allAppointments.Where(a => a.Status == AppointmentStatus.Completed).ToList();

        return Render("Izvještaj o napretku učenika", from, to, await AuthorAsync(ct), col =>
        {
            col.Item().Element(c => KeyValues(c,
                ("Učenik", student.Name),
                ("Nivo", student.Level),
                ("Cilj", GoalName(student.Goal) + $", {student.DailyMinutes} min dnevno"),
                ("Učitelj", enrollment?.Teacher ?? "—"),
                ("Datum upisa", enrollment?.DecidedAt is { } d ? _clock.ToLocal(d).ToString("dd.MM.yyyy.") : "—"),
                ("Ukupno naučeno", $"{memorizedAyahs} ajeta ({(memorizedAyahs * 100.0 / StudentService.TotalAyahs).ToString("0.0", Decimals)} %)")));

            col.Item().PaddingTop(8).Element(c => Tiles(c,
                (newMaterial.Sum(x => x.AyahTo - x.AyahFrom + 1).ToString(), "novih ajeta"),
                (submissionCount.ToString(), "predaja"),
                (reviews.Count == 0 ? "—" : reviews.Average(r => (double)r.Grade).ToString("0.00", Decimals), "prosječna ocjena"),
                (approved.Count == 0 ? "—" : $"{Math.Round(approved.Count(r => r.AttemptNo == 1) * 100.0 / approved.Count):0} %", "odobreno iz 1. pokušaja")));

            col.Item().Element(c => Section(c, "Novo naučeno gradivo u periodu"));
            col.Item().Element(c => SimpleTable(c, ["Sura", "Ajeti", "Završeno", "Ocjena"],
                newMaterial.Select(x => new[] { x.NameBosnian, $"{x.AyahFrom}–{x.AyahTo}",
                        _clock.ToLocal(x.CompletedAt!.Value).ToString("dd.MM.yyyy."), x.Grade is { } g ? $"{g}/5" : "—" })
                    .Concat(inProgress.Select(x => new[] { x.NameBosnian, $"{x.AyahFrom}–{x.AyahTo}", "u toku", "—" }))));

            col.Item().Element(c => Section(c, "Greške po tipu"));
            col.Item().Element(c => BarChart(c, mistakes.Select(m => (m.Name, m.Count, m.ColorHex)).ToList()));

            col.Item().Element(c => Section(c, "Termini"));
            col.Item().Text($"Održano {appointments.Count} · otkazano {allAppointments.Count(a => a.Status == AppointmentStatus.Cancelled)} · " +
                            $"odbijeno {allAppointments.Count(a => a.Status == AppointmentStatus.Rejected)}");
            col.Item().Element(c => SimpleTable(c, ["Datum i vrijeme", "Tip", "Napomena učitelja"],
                appointments.Select(a => new[] { _clock.Format(a.StartAt), a.Type, a.TeacherNote ?? "—" })));

            col.Item().Element(c => Section(c, "Komentari učitelja"));
            col.Item().Element(c => SimpleTable(c, ["Datum", "Gradivo", "Ocjena", "Komentar"],
                reviews.Where(r => !string.IsNullOrWhiteSpace(r.Comment)).Select(r => new[]
                    { _clock.ToLocal(r.ReviewedAt).ToString("dd.MM.yyyy."), r.Segment, $"{r.Grade}/5", r.Comment! })));
        });
    }

    public async Task<byte[]> TeacherWorkAsync(int? teacherId, DateOnly from, DateOnly to, CancellationToken ct = default)
    {
        int id;
        if (_access.IsAdmin)
            id = teacherId ?? throw new UserException("Odaberite učitelja.");
        else if (teacherId is null || teacherId == _access.CurrentUserId)
            id = _access.CurrentUserId;
        else
            throw new ForbiddenException("Učitelj može napraviti izvještaj samo o svom radu.");

        var teacherName = await _context.Users.Where(u => u.Id == id && u.TeacherProfile != null)
            .Select(u => u.FirstName + " " + u.LastName).FirstOrDefaultAsync(ct)
            ?? throw new NotFoundException("Učitelj ne postoji.");
        var (start, end) = Range(from, to);
        var today = _clock.Today;
        var inactiveSince = DateTime.UtcNow.AddDays(-7);

        // Jedan upit: po učeniku broj predaja, prosjek, zakašnjele predaje, istekli rokovi i novo naučeno u periodu.
        // Obuhvaćeni su trenutni učenici i oni koji više nisu kod učitelja, a u ovom periodu imaju kod njega predaju, ocjenu ili završen zadatak.
        // Broji se samo rad kod ovog učitelja (Plan.TeacherId), ne i kod ranijeg.
        var submissions = _context.Submissions.Where(s => s.PlanTask.Plan.TeacherId == id);
        var inPeriod = submissions.Where(s => s.SubmittedAt >= start && s.SubmittedAt < end);
        var reviewed = submissions.Where(s => s.Review!.ReviewedAt >= start && s.Review.ReviewedAt < end);
        var tasks = _context.PlanTasks.Where(t => t.Plan.TeacherId == id);
        var completed = tasks.Where(t => t.Status == PlanTaskStatus.Completed && t.CompletedAt >= start && t.CompletedAt < end);
        var rows = await _context.Users.AsNoTracking()
            .Select(u => new
            {
                Student = u,
                IsCurrent = _context.EnrollmentRequests.Any(e => e.StudentId == u.Id && e.AssignedTeacherId == id && e.Status == EnrollmentStatus.Confirmed),
            })
            .Where(x => x.IsCurrent ||
                        inPeriod.Any(s => s.PlanTask.Plan.StudentId == x.Student.Id) ||
                        reviewed.Any(s => s.PlanTask.Plan.StudentId == x.Student.Id) ||
                        completed.Any(t => t.Plan.StudentId == x.Student.Id))
            .Select(x => new
            {
                Name = x.Student.FirstName + " " + x.Student.LastName,
                x.IsCurrent,
                Submissions = inPeriod.Count(s => s.PlanTask.Plan.StudentId == x.Student.Id),
                Average = reviewed.Where(s => s.PlanTask.Plan.StudentId == x.Student.Id).Average(s => (double?)s.Review!.Grade),
                Late = inPeriod.Count(s => s.PlanTask.Plan.StudentId == x.Student.Id && s.IsLate),
                Overdue = tasks.Count(t => t.Plan.StudentId == x.Student.Id && !t.Plan.IsArchived && t.DueDate < today &&
                    (t.Status == PlanTaskStatus.Pending || t.Status == PlanTaskStatus.Returned)),
                NewAyahs = completed.Where(t => t.Plan.StudentId == x.Student.Id && t.Type == TaskType.NewMaterial)
                    .Sum(t => (int?)(t.AyahTo - t.AyahFrom + 1)) ?? 0,
                LastActivity = submissions.Where(s => s.PlanTask.Plan.StudentId == x.Student.Id).Max(s => (DateTime?)s.SubmittedAt),
            })
            .OrderBy(x => x.Name)
            .ToListAsync(ct);
        var appointmentsByStatus = await _context.Appointments
            .Where(a => a.TeacherId == id && a.StartAt >= start && a.StartAt < end)
            .GroupBy(a => a.Status)
            .Select(g => new { Status = g.Key, Count = g.Count() })
            .ToListAsync(ct);
        var inactive = rows.Where(r => r.IsCurrent && (r.LastActivity is null || r.LastActivity < inactiveSince)).ToList();

        return Render("Izvještaj o radu učitelja / grupe", from, to, await AuthorAsync(ct), col =>
        {
            col.Item().Element(c => KeyValues(c,
                ("Učitelj", teacherName),
                ("Broj učenika (trenutno)", rows.Count(r => r.IsCurrent).ToString()),
                ("Ukupno predaja", rows.Sum(r => r.Submissions).ToString()),
                ("Novo naučeno (svi učenici)", $"{rows.Sum(r => r.NewAyahs)} ajeta")));

            col.Item().Element(c => Section(c, "Po učeniku"));
            col.Item().Element(c => SimpleTable(c, ["Učenik", "Predaje", "Prosjek", "Zakašnjele predaje", "Istekao rok", "Novo naučeno"],
                rows.Select(r => new[] { r.IsCurrent ? r.Name : $"{r.Name} (bivši učenik)", r.Submissions.ToString(), r.Average?.ToString("0.00", Decimals) ?? "—", r.Late.ToString(),
                    r.Overdue.ToString(), $"{r.NewAyahs} ajeta" })));

            col.Item().Element(c => Section(c, "Termini po statusu"));
            col.Item().Element(c => SimpleTable(c, ["Status", "Broj termina"],
                Enum.GetValues<AppointmentStatus>().Select(s => new[]
                    { StatusNames.Of(s), (appointmentsByStatus.FirstOrDefault(x => x.Status == s)?.Count ?? 0).ToString() })));

            col.Item().Element(c => Section(c, "Učenici bez aktivnosti duže od 7 dana"));
            col.Item().Element(c => SimpleTable(c, ["Učenik", "Zadnja predaja"],
                inactive.Select(r => new[] { r.Name, r.LastActivity is { } d ? _clock.ToLocal(d).ToString("dd.MM.yyyy.") : "nema predaja" })));
        });
    }

    private (DateTime Start, DateTime End) Range(DateOnly from, DateOnly to)
    {
        if (to < from)
            throw new UserException("Datum „do“ ne može biti prije datuma „od“.");
        if (to.DayNumber - from.DayNumber > 366)
            throw new UserException("Period izvještaja može biti najviše godinu dana.");
        return (_clock.ToUtc(from, TimeOnly.MinValue), _clock.ToUtc(to.AddDays(1), TimeOnly.MinValue));
    }

    private byte[] Render(string title, DateOnly from, DateOnly to, string author, Action<ColumnDescriptor> content) =>
        Document.Create(document => document.Page(page =>
        {
            page.Size(PageSizes.A4);
            page.Margin(36);
            page.DefaultTextStyle(t => t.FontSize(10));
            page.Header().Column(h =>
            {
                h.Item().Text("Irteqi — akademija za hifz").FontSize(9).FontColor(Colors.Grey.Darken1);
                h.Item().Text(title).FontSize(18).Bold().FontColor(Accent);
                h.Item().Text($"Period: {from:dd.MM.yyyy.} – {to:dd.MM.yyyy.}").FontSize(10);
                h.Item().PaddingTop(4).LineHorizontal(1).LineColor(Accent);
            });
            page.Content().PaddingTop(10).Column(col =>
            {
                col.Spacing(6);
                content(col);
            });
            page.Footer().Row(f =>
            {
                f.RelativeItem().Text($"Generisano {_clock.Format(DateTime.UtcNow)} · {author}").FontSize(8).FontColor(Colors.Grey.Darken1);
                f.RelativeItem().AlignRight().Text(t =>
                {
                    t.DefaultTextStyle(s => s.FontSize(8).FontColor(Colors.Grey.Darken1));
                    t.Span("Stranica ");
                    t.CurrentPageNumber();
                    t.Span(" od ");
                    t.TotalPages();
                });
            });
        })).GeneratePdf();

    /// <summary>Ime korisnika koji je napravio izvještaj (podnožje).</summary>
    private Task<string> AuthorAsync(CancellationToken ct) =>
        _context.Users.Where(u => u.Id == _access.CurrentUserId).Select(u => u.FirstName + " " + u.LastName).FirstAsync(ct);

    /// <summary>Najvažniji brojevi perioda, u jednom redu.</summary>
    private static void Tiles(IContainer c, params (string Value, string Label)[] tiles) =>
        c.Row(row =>
        {
            row.Spacing(8);
            foreach (var (value, label) in tiles)
                row.RelativeItem().Background("#E6F0EC").Padding(8).Column(col =>
                {
                    col.Item().AlignCenter().Text(value).FontSize(15).Bold();
                    col.Item().AlignCenter().Text(label).FontSize(9);
                });
        });

    private static void Section(IContainer c, string title) =>
        c.PaddingTop(8).Text(title).FontSize(12).SemiBold().FontColor(Accent);

    private static void KeyValues(IContainer c, params (string Key, string Value)[] rows) =>
        c.Table(t =>
        {
            t.ColumnsDefinition(d =>
            {
                d.ConstantColumn(170);
                d.RelativeColumn();
            });
            foreach (var (key, value) in rows)
            {
                t.Cell().PaddingVertical(2).Text(key).FontColor(Colors.Grey.Darken2);
                t.Cell().PaddingVertical(2).Text(value).SemiBold();
            }
        });

    private static void SimpleTable(IContainer c, string[] headers, IEnumerable<string[]> rows)
    {
        var list = rows.ToList();
        if (list.Count == 0)
        {
            c.Text("Nema podataka za ovaj period.").Italic().FontColor(Colors.Grey.Darken1);
            return;
        }
        c.Table(t =>
        {
            t.ColumnsDefinition(d =>
            {
                foreach (var _ in headers)
                    d.RelativeColumn();
            });
            t.Header(h =>
            {
                foreach (var header in headers)
                    h.Cell().Background(Colors.Grey.Lighten3).Padding(4).Text(header).SemiBold();
            });
            foreach (var row in list)
                foreach (var cell in row)
                    t.Cell().BorderBottom(0.5f).BorderColor(Colors.Grey.Lighten2).Padding(4).Text(cell);
        });
    }

    /// <summary>Jednostavan horizontalni grafikon: dužina trake je srazmjerna broju.</summary>
    private static void BarChart(IContainer c, List<(string Label, int Count, string Color)> data)
    {
        if (data.Count == 0)
        {
            c.Text("Nema označenih grešaka u ovom periodu.").Italic().FontColor(Colors.Grey.Darken1);
            return;
        }
        var max = data.Max(x => x.Count);
        c.Column(col =>
        {
            col.Spacing(3);
            foreach (var (label, count, color) in data)
            {
                col.Item().Row(r =>
                {
                    r.ConstantItem(130).Text(label);
                    r.RelativeItem().Row(bar =>
                    {
                        bar.RelativeItem(Math.Max(count, 0.001f)).Height(12).Background(color);
                        bar.RelativeItem(Math.Max(max - count, 0.001f));
                    });
                    r.ConstantItem(40).AlignRight().Text(count.ToString()).SemiBold();
                });
            }
        });
    }

    private static string GoalName(StudyGoal goal) => goal switch
    {
        StudyGoal.WholeQuran => "Cijeli Kur'an",
        StudyGoal.JuzAmma => "Amme džuz",
        _ => "Odabrane sure",
    };
}
