using System.Data;
using System.Linq.Expressions;
using Irteqi.Model;
using Irteqi.Model.Enums;
using Irteqi.Model.Exceptions;
using Irteqi.Model.Messages;
using Irteqi.Model.Requests;
using Irteqi.Model.Responses;
using Irteqi.Model.SearchObjects;
using Irteqi.Services.BaseServices;
using Irteqi.Services.Database;
using Irteqi.Services.Messaging;
using Irteqi.Services.Recommender;
using Irteqi.Services.StateMachine;
using Irteqi.Services.Storage;
using Microsoft.EntityFrameworkCore;

namespace Irteqi.Services;

public interface ISubmissionService
{
    Task<PagedResult<SubmissionResponse>> GetPagedAsync(SubmissionSearchObject search, CancellationToken ct = default);
    Task<SubmissionResponse> GetByIdAsync(int id, CancellationToken ct = default);
    /// <summary>Učenik predaje audio snimak za zadatak (Pending/Returned → Submitted).</summary>
    Task<SubmissionResponse> CreateAsync(SubmissionInsertRequest request, Stream audio, string contentType, long length, CancellationToken ct = default);
    /// <summary>Audio predaje (učenik svoj, učitelj svog učenika).</summary>
    Task<(Stream Stream, string MimeType)> OpenAudioAsync(int id, CancellationToken ct = default);
    /// <summary>Učitelj ocjenjuje predaju i označava greške (Submitted → Completed ili Returned).</summary>
    Task<SubmissionResponse> ReviewAsync(int id, ReviewInsertRequest request, CancellationToken ct = default);
}

public class SubmissionService : ISubmissionService
{
    private readonly IrteqiDbContext _context;
    private readonly IAccessService _access;
    private readonly IStatusChangeService _statusChange;
    private readonly INotificationService _notifications;
    private readonly IMessagePublisher _publisher;
    private readonly IFileStorage _storage;
    private readonly IMemorizedSegmentService _segments;
    private readonly AcademyClock _clock;

    public SubmissionService(IrteqiDbContext context, IAccessService access, IStatusChangeService statusChange,
        INotificationService notifications, IMessagePublisher publisher, IFileStorage storage, IMemorizedSegmentService segments,
        AcademyClock clock)
    {
        _context = context;
        _access = access;
        _statusChange = statusChange;
        _notifications = notifications;
        _publisher = publisher;
        _storage = storage;
        _segments = segments;
        _clock = clock;
    }

    private static readonly Expression<Func<Submission, SubmissionResponse>> ToResponse = x => new SubmissionResponse
    {
        Id = x.Id,
        PlanTaskId = x.PlanTaskId,
        AttemptNo = x.AttemptNo,
        MimeType = x.MimeType,
        SizeBytes = x.SizeBytes,
        DurationSeconds = x.DurationSeconds,
        StudentNote = x.StudentNote,
        SubmittedAt = x.SubmittedAt,
        IsLate = x.IsLate,
        StudentId = x.PlanTask.Plan.StudentId,
        StudentName = x.PlanTask.Plan.Student.FirstName + " " + x.PlanTask.Plan.Student.LastName,
        StudentImagePath = x.PlanTask.Plan.Student.ImagePath,
        TaskType = x.PlanTask.Type,
        TaskStatus = x.PlanTask.Status,
        SurahId = x.PlanTask.SurahId,
        SurahName = x.PlanTask.Surah.NameBosnian,
        AyahFrom = x.PlanTask.AyahFrom,
        AyahTo = x.PlanTask.AyahTo,
        DueDate = x.PlanTask.DueDate,
        Review = x.Review == null ? null : new ReviewResponse
        {
            Id = x.Review.Id,
            Grade = x.Review.Grade,
            Outcome = x.Review.Outcome,
            Comment = x.Review.Comment,
            ReviewedAt = x.Review.ReviewedAt,
            TeacherId = x.Review.TeacherId,
            TeacherName = x.Review.Teacher.FirstName + " " + x.Review.Teacher.LastName,
            TeacherImagePath = x.Review.Teacher.ImagePath,
            Mistakes = x.Review.Mistakes.OrderBy(m => m.Ayah.NumberInSurah).ThenBy(m => m.WordIndex).Select(m => new MistakeResponse
            {
                Id = m.Id,
                AyahId = m.AyahId,
                SurahId = m.Ayah.SurahId,
                AyahNumber = m.Ayah.NumberInSurah,
                WordIndex = m.WordIndex,
                MistakeTypeId = m.MistakeTypeId,
                MistakeTypeName = m.MistakeType.Name,
                ColorHex = m.MistakeType.ColorHex,
                AudioSecond = m.AudioSecond,
                Comment = m.Comment,
            }).ToList(),
        },
    };

    public async Task<PagedResult<SubmissionResponse>> GetPagedAsync(SubmissionSearchObject search, CancellationToken ct = default)
    {
        var query = VisibleSubmissions();
        if (search.PlanTaskId.HasValue)
            query = query.Where(x => x.PlanTaskId == search.PlanTaskId);
        if (search.StudentId.HasValue)
            query = query.Where(x => x.PlanTask.Plan.StudentId == search.StudentId);
        if (search.TaskType.HasValue)
            query = query.Where(x => x.PlanTask.Type == search.TaskType);
        // Od–do su datumi u vremenu akademije (oba uključena); u bazi je UTC.
        if (search.From is { } from)
        {
            var start = _clock.StartOfDayUtc(from);
            query = query.Where(x => x.SubmittedAt >= start);
        }
        if (search.To is { } to)
        {
            var end = _clock.StartOfDayUtc(to.AddDays(1));
            query = query.Where(x => x.SubmittedAt < end);
        }

        if (search.OnlyPending == true)
        {
            // Predaje na čekanju: neocijenjene, zadatak je u statusu Submitted; najstarije prve.
            query = query.Where(x => x.Review == null && x.PlanTask.Status == PlanTaskStatus.Submitted);
            return await query.OrderBy(x => x.SubmittedAt).ThenBy(x => x.Id).Select(ToResponse).ToPagedResultAsync(search, ct);
        }
        return await query.OrderByDescending(x => x.SubmittedAt).ThenByDescending(x => x.Id).Select(ToResponse).ToPagedResultAsync(search, ct);
    }

    public async Task<SubmissionResponse> GetByIdAsync(int id, CancellationToken ct = default) =>
        await VisibleSubmissions().Where(x => x.Id == id).Select(ToResponse).FirstOrDefaultAsync(ct)
        ?? throw new NotFoundException("Predaja ne postoji ili vam nije dostupna.");

    public async Task<SubmissionResponse> CreateAsync(SubmissionInsertRequest request, Stream audio, string contentType, long length,
        CancellationToken ct = default)
    {
        var studentId = _access.CurrentUserId;
        await _access.EnsureStudentEnrolledAsync(studentId, ct);

        if (length <= 0)
            throw new UserException("Snimak je prazan.");
        if (length > AudioFileValidator.MaxBytes)
            throw new UserException("Snimak može imati najviše 20 MB.");
        if (!AudioFileValidator.AllowedMimeTypes.Contains(contentType, StringComparer.OrdinalIgnoreCase))
            throw new UserException("Dozvoljeni su samo audio snimci u formatu AAC/M4A.");

        // Sadržaj se čita u memoriju (najviše 20 MB) da bi se provjerili prvi bajtovi prije snimanja na disk.
        using var buffer = new MemoryStream();
        await audio.CopyToAsync(buffer, ct);
        var extension = AudioFileValidator.DetectExtension(buffer.GetBuffer().AsSpan(0, (int)Math.Min(buffer.Length, 16)))
            ?? throw new UserException("Fajl nije ispravan AAC/M4A snimak.");

        var task = await _context.PlanTasks.Include(x => x.Plan).ThenInclude(x => x.Student).Include(x => x.Surah)
            .FirstOrDefaultAsync(x => x.Id == request.PlanTaskId, ct) ?? throw new NotFoundException("Zadatak ne postoji.");
        if (task.Plan.StudentId != studentId)
            throw new ForbiddenException();
        if (task.Plan.IsArchived)
            throw new UserException("Zadatak pripada arhiviranom planu.");
        if (task.Status == PlanTaskStatus.Submitted)
            throw new UserException("Predaja čeka pregled učitelja.");
        StatusTransitions.EnsureAllowed(task.Status, PlanTaskStatus.Submitted);

        buffer.Position = 0;
        var path = await _storage.SaveAsync(buffer, "audio", extension, ct);
        Submission submission;
        try
        {
            await using var transaction = await _context.Database.BeginTransactionAsync(ct);
            var attempt = await _context.Submissions.CountAsync(x => x.PlanTaskId == task.Id, ct) + 1;
            var now = DateTime.UtcNow;
            submission = new Submission
            {
                PlanTaskId = task.Id,
                AttemptNo = attempt,
                AudioPath = path,
                MimeType = contentType.ToLowerInvariant(),
                SizeBytes = length,
                DurationSeconds = request.DurationSeconds,
                StudentNote = request.StudentNote,
                SubmittedAt = now,
                // Rok je informativan: zakašnjela predaja je dozvoljena, ali se označava.
                IsLate = _clock.DateOf(now) > task.DueDate,
            };
            _context.Submissions.Add(submission);

            _statusChange.Record(AuditEntityType.Task, task.Id, task.Status, PlanTaskStatus.Submitted, $"Predaja, pokušaj {attempt}");
            task.Status = PlanTaskStatus.Submitted;
            await _context.SaveChangesAsync(ct);

            _notifications.Add(task.Plan.TeacherId, "Nova predaja",
                $"{task.Plan.Student.FirstName} {task.Plan.Student.LastName}: {SegmentValidator.Describe(task.Surah.NameBosnian, task.AyahFrom, task.AyahTo)} (pokušaj {attempt})",
                NotificationType.Submission, AuditEntityType.Submission, submission.Id);
            await _context.SaveChangesAsync(ct);
            await transaction.CommitAsync(ct);
        }
        catch
        {
            // Ako zapis u bazu ne uspije, fajl se briše da ne ostane „siroče“ na disku.
            _storage.Delete(path);
            throw;
        }
        return await GetByIdAsync(submission.Id, ct);
    }

    public async Task<(Stream Stream, string MimeType)> OpenAudioAsync(int id, CancellationToken ct = default)
    {
        var submission = await VisibleSubmissions().Where(x => x.Id == id)
            .Select(x => new { x.AudioPath, x.MimeType }).FirstOrDefaultAsync(ct)
            ?? throw new NotFoundException("Predaja ne postoji ili vam nije dostupna.");
        return (_storage.OpenRead(submission.AudioPath), submission.MimeType);
    }

    public async Task<SubmissionResponse> ReviewAsync(int id, ReviewInsertRequest request, CancellationToken ct = default)
    {
        if (request.Outcome == ReviewOutcome.Returned && string.IsNullOrWhiteSpace(request.Comment))
            throw new UserException("Kod vraćanja na ponavljanje komentar učeniku je obavezan.");
        if (request.Outcome == ReviewOutcome.Approved && request.Grade < Sm2.PassingGrade)
            throw new UserException($"Zadatak se može odobriti uz ocjenu {Sm2.PassingGrade} ili više. Uz ocjenu {request.Grade} vratite ga na ponavljanje.");

        await using var transaction = await _context.Database.BeginTransactionAsync(IsolationLevel.Serializable, ct);
        var submission = await _context.Submissions
            .Include(x => x.Review)
            .Include(x => x.PlanTask).ThenInclude(x => x.Plan).ThenInclude(x => x.Student)
            .Include(x => x.PlanTask).ThenInclude(x => x.Surah)
            .FirstOrDefaultAsync(x => x.Id == id, ct) ?? throw new NotFoundException("Predaja ne postoji.");
        var task = submission.PlanTask;
        await _access.EnsureTeacherOfStudentAsync(task.Plan.StudentId, ct);

        if (submission.Review is not null)
            throw new UserException($"Predaja je već ocijenjena {submission.Review.ReviewedAt:dd.MM.yyyy.}");
        if (task.Status != PlanTaskStatus.Submitted)
            throw new UserException("Ocjenjuje se samo predaja koja čeka pregled.");
        var latestAttempt = await _context.Submissions.Where(x => x.PlanTaskId == task.Id).MaxAsync(x => x.AttemptNo, ct);
        if (submission.AttemptNo != latestAttempt)
            throw new UserException("Ocjenjuje se samo posljednji pokušaj.");

        await ValidateMistakesAsync(request.Mistakes, task, submission.DurationSeconds, ct);

        var review = new Review
        {
            SubmissionId = submission.Id,
            TeacherId = _access.CurrentUserId,
            Grade = request.Grade,
            Outcome = request.Outcome!.Value,
            Comment = request.Comment,
            ReviewedAt = DateTime.UtcNow,
            Mistakes = request.Mistakes.Select(m => new SubmissionMistake
            {
                AyahId = m.AyahId,
                WordIndex = m.WordIndex,
                MistakeTypeId = m.MistakeTypeId,
                AudioSecond = m.AudioSecond,
                Comment = m.Comment,
            }).ToList(),
        };
        _context.Reviews.Add(review);

        var newStatus = request.Outcome == ReviewOutcome.Approved ? PlanTaskStatus.Completed : PlanTaskStatus.Returned;
        _statusChange.Record(AuditEntityType.Task, task.Id, task.Status, newStatus, $"Ocjena {request.Grade}/5");
        task.Status = newStatus;
        if (newStatus == PlanTaskStatus.Completed)
        {
            task.CompletedAt = DateTime.UtcNow;
            await _segments.ApplyApprovedTaskAsync(task, task.Plan.StudentId, request.Grade, ct);
        }
        else
        {
            await _segments.ApplyReturnedTaskAsync(task, task.Plan.StudentId, request.Grade, ct);
        }

        var segment = SegmentValidator.Describe(task.Surah.NameBosnian, task.AyahFrom, task.AyahTo);
        var approved = newStatus == PlanTaskStatus.Completed;
        _notifications.Add(task.Plan.StudentId, approved ? "Zadatak je odobren" : "Vraćeno na ponavljanje",
            $"{segment}: ocjena {request.Grade}/5, grešaka: {request.Mistakes.Count}.", NotificationType.Submission, AuditEntityType.Submission, submission.Id);

        await _context.SaveChangesAsync(ct);
        await transaction.CommitAsync(ct);

        await _publisher.PublishAsync(new SubmissionReviewed
        {
            Email = task.Plan.Student.Email,
            StudentName = $"{task.Plan.Student.FirstName} {task.Plan.Student.LastName}",
            Segment = segment,
            Approved = approved,
            Grade = request.Grade,
            Comment = request.Comment,
            MistakeCount = request.Mistakes.Count,
        }, ct);
        return await GetByIdAsync(id, ct);
    }

    /// <summary>Svaka greška mora biti na ajetu iz raspona zadatka, na postojećoj riječi i unutar trajanja snimka.</summary>
    private async Task ValidateMistakesAsync(List<MistakeRequest> mistakes, PlanTask task, int durationSeconds, CancellationToken ct)
    {
        if (mistakes.Count == 0)
            return;
        var ayahIds = mistakes.Select(m => m.AyahId).Distinct().ToList();
        var ayahs = await _context.Ayahs.AsNoTracking().Where(a => ayahIds.Contains(a.Id)).ToDictionaryAsync(a => a.Id, ct);
        var typeIds = mistakes.Select(m => m.MistakeTypeId).Distinct().ToList();
        var existingTypes = await _context.MistakeTypes.CountAsync(t => typeIds.Contains(t.Id), ct);
        if (existingTypes != typeIds.Count)
            throw new UserException("Odabrani tip greške ne postoji.");

        foreach (var m in mistakes)
        {
            if (!ayahs.TryGetValue(m.AyahId, out var ayah) || ayah.SurahId != task.SurahId ||
                ayah.NumberInSurah < task.AyahFrom || ayah.NumberInSurah > task.AyahTo)
                throw new UserException("Greška mora biti označena na ajetu iz raspona zadatka.");
            if (m.WordIndex >= AyahWords.Split(ayah.ArabicText).Count)
                throw new UserException($"Ajet {ayah.NumberInSurah} nema riječ sa rednim brojem {m.WordIndex + 1}.");
            if (m.AudioSecond > durationSeconds)
                throw new UserException("Vrijeme greške je izvan trajanja snimka.");
        }
        if (mistakes.GroupBy(m => (m.AyahId, m.WordIndex, m.MistakeTypeId)).Any(g => g.Count() > 1))
            throw new UserException("Ista greška je na istoj riječi označena više puta.");
    }

    /// <summary>Učenik vidi svoje predaje, učitelj predaje svojih trenutnih učenika, administrator sve.</summary>
    private IQueryable<Submission> VisibleSubmissions()
    {
        var query = _context.Submissions.AsNoTracking();
        if (_access.IsAdmin)
            return query;
        var userId = _access.CurrentUserId;
        if (_access.IsStudent)
            return query.Where(x => x.PlanTask.Plan.StudentId == userId);
        return query.Where(x => _context.EnrollmentRequests.Any(e =>
            e.StudentId == x.PlanTask.Plan.StudentId && e.AssignedTeacherId == userId && e.Status == EnrollmentStatus.Confirmed));
    }
}
