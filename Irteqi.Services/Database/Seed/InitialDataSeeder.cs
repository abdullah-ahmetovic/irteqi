using Irteqi.Model;
using Irteqi.Model.Enums;
using Irteqi.Services.Recommender;
using Irteqi.Services.Storage;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;

namespace Irteqi.Services.Database.Seed;

/// <summary>
/// Testni podaci za pregled i odbranu (upisuju se samo u praznu bazu):
/// administrator, 3 učitelja i 18 učenika sa slikama; upisi: 12 odobrenih, 3 na čekanju, 1 odbijen i 1 završen;
/// planovi sa zadacima u svim statusima, predaje sa kratkim snimcima, ocjene i greške po riječima,
/// naučeni segmenti sa različitim stanjem ponavljanja, termini u svim statusima, notifikacije i 6 obavijesti.
/// Testni nalozi (lozinka „test“): desktop (administrator), ucitelj (učitelj), mobile (učenik).
/// </summary>
public class InitialDataSeeder
{
    public const string TestPassword = "test";

    private const int InactiveStudentIndex = 4;
    private readonly IrteqiDbContext _db;
    private readonly IPasswordHasher<User> _hasher;
    private readonly IFileStorage _storage;
    private readonly AcademyClock _clock;
    private readonly Random _random = new(220284);
    private readonly DateTime _now = DateTime.UtcNow;
    private readonly string _assets = Path.Combine(AppContext.BaseDirectory, "Database", "Seed", "Assets");

    private readonly Dictionary<string, Role> _roles = new();
    private readonly List<SeedAudio> _audio = new();
    private Dictionary<int, Surah> _surahs = new();

    public InitialDataSeeder(IrteqiDbContext db, IPasswordHasher<User> hasher, IFileStorage storage, AcademyClock clock)
    {
        _db = db;
        _hasher = hasher;
        _storage = storage;
        _clock = clock;
    }

    public async Task SeedAsync(CancellationToken ct = default)
    {
        if (await _db.Users.AnyAsync(ct))
            return;

        foreach (var role in await _db.Roles.ToListAsync(ct))
            _roles[role.Name] = role;
        _surahs = await _db.Surahs.AsNoTracking().ToDictionaryAsync(s => s.Id, ct);
        foreach (var file in Directory.GetFiles(Path.Combine(_assets, "audio"), "*.m4a").Order())
            _audio.Add(await LoadAudioAsync(file, ct));

        await using var transaction = await _db.Database.BeginTransactionAsync(ct);

        // --- korisnici
        var admin = await CreateUserAsync("desktop", "Amra", "Hadžić", "admin@irteqi.ba", Roles.Admin, 1, ct);
        var teachers = new[]
        {
            await CreateTeacherAsync("ucitelj", "Haris", "Mehmedović", "Hafiz, vodi hifz-grupu za djecu i omladinu.", "Idžaza u hifzu, Gazi Husrev-begova medresa", 10, 1, ct),
            await CreateTeacherAsync("selma.begic", "Selma", "Begić", "Hafiza, predaje tedžvid djevojčicama.", "Idžaza u hifzu, Fakultet islamskih nauka", 8, 2, ct),
            await CreateTeacherAsync("tarik.hodzic", "Tarik", "Hodžić", "Imam i hafiz, radi sa odraslim polaznicima.", "Medresa Osman ef. Redžović", 3, 4, ct),
        };
        var studentData = new (string User, string First, string Last, int City, int Level, StudyGoal Goal, int Teacher)[]
        {
            ("mobile", "Emir", "Kovačević", 1, 2, StudyGoal.JuzAmma, 0),
            ("lejla.mujic", "Lejla", "Mujić", 1, 2, StudyGoal.JuzAmma, 0),
            ("amar.delic", "Amar", "Delić", 1, 1, StudyGoal.SelectedSurahs, 0),
            ("ajla.husic", "Ajla", "Husić", 6, 3, StudyGoal.WholeQuran, 0),
            ("kerim.osmanovic", "Kerim", "Osmanović", 1, 2, StudyGoal.JuzAmma, 0),
            ("merjem.zukic", "Merjem", "Zukić", 2, 2, StudyGoal.JuzAmma, 1),
            ("nejra.imamovic", "Nejra", "Imamović", 2, 1, StudyGoal.SelectedSurahs, 1),
            ("amina.softic", "Amina", "Softić", 4, 3, StudyGoal.WholeQuran, 1),
            ("hana.begovic", "Hana", "Begović", 2, 2, StudyGoal.JuzAmma, 1),
            ("bilal.hasic", "Bilal", "Hasić", 3, 3, StudyGoal.WholeQuran, 2),
            ("hamza.cosic", "Hamza", "Ćosić", 4, 4, StudyGoal.WholeQuran, 2),
            ("faris.smajic", "Faris", "Smajić", 5, 2, StudyGoal.JuzAmma, 2),
        };
        var enrolled = new List<(User Student, User Teacher)>();
        foreach (var s in studentData)
        {
            var student = await CreateStudentAsync(s.User, s.First, s.Last, s.City, s.Level, s.Goal, ct);
            enrolled.Add((student, teachers[s.Teacher]));
        }
        var pending = new[]
        {
            await CreateStudentAsync("adnan.karic", "Adnan", "Karić", 1, 1, StudyGoal.JuzAmma, ct),
            await CreateStudentAsync("dalila.sehic", "Dalila", "Šehić", 7, 2, StudyGoal.SelectedSurahs, ct),
            await CreateStudentAsync("ismail.music", "Ismail", "Mušić", 10, 1, StudyGoal.JuzAmma, ct),
        };
        var rejected = await CreateStudentAsync("sara.alic", "Sara", "Alić", 13, 1, StudyGoal.JuzAmma, ct);
        // Bivša učenica (završeno članstvo, deaktiviran nalog) i blokiran korisnik bez zahtjeva za upis.
        var former = await CreateStudentAsync("belma.lukic", "Belma", "Lukić", 1, 2, StudyGoal.JuzAmma, ct);
        former.IsActive = false;
        var blocked = await CreateStudentAsync("mirza.spahic", "Mirza", "Spahić", 2, 1, StudyGoal.JuzAmma, ct);
        blocked.IsBlocked = true;
        await _db.SaveChangesAsync(ct);

        // --- upisi, naučeno, planovi, zadaci, predaje
        for (var i = 0; i < enrolled.Count; i++)
        {
            var (student, teacher) = enrolled[i];
            var decidedAt = _now.AddDays(-(35 + i * 25));
            var prior = PriorSegmentsFor(i);
            var enrollment = NewRequest(student, EnrollmentStatus.Confirmed, decidedAt.AddDays(-2), admin, decidedAt, teacher);
            enrollment.Note = i % 3 == 0 ? "Želim naučiti Amme džuz do ljeta." : null;
            enrollment.PriorSegments = prior.Select(p => new EnrollmentPriorSegment { SurahId = p.Surah, AyahFrom = p.From, AyahTo = p.To }).ToList();
            _db.EnrollmentRequests.Add(enrollment);
            await _db.SaveChangesAsync(ct);
            Log(AuditEntityType.Enrollment, enrollment.Id, EnrollmentStatus.Pending, EnrollmentStatus.Confirmed, admin.Id, decidedAt,
                $"Dodijeljen učitelj: {teacher.FirstName} {teacher.LastName}");

            var segments = prior.Select((p, k) => new MemorizedSegment
            {
                StudentId = student.Id, SurahId = p.Surah, AyahFrom = p.From, AyahTo = p.To, Source = SegmentSource.SelfReported,
                MemorizedAt = enrollment.CreatedAt, EaseFactor = 2.5m, IntervalDays = 1,
            }).ToList();
            // Različito stanje ponavljanja: dio nikad ponavljan (cold start), dio davno, dio nedavno.
            for (var k = 0; k < segments.Count; k++)
            {
                if (k % 3 == 1) { segments[k].IntervalDays = 3; segments[k].EaseFactor = 2.36m; segments[k].LastRevisedAt = _now.AddDays(-(9 + i)); }
                if (k % 3 == 2) { segments[k].IntervalDays = 7; segments[k].EaseFactor = 2.6m; segments[k].LastRevisedAt = _now.AddDays(-2); }
                if (segments[k].LastRevisedAt is { } last) segments[k].NextDueDate = _clock.DateOf(last).AddDays(segments[k].IntervalDays);
            }
            _db.MemorizedSegments.AddRange(segments);
            await _db.SaveChangesAsync(ct);

            await SeedPlanAsync(student, teacher, segments, i, ct);
        }

        foreach (var (student, k) in pending.Select((s, k) => (s, k)))
        {
            var request = NewRequest(student, EnrollmentStatus.Pending, _now.AddDays(-(k + 1)));
            request.Note = k == 0 ? "Znam nekoliko kratkih sura i želim nastaviti redovno." : null;
            if (k != 1)
                request.PriorSegments = [new EnrollmentPriorSegment { SurahId = 114, AyahFrom = 1, AyahTo = 6 }, new EnrollmentPriorSegment { SurahId = 112, AyahFrom = 1, AyahTo = 4 }];
            _db.EnrollmentRequests.Add(request);
        }
        var rejectedRequest = NewRequest(rejected, EnrollmentStatus.Rejected, _now.AddDays(-12), admin, _now.AddDays(-10));
        rejectedRequest.RejectionReason = "Grupa za početnike je trenutno popunjena; prijavite se ponovo u martu.";
        _db.EnrollmentRequests.Add(rejectedRequest);
        await _db.SaveChangesAsync(ct);
        Log(AuditEntityType.Enrollment, rejectedRequest.Id, EnrollmentStatus.Pending, EnrollmentStatus.Rejected, admin.Id,
            rejectedRequest.DecidedAt!.Value, rejectedRequest.RejectionReason);

        var formerRequest = NewRequest(former, EnrollmentStatus.Completed, _now.AddDays(-302), admin, _now.AddDays(-300), teachers[0]);
        _db.EnrollmentRequests.Add(formerRequest);
        await _db.SaveChangesAsync(ct);
        Log(AuditEntityType.Enrollment, formerRequest.Id, EnrollmentStatus.Pending, EnrollmentStatus.Confirmed, admin.Id,
            formerRequest.DecidedAt!.Value, $"Dodijeljen učitelj: {teachers[0].FirstName} {teachers[0].LastName}");
        Log(AuditEntityType.Enrollment, formerRequest.Id, EnrollmentStatus.Confirmed, EnrollmentStatus.Completed, admin.Id,
            _now.AddDays(-60), "Učenica se preselila u drugi grad.");

        await SeedAppointmentsAsync(enrolled, ct);
        await SeedNewsAndNotificationsAsync(admin, teachers[0], enrolled[0].Student, pending, rejected, ct);

        await _db.SaveChangesAsync(ct);
        await transaction.CommitAsync(ct);
    }

    /// <summary>Zahtjev za upis sa podacima iz upitnika (za testne učenike isti kao u profilu).</summary>
    private static EnrollmentRequest NewRequest(User student, EnrollmentStatus status, DateTime createdAt, User? decidedBy = null,
        DateTime? decidedAt = null, User? teacher = null) => new()
    {
        StudentId = student.Id, Status = status, CreatedAt = createdAt, DecidedById = decidedBy?.Id, DecidedAt = decidedAt, AssignedTeacherId = teacher?.Id,
        CityId = student.CityId, DateOfBirth = student.StudentProfile!.DateOfBirth, LevelId = student.StudentProfile.LevelId,
        Goal = student.StudentProfile.Goal, GoalNote = student.StudentProfile.GoalNote, DailyMinutes = student.StudentProfile.DailyMinutes,
    };

    /// <summary>Plan sa zadacima u svim statusima: odobreni (sa predajama i ocjenama), vraćen, predan (čeka pregled), na čekanju i otkazan.</summary>
    private async Task SeedPlanAsync(User student, User teacher, List<MemorizedSegment> segments, int index, CancellationToken ct)
    {
        if (index % 4 == 0)
        {
            _db.Plans.Add(new Plan
            {
                StudentId = student.Id, TeacherId = teacher.Id, Title = "Prvi plan (završen)", IsArchived = true,
                StartDate = Today.AddDays(-90), EndDate = Today.AddDays(-45), CreatedAt = _now.AddDays(-90),
            });
        }
        var plan = new Plan
        {
            StudentId = student.Id, TeacherId = teacher.Id, Title = index % 2 == 0 ? "Amme džuz — zimski plan" : "Plan ponavljanja i novog gradiva",
            StartDate = Today.AddDays(-30), EndDate = Today.AddDays(45), CreatedAt = _now.AddDays(-30),
            Note = "Svaki dan 20 minuta ponavljanja prije novog gradiva.",
        };
        _db.Plans.Add(plan);
        await _db.SaveChangesAsync(ct);

        // Novo gradivo: sure koje učenik još nije prijavio kao naučene (od kraja Kur'ana prema početku).
        var known = segments.Select(s => s.SurahId).ToHashSet();
        var nextSurahs = Enumerable.Range(78, 37).Reverse().Where(s => !known.Contains(s)).Take(5).ToList();
        var today = Today;

        // 1–2) odobreno novo gradivo, jednom iz prvog, jednom iz drugog pokušaja
        await CompletedTaskAsync(plan, teacher, TaskType.NewMaterial, nextSurahs[0], 1, Math.Min(_surahs[nextSurahs[0]].AyahCount, 8), null, today.AddDays(-20), [3 + index % 3], ct);
        await CompletedTaskAsync(plan, teacher, TaskType.NewMaterial, nextSurahs[1], 1, Math.Min(_surahs[nextSurahs[1]].AyahCount, 6), null, today.AddDays(-12), [2, 4 + index % 2], ct);
        // 3) odobreno ponavljanje ranije naučenog segmenta (sa greškama → ostaje u preporukama)
        var revised = segments[0];
        await CompletedTaskAsync(plan, teacher, TaskType.Revision, revised.SurahId, revised.AyahFrom, revised.AyahTo, revised, today.AddDays(-6), [3 + index % 3], ct);
        // Jedan učenik zadnjih dana nije ništa predao (filter „Neaktivni duže od 7 dana“).
        if (index != InactiveStudentIndex)
        {
            // 4) vraćeno na ponavljanje; kod nekih učenika predaja je stigla nakon roka (oznaka „kasni“)
            await ReturnedTaskAsync(plan, teacher, nextSurahs[2], index % 3 == 1 ? today.AddDays(-6) : today.AddDays(-3), ct);
            // 5) predano, čeka pregled učitelja
            await SubmittedTaskAsync(plan, nextSurahs[3], index % 4 == 1 ? today.AddDays(-4) : today.AddDays(2), ct);
        }
        // 6) na čekanju (kod nekih učenika rok je već prošao)
        var overdue = index % 3 == 0;
        _db.PlanTasks.Add(NewTask(plan, TaskType.NewMaterial, nextSurahs[4], 1, Math.Min(_surahs[nextSurahs[4]].AyahCount, 5),
            overdue ? today.AddDays(-2) : today.AddDays(5), PlanTaskStatus.Pending, overdue ? 7 : 1));
        // 7) otkazano
        var cancelled = NewTask(plan, TaskType.Revision, segments[^1].SurahId, segments[^1].AyahFrom, segments[^1].AyahTo, today.AddDays(-8), PlanTaskStatus.Cancelled, 15);
        cancelled.CancelReason = "Zamijenjeno ponavljanjem na terminu preslušavanja.";
        _db.PlanTasks.Add(cancelled);
        await _db.SaveChangesAsync(ct);
        Log(AuditEntityType.Task, cancelled.Id, PlanTaskStatus.Pending, PlanTaskStatus.Cancelled, teacher.Id, _now.AddDays(-9), cancelled.CancelReason);
    }

    /// <summary>Zadatak sa jednom ili više predaja; svaka osim zadnje je vraćena, zadnja odobrena (ocjene iz liste).</summary>
    private async Task CompletedTaskAsync(Plan plan, User teacher, TaskType type, int surahId, int from, int to, MemorizedSegment? segment,
        DateOnly due, int[] grades, CancellationToken ct)
    {
        // Zadatak je zadan pet dana prije roka; učenik ga predaje jedan do tri dana kasnije.
        var createdDaysAgo = Today.DayNumber - due.DayNumber + 5;
        var task = NewTask(plan, type, surahId, from, to, due, PlanTaskStatus.Completed, createdDaysAgo);
        _db.PlanTasks.Add(task);
        await _db.SaveChangesAsync(ct);

        var daysAgo = createdDaysAgo - _random.Next(1, 4);
        for (var attempt = 1; attempt <= grades.Length; attempt++)
        {
            var last = attempt == grades.Length;
            var submittedAt = At(daysAgo, _random.Next(16, 21));
            var submission = await SubmissionAsync(task, attempt, submittedAt, ct);
            var reviewedAt = At(daysAgo - 1, _random.Next(9, 14));
            await ReviewAsync(submission, task, teacher, grades[attempt - 1], last ? ReviewOutcome.Approved : ReviewOutcome.Returned, reviewedAt, ct);
            Log(AuditEntityType.Task, task.Id, attempt == 1 ? PlanTaskStatus.Pending : PlanTaskStatus.Returned, PlanTaskStatus.Submitted, plan.StudentId, submittedAt, $"Predaja, pokušaj {attempt}");
            Log(AuditEntityType.Task, task.Id, PlanTaskStatus.Submitted, last ? PlanTaskStatus.Completed : PlanTaskStatus.Returned, teacher.Id, reviewedAt, $"Ocjena {grades[attempt - 1]}/5");
            daysAgo -= 2;
            task.CompletedAt = reviewedAt;
        }

        if (type == TaskType.NewMaterial)
        {
            _db.MemorizedSegments.Add(new MemorizedSegment
            {
                StudentId = plan.StudentId, SurahId = surahId, AyahFrom = from, AyahTo = to, Source = SegmentSource.Task,
                MemorizedAt = task.CompletedAt!.Value, EaseFactor = 2.5m, IntervalDays = 1, LastRevisedAt = task.CompletedAt,
                NextDueDate = _clock.DateOf(task.CompletedAt.Value).AddDays(1),
            });
        }
        else if (segment is not null)
        {
            Sm2.ApplyReview(segment, grades[^1], task.CompletedAt!.Value, _clock.DateOf(task.CompletedAt.Value));
        }
        await _db.SaveChangesAsync(ct);
    }

    private async Task ReturnedTaskAsync(Plan plan, User teacher, int surahId, DateOnly due, CancellationToken ct)
    {
        var task = NewTask(plan, TaskType.NewMaterial, surahId, 1, Math.Min(_surahs[surahId].AyahCount, 7), due, PlanTaskStatus.Returned, 10);
        _db.PlanTasks.Add(task);
        await _db.SaveChangesAsync(ct);
        var daysAgo = _random.Next(3, 6);
        var submittedAt = At(daysAgo, _random.Next(16, 21));
        var reviewedAt = At(daysAgo - 1, _random.Next(9, 14));
        var submission = await SubmissionAsync(task, 1, submittedAt, ct);
        await ReviewAsync(submission, task, teacher, 2, ReviewOutcome.Returned, reviewedAt, ct);
        Log(AuditEntityType.Task, task.Id, PlanTaskStatus.Pending, PlanTaskStatus.Submitted, plan.StudentId, submittedAt, "Predaja, pokušaj 1");
        Log(AuditEntityType.Task, task.Id, PlanTaskStatus.Submitted, PlanTaskStatus.Returned, teacher.Id, reviewedAt, "Ocjena 2/5");
    }

    private async Task SubmittedTaskAsync(Plan plan, int surahId, DateOnly due, CancellationToken ct)
    {
        var task = NewTask(plan, TaskType.NewMaterial, surahId, 1, Math.Min(_surahs[surahId].AyahCount, 6), due, PlanTaskStatus.Submitted, 8);
        _db.PlanTasks.Add(task);
        await _db.SaveChangesAsync(ct);
        var submittedAt = At(_random.Next(0, 3), _random.Next(16, 21));
        await SubmissionAsync(task, 1, submittedAt, ct);
        Log(AuditEntityType.Task, task.Id, PlanTaskStatus.Pending, PlanTaskStatus.Submitted, plan.StudentId, submittedAt, "Predaja, pokušaj 1");
    }

    private DateOnly Today => _clock.DateOf(_now);

    /// <summary>Trenutak prije zadanog broja dana, u zadani sat po vremenu akademije (nikad u budućnosti).</summary>
    private DateTime At(int daysAgo, int hour)
    {
        var time = _clock.ToUtc(Today.AddDays(-daysAgo), new TimeOnly(hour, _random.Next(0, 60)));
        return time < _now ? time : _now.AddMinutes(-_random.Next(30, 90));
    }

    private PlanTask NewTask(Plan plan, TaskType type, int surahId, int from, int to, DateOnly due, PlanTaskStatus status, int createdDaysAgo) => new()
    {
        PlanId = plan.Id, Type = type, SurahId = surahId, AyahFrom = from, AyahTo = to, DueDate = due, Status = status,
        CreatedAt = At(createdDaysAgo, 9),
        Instructions = type == TaskType.Revision ? "Ponovi naglas tri puta prije snimanja." : "Pazi na medd i gunne.",
    };

    private async Task<Submission> SubmissionAsync(PlanTask task, int attempt, DateTime submittedAt, CancellationToken ct)
    {
        // Učenje te sure ako postoji, inače testni ton (isti zadatak uvijek dobija isti).
        var tones = _audio.Where(a => a.SurahId is null).ToList();
        var audio = _audio.FirstOrDefault(a => a.SurahId == task.SurahId) ?? tones[(task.SurahId + attempt) % tones.Count];
        var submission = new Submission
        {
            PlanTaskId = task.Id, AttemptNo = attempt, AudioPath = audio.Path, MimeType = "audio/mp4",
            SizeBytes = audio.SizeBytes, DurationSeconds = audio.Seconds, SubmittedAt = submittedAt,
            IsLate = _clock.DateOf(submittedAt) > task.DueDate,
            StudentNote = attempt > 1 ? "Ponovio sam dijelove na koje ste ukazali." : null,
        };
        _db.Submissions.Add(submission);
        await _db.SaveChangesAsync(ct);
        return submission;
    }

    private async Task ReviewAsync(Submission submission, PlanTask task, User teacher, int grade, ReviewOutcome outcome, DateTime at, CancellationToken ct)
    {
        var ayahs = await _db.Ayahs.AsNoTracking()
            .Where(a => a.SurahId == task.SurahId && a.NumberInSurah >= task.AyahFrom && a.NumberInSurah <= task.AyahTo)
            .ToListAsync(ct);
        var mistakeCount = Math.Max(0, 5 - grade) + (outcome == ReviewOutcome.Returned ? 1 : 0);
        var used = new HashSet<(int, int)>();
        var mistakes = new List<SubmissionMistake>();
        for (var m = 0; m < mistakeCount; m++)
        {
            var ayah = ayahs[_random.Next(ayahs.Count)];
            var word = _random.Next(AyahWords.Split(ayah.ArabicText).Count);
            if (!used.Add((ayah.Id, word)))
                continue;
            mistakes.Add(new SubmissionMistake
            {
                AyahId = ayah.Id, WordIndex = word, MistakeTypeId = 1 + _random.Next(6),
                AudioSecond = Math.Min(submission.DurationSeconds - 1, 2 + m * 3),
                Comment = m == 0 ? "Obrati pažnju na ovu riječ." : null,
            });
        }
        _db.Reviews.Add(new Review
        {
            SubmissionId = submission.Id, TeacherId = teacher.Id, Grade = (byte)grade, Outcome = outcome, ReviewedAt = at, Mistakes = mistakes,
            Comment = outcome == ReviewOutcome.Returned ? "Ponovi gradivo; pazi na označene riječi." : grade >= 4 ? "Odlično, nastavi tako." : "Prihvaćeno, ali treba više ponavljanja.",
        });
        await _db.SaveChangesAsync(ct);
    }

    /// <summary>Termini u svim statusima: prošli (održani, otkazani, odbijeni) i budući (na čekanju, potvrđeni), po rasporedu akademije.</summary>
    private async Task SeedAppointmentsAsync(List<(User Student, User Teacher)> enrolled, CancellationToken ct)
    {
        var slots = await _db.ScheduleSlots.AsNoTracking().ToListAsync(ct);
        var minutesByType = await _db.AppointmentTypes.ToDictionaryAsync(t => t.Id, t => t.DefaultMinutes, ct);

        // Za svaki dan od −28 do +14 dana koji ima blok u rasporedu, nekoliko termina.
        var counter = 0;
        for (var day = Today.AddDays(-28); day <= Today.AddDays(14); day = day.AddDays(1))
        {
            foreach (var block in slots.Where(s => s.DayOfWeek == day.DayOfWeek))
            {
                // Za današnji dan više termina, da početni ekran učitelja ima šta prikazati.
                for (var n = 0; n < (day == Today ? 8 : 2); n++)
                {
                    var (student, teacher) = enrolled[(counter * 5 + n) % enrolled.Count];
                    var startLocal = block.StartTime.AddMinutes(block.SlotMinutes * ((counter + n * 2) % 4));
                    var start = _clock.ToUtc(day, startLocal);
                    // Vrsta termina koja traži više vremena (ispit) traje duže od jednog slota.
                    var typeId = counter % 6 == 0 ? 2 : 1;
                    var end = start.AddMinutes(Math.Max(block.SlotMinutes, minutesByType[typeId]));
                    if (_db.Appointments.Local.Any(a => (a.TeacherId == teacher.Id || a.StudentId == student.Id) && a.StartAt < end && start < a.EndAt))
                        continue;
                    var future = start > _now;
                    var isTestStudent = student.Id == enrolled[0].Student.Id;
                    var status = future
                        // Zahtjev na čekanju ne smije isteći čim se aplikacija pokrene, pa su najbliži termini potvrđeni.
                        ? (isTestStudent || counter % 2 == 0 || start < _now.AddHours(2) ? AppointmentStatus.Confirmed : AppointmentStatus.Pending)
                        : (counter % 5) switch { 0 => AppointmentStatus.Cancelled, 1 => AppointmentStatus.Rejected, _ => AppointmentStatus.Completed };
                    // Učenik smije imati najviše 2 aktivna buduća termina; testni učenik ima jedan, da može odmah zakazati novi.
                    var maxActive = isTestStudent ? 1 : AppointmentService.MaxActivePerStudent;
                    if (future && _db.Appointments.Local.Count(a => a.StudentId == student.Id && a.StartAt > _now &&
                            (a.Status == AppointmentStatus.Pending || a.Status == AppointmentStatus.Confirmed)) >= maxActive)
                        continue;
                    // Zakazano 5 dana ranije, ali nikad u budućnosti (termini za sljedeće sedmice).
                    var created = new[] { start.AddDays(-5), _now.AddDays(-1) }.Min();
                    _db.Appointments.Add(new Appointment
                    {
                        StudentId = student.Id, TeacherId = teacher.Id, AppointmentTypeId = typeId, ScheduleSlotId = block.Id,
                        StartAt = start, EndAt = end, Status = status, CreatedAt = created,
                        StudentNote = "Preslušavanje naučenog gradiva.",
                        TeacherNote = status == AppointmentStatus.Completed ? "Preslušano, uredno." : null,
                        CancelReason = status switch
                        {
                            AppointmentStatus.Cancelled => "Učenik je bolestan.",
                            AppointmentStatus.Rejected => "U to vrijeme je ispit drugog učenika.",
                            _ => null,
                        },
                    });
                }
                counter++;
            }
        }
        await _db.SaveChangesAsync(ct);
        foreach (var a in _db.Appointments.Local.Where(a => a.Status != AppointmentStatus.Pending))
        {
            var actor = a.Status == AppointmentStatus.Cancelled ? a.StudentId : a.TeacherId;
            if (a.Status == AppointmentStatus.Completed)
                Log(AuditEntityType.Appointment, a.Id, AppointmentStatus.Pending, AppointmentStatus.Confirmed, a.TeacherId, a.CreatedAt.AddHours(5), "Učitelj je potvrdio termin.");
            Log(AuditEntityType.Appointment, a.Id, a.Status == AppointmentStatus.Completed ? AppointmentStatus.Confirmed : AppointmentStatus.Pending,
                a.Status, actor, a.Status == AppointmentStatus.Completed ? a.EndAt : a.CreatedAt.AddHours(6), a.CancelReason ??
                    (a.Status == AppointmentStatus.Completed ? a.TeacherNote : "Učitelj je potvrdio termin."));
        }
    }

    private async Task SeedNewsAndNotificationsAsync(User admin, User teacher, User student, User[] pending, User rejected, CancellationToken ct)
    {
        var newsData = new (string Key, string Title, string Content, int DaysAgo, bool Published)[]
        {
            ("upis", "Upis u novu hifz-grupu", "Otvoren je upis u novu grupu za početnike. Zahtjev za upis se šalje kroz mobilnu aplikaciju, a o odluci ćete biti obaviješteni porukom i e-mailom.", 40, true),
            ("takmicenje", "Takmičenje u hifzu", "U martu se održava takmičenje u hifzu za tri kategorije: Amme džuz, pet džuzeva i cijeli Kur'an. Prijave primaju učitelji do kraja februara.", 25, true),
            ("subota", "Novi termini subotom", "Od ove sedmice preslušavanja su moguća i subotom od 10 do 12 sati. Termin zakažite u aplikaciji najmanje dva sata unaprijed.", 14, true),
            ("hatma", "Hatma naših hafiza", "Pozivamo roditelje i učenike na svečanu hatmu dvoje naših hafiza, u petak poslije džume-namaza.", 6, true),
            ("ramazan", "Ramazanski program preslušavanja", "Tokom ramazana preslušavanja se održavaju svaki dan poslije ikindije. Raspored će biti objavljen sedmicu prije ramazana.", 1, true),
            ("praznici", "Raspored tokom praznika", "Tokom praznika nema preslušavanja. Zakazani termini se pomjeraju na prvu narednu sedmicu.", 10, false),
        };
        var news = new Dictionary<string, News>();
        foreach (var n in newsData)
        {
            news[n.Key] = new News
            {
                Title = n.Title, Content = n.Content, IsPublished = n.Published, PublishedAt = _now.AddDays(-n.DaysAgo), AuthorId = admin.Id,
                ImagePath = await CopyAssetAsync(Path.Combine(_assets, "news", $"{n.Key}.png"), "news", ct),
            };
        }
        _db.News.AddRange(news.Values);
        await _db.SaveChangesAsync(ct);

        // Svaka notifikacija vodi na stvarni zapis na koji se odnosi.
        var enrollments = _db.EnrollmentRequests.Local.ToDictionary(e => e.StudentId);
        PlanTask TaskOf(PlanTaskStatus status) => _db.PlanTasks.Local.First(t => t.Plan.StudentId == student.Id && t.Status == status);
        var newTask = TaskOf(PlanTaskStatus.Pending);
        var returnedTask = TaskOf(PlanTaskStatus.Returned);
        var submittedTask = TaskOf(PlanTaskStatus.Submitted);
        var appointmentTypes = await _db.AppointmentTypes.ToDictionaryAsync(t => t.Id, t => t.Name, ct);
        var futureAppointments = _db.Appointments.Local.Where(a => a.StartAt > _now).OrderBy(a => a.StartAt).ToList();
        var confirmed = futureAppointments.FirstOrDefault(a => a.StudentId == student.Id && a.Status == AppointmentStatus.Confirmed);
        var requested = futureAppointments.FirstOrDefault(a => a.TeacherId == teacher.Id && a.Status == AppointmentStatus.Pending);

        void Notify(int userId, string title, string body, NotificationType type, AuditEntityType linkType, int linkId, DateTime at, bool read) =>
            _db.Notifications.Add(new Notification
            {
                UserId = userId, Title = title, Body = body, Type = type, LinkEntityType = linkType, LinkEntityId = linkId, CreatedAt = at, IsRead = read,
                ReadAt = read ? new[] { at.AddHours(1), _now }.Min() : null,
            });
        string Segment(PlanTask t) => SegmentValidator.Describe(_surahs[t.SurahId].NameBosnian, t.AyahFrom, t.AyahTo);

        Notify(student.Id, "Upis je odobren", $"Vaš učitelj je {teacher.FirstName} {teacher.LastName}.", NotificationType.Enrollment,
            AuditEntityType.Enrollment, enrollments[student.Id].Id, enrollments[student.Id].DecidedAt!.Value, true);
        Notify(student.Id, "Novi zadatak", $"Novo gradivo: {Segment(newTask)}, rok {newTask.DueDate:dd.MM.yyyy.}", NotificationType.Task,
            AuditEntityType.Task, newTask.Id, newTask.CreatedAt, true);
        var review = _db.Reviews.Local.First(r => r.Submission.PlanTaskId == returnedTask.Id);
        Notify(student.Id, "Vraćeno na ponavljanje", $"{Segment(returnedTask)}: ocjena {review.Grade}/5, grešaka: {review.Mistakes.Count}.",
            NotificationType.Submission, AuditEntityType.Submission, review.SubmissionId, review.ReviewedAt, false);
        if (confirmed is not null)
            Notify(student.Id, "Termin: Potvrđeno", $"{appointmentTypes[confirmed.AppointmentTypeId]}, {_clock.Format(confirmed.StartAt)}: potvrđeno.", NotificationType.Appointment,
                AuditEntityType.Appointment, confirmed.Id, _now.AddHours(-20), false);
        Notify(student.Id, "Nova obavijest", news["ramazan"].Title, NotificationType.News, AuditEntityType.News, news["ramazan"].Id,
            news["ramazan"].PublishedAt, false);

        var submission = _db.Submissions.Local.First(x => x.PlanTaskId == submittedTask.Id);
        Notify(teacher.Id, "Nova predaja", $"{student.FirstName} {student.LastName}: {Segment(submittedTask)} (pokušaj 1)", NotificationType.Submission,
            AuditEntityType.Submission, submission.Id, submission.SubmittedAt, false);
        if (requested is not null)
            Notify(teacher.Id, "Novi zahtjev za termin", $"{requested.Student.FirstName} {requested.Student.LastName}: {appointmentTypes[requested.AppointmentTypeId]}, {_clock.Format(requested.StartAt)}.",
                NotificationType.Appointment, AuditEntityType.Appointment, requested.Id, _now.AddHours(-10), false);
        Notify(teacher.Id, "Novi učenik", $"Dodijeljen vam je učenik {student.FirstName} {student.LastName}.", NotificationType.Enrollment,
            AuditEntityType.Enrollment, enrollments[student.Id].Id, enrollments[student.Id].DecidedAt!.Value, true);

        foreach (var p in pending.Append(rejected))
            Notify(admin.Id, "Novi zahtjev za upis", $"{p.FirstName} {p.LastName} je poslao/la zahtjev za upis.", NotificationType.Enrollment,
                AuditEntityType.Enrollment, enrollments[p.Id].Id, enrollments[p.Id].CreatedAt, p == rejected);
        Notify(rejected.Id, "Upis je odbijen", $"Razlog: {enrollments[rejected.Id].RejectionReason}", NotificationType.Enrollment,
            AuditEntityType.Enrollment, enrollments[rejected.Id].Id, enrollments[rejected.Id].DecidedAt!.Value, false);
        await _db.SaveChangesAsync(ct);
    }

    private static List<(int Surah, int From, int To)> PriorSegmentsFor(int index)
    {
        // Svi znaju zadnje kratke sure; napredniji i više.
        var list = new List<(int, int, int)> { (114, 1, 6), (113, 1, 5), (112, 1, 4), (111, 1, 5) };
        if (index % 2 == 1) list.AddRange([(110, 1, 3), (109, 1, 6), (108, 1, 3)]);
        if (index % 3 == 0) list.AddRange([(107, 1, 7), (106, 1, 4), (105, 1, 5)]);
        if (index >= 9) list.Add((1, 1, 7));
        return list;
    }

    private async Task<User> CreateUserAsync(string username, string first, string last, string email, string role, int cityId, CancellationToken ct)
    {
        var user = new User
        {
            Username = username, FirstName = first, LastName = last, Email = email, CityId = cityId, IsActive = true,
            Phone = $"+387 6{_random.Next(1, 3)} {_random.Next(100, 999)} {_random.Next(100, 999)}",
            CreatedAt = _now.AddDays(-(120 + _random.Next(60))), LastLoginAt = _now.AddHours(-_random.Next(1, 72)),
            ImagePath = await CopyAssetAsync(Path.Combine(_assets, "users", $"{username}.png"), "users", ct),
        };
        user.PasswordHash = _hasher.HashPassword(user, TestPassword);
        user.UserRoles.Add(new UserRole { Role = _roles[role] });
        _db.Users.Add(user);
        return user;
    }

    private async Task<User> CreateTeacherAsync(string username, string first, string last, string bio, string qualification, int max, int cityId,
        CancellationToken ct)
    {
        var user = await CreateUserAsync(username, first, last, $"{username}@irteqi.ba", Roles.Teacher, cityId, ct);
        user.TeacherProfile = new TeacherProfile { Bio = bio, Qualification = qualification, MaxStudents = max };
        return user;
    }

    private async Task<User> CreateStudentAsync(string username, string first, string last, int cityId, int levelId, StudyGoal goal, CancellationToken ct)
    {
        var email = username == "mobile" ? "ucenik@irteqi.ba" : $"{username}@primjer.ba";
        var user = await CreateUserAsync(username, first, last, email, Roles.Student, cityId, ct);
        user.StudentProfile = new StudentProfile
        {
            DateOfBirth = new DateOnly(2005 + _random.Next(0, 11), 1 + _random.Next(12), 1 + _random.Next(28)),
            LevelId = levelId, Goal = goal, DailyMinutes = 20 + 10 * _random.Next(0, 5),
            GoalNote = goal == StudyGoal.SelectedSurahs ? "Sure koje se uče u namazu." : null,
        };
        return user;
    }

    /// <summary>Naziv fajla je „broj sure_trajanje u sekundama“ (npr. 114_18.m4a), a za testni ton „ton_12.m4a“.</summary>
    private async Task<SeedAudio> LoadAudioAsync(string file, CancellationToken ct)
    {
        var parts = Path.GetFileNameWithoutExtension(file).Split('_');
        int? surahId = int.TryParse(parts[0], out var id) ? id : null;
        return new SeedAudio(surahId, await CopyAssetAsync(file, "audio", ct), new FileInfo(file).Length, int.Parse(parts[1]));
    }

    private async Task<string> CopyAssetAsync(string path, string folder, CancellationToken ct)
    {
        await using var stream = File.OpenRead(path);
        return await _storage.SaveAsync(stream, folder, Path.GetExtension(path), ct);
    }

    private void Log<TStatus>(AuditEntityType type, int id, TStatus from, TStatus to, int by, DateTime at, string? reason = null)
        where TStatus : struct, Enum =>
        _db.StatusChangeLogs.Add(new StatusChangeLog
        {
            EntityType = type, EntityId = id, FromStatus = Convert.ToInt32(from), ToStatus = Convert.ToInt32(to),
            ChangedById = by, ChangedAt = at, Reason = reason,
        });

    private record SeedAudio(int? SurahId, string Path, long SizeBytes, int Seconds);
}
