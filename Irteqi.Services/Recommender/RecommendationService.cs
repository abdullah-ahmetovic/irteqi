using Irteqi.Model.Enums;
using Irteqi.Model.Responses;
using Irteqi.Services.Database;
using Microsoft.EntityFrameworkCore;

namespace Irteqi.Services.Recommender;

public interface IRecommendationService
{
    /// <summary>Top 5 dijelova za ponavljanje sa objašnjenjem (učitelj za svog učenika, učenik za sebe).</summary>
    Task<RecommendationsResponse> GetForStudentAsync(int studentId, CancellationToken ct = default);
}

/// <summary>
/// „Preporučeno za ponavljanje“: ponderisano bodovanje prioriteta + SM-2.
/// prioritet = 0,45·zakašnjenje + 0,35·greške + 0,20·slaba ocjena (svaki faktor 0–1).
/// Kandidati su segmenti kojima je po SM-2 došao dan za ponavljanje i segmenti sa prioritetom ≥ 0,35, ako nisu već u
/// otvorenom zadatku ponavljanja. Vraća najviše 5, od najvećeg prioriteta.
/// Detaljan opis: recommender-dokumentacija.md u repozitoriju.
/// </summary>
public class RecommendationService : IRecommendationService
{
    public const double WeightOverdue = 0.45;
    public const double WeightMistakes = 0.35;
    public const double WeightGrade = 0.20;
    public const double MinPriority = 0.35;
    public const double MinContributionForExplanation = 0.08;
    public const int MaxItems = 5;
    /// <summary>Koliko zadnjih predaja se gleda za greške.</summary>
    public const int RecentSubmissions = 3;

    private readonly IrteqiDbContext _context;
    private readonly IAccessService _access;
    private readonly AcademyClock _clock;

    public RecommendationService(IrteqiDbContext context, IAccessService access, AcademyClock clock)
    {
        _context = context;
        _access = access;
        _clock = clock;
    }

    public async Task<RecommendationsResponse> GetForStudentAsync(int studentId, CancellationToken ct = default)
    {
        await _access.EnsureCanViewStudentAsync(studentId, ct);

        var segments = await _context.MemorizedSegments.AsNoTracking().Include(x => x.Surah)
            .Where(x => x.StudentId == studentId)
            .OrderBy(x => x.MemorizedAt).ThenBy(x => x.Id)
            .ToListAsync(ct);
        if (segments.Count == 0)
            return new RecommendationsResponse { Message = "Preporuke će se pojaviti nakon prvog odobrenog zadatka." };

        // Svi signali za učenika učitavaju se sa tri upita (bez upita po segmentu).
        var openRevisionTasks = await _context.PlanTasks.AsNoTracking()
            .Where(t => t.Plan.StudentId == studentId && !t.Plan.IsArchived && t.Type == TaskType.Revision &&
                        (t.Status == PlanTaskStatus.Pending || t.Status == PlanTaskStatus.Submitted || t.Status == PlanTaskStatus.Returned))
            .Select(t => new { t.SurahId, t.AyahFrom, t.AyahTo })
            .ToListAsync(ct);

        var reviewedSubmissions = await _context.Submissions.AsNoTracking()
            .Where(s => s.PlanTask.Plan.StudentId == studentId && s.Review != null)
            .Select(s => new
            {
                s.SubmittedAt,
                s.PlanTask.SurahId,
                s.PlanTask.AyahFrom,
                s.PlanTask.AyahTo,
                s.Review!.Grade,
                s.Review.ReviewedAt,
                Mistakes = s.Review.Mistakes.Select(m => new { m.Ayah.NumberInSurah, TypeName = m.MistakeType.Name }).ToList(),
            })
            .ToListAsync(ct);

        var today = _clock.Today;
        var items = new List<(double Priority, RecommendationResponse Item)>();

        foreach (var seg in segments)
        {
            if (openRevisionTasks.Any(t => t.SurahId == seg.SurahId && SegmentValidator.Overlaps(t.AyahFrom, t.AyahTo, seg.AyahFrom, seg.AyahTo)))
                continue;

            // Predaje čiji zadatak pokriva (dio) segmenta, od najnovije.
            var covering = reviewedSubmissions
                .Where(s => s.SurahId == seg.SurahId && SegmentValidator.Overlaps(s.AyahFrom, s.AyahTo, seg.AyahFrom, seg.AyahTo))
                .OrderByDescending(s => s.SubmittedAt)
                .ToList();

            // 1) Zakašnjenje: koliko je puta prekoračen preporučeni razmak (najviše 3×). Bez ponavljanja → 1.
            int? daysSince = seg.LastRevisedAt is null ? null : today.DayNumber - _clock.DateOf(seg.LastRevisedAt.Value).DayNumber;
            var overdue = daysSince is null ? 1.0 : Math.Min((double)daysSince.Value / Math.Max(seg.IntervalDays, 1), 3) / 3;

            // 2) Greške u zadnje 3 predaje, samo one na ajetima ovog segmenta (5 i više grešaka → 1).
            var recent = covering.Take(RecentSubmissions).ToList();
            var recentMistakes = recent
                .SelectMany(s => s.Mistakes)
                .Where(m => m.NumberInSurah >= seg.AyahFrom && m.NumberInSurah <= seg.AyahTo)
                .ToList();
            var mistakes = Math.Min(recentMistakes.Count / 5.0, 1);

            // 3) Slaba zadnja ocjena učitelja (5 → 0, 1 → 1). Bez ocjene → 0,5.
            var lastGrade = covering.OrderByDescending(s => s.ReviewedAt).Select(s => (int?)s.Grade).FirstOrDefault();
            var weakGrade = lastGrade is null ? 0.5 : (5 - lastGrade.Value) / 4.0;

            var priority = WeightOverdue * overdue + WeightMistakes * mistakes + WeightGrade * weakGrade;
            // Dio kojem je došao dan za ponavljanje uvijek je kandidat; prioritet mu određuje samo mjesto u listi.
            var isDue = seg.NextDueDate <= today;
            if (!isDue && priority < MinPriority)
                continue;

            items.Add((priority, new RecommendationResponse
            {
                MemorizedSegmentId = seg.Id,
                SurahId = seg.SurahId,
                SurahName = seg.Surah.NameBosnian,
                AyahFrom = seg.AyahFrom,
                AyahTo = seg.AyahTo,
                Priority = Math.Round(priority, 2),
                OverdueFactor = Math.Round(overdue, 2),
                MistakesFactor = Math.Round(mistakes, 2),
                WeakGradeFactor = Math.Round(weakGrade, 2),
                LastRevisedAt = seg.LastRevisedAt,
                IntervalDays = seg.IntervalDays,
                Explanations = Explain(daysSince, seg.IntervalDays, overdue, recentMistakes.Select(m => m.TypeName).ToList(), mistakes,
                    recent.Count, lastGrade, weakGrade),
            }));
        }

        // Najveći prioritet prvi; kod jednakog prioriteta ranije naučeno ima prednost (lista je već tako poredana).
        return new RecommendationsResponse
        {
            Items = items.OrderByDescending(x => x.Priority).Take(MaxItems).Select(x => x.Item).ToList(),
            Message = items.Count == 0 ? "Trenutno nema dijelova kojima je potrebno ponavljanje." : null,
        };
    }

    /// <summary>Rečenica za svaki faktor koji u prioritet donosi najmanje 0,08.</summary>
    private static List<string> Explain(int? daysSince, int interval, double overdue, List<string> mistakeTypes, double mistakes,
        int submissionCount, int? lastGrade, double weakGrade)
    {
        var result = new List<string>();
        if (WeightOverdue * overdue >= MinContributionForExplanation)
        {
            result.Add(daysSince is null
                ? "Još nema evidentiranih ponavljanja za ovaj dio."
                : $"Prošlo je {daysSince} {Days(daysSince.Value)} od posljednjeg ponavljanja (preporučeni razmak: {interval} {Days(interval)}).");
        }
        if (WeightMistakes * mistakes >= MinContributionForExplanation)
        {
            var mostCommon = mistakeTypes.GroupBy(x => x).OrderByDescending(g => g.Count()).First().Key;
            result.Add($"{mistakeTypes.Count} {Mistakes(mistakeTypes.Count)} {(submissionCount == 1 ? "u posljednjoj predaji" : $"u posljednje {submissionCount} predaje")} (najčešće: {mostCommon.ToLowerInvariant()}).");
        }
        if (WeightGrade * weakGrade >= MinContributionForExplanation)
        {
            result.Add(lastGrade is null ? "Još nema ocjene učitelja za ovaj dio." : $"Posljednja ocjena učitelja: {lastGrade}/5.");
        }
        return result;
    }

    private static string Days(int n) => n % 10 == 1 && n % 100 != 11 ? "dan" : "dana";

    private static string Mistakes(int n) => (n % 10, n % 100) switch
    {
        (1, not 11) => "greška",
        (>= 2 and <= 4, < 12 or > 14) => "greške",
        _ => "grešaka",
    };
}
