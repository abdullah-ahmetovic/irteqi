namespace Irteqi.Model.Responses;

/// <summary>Dashboard učitelja: kartice i graf predaja/prosječne ocjene po danima.</summary>
public class TeacherDashboardResponse
{
    public int PendingSubmissions { get; set; }
    public int TodayAppointments { get; set; }
    public int ActiveStudents { get; set; }
    public int OverdueTasks { get; set; }
    /// <summary>Prosječna ocjena predaja u zadnjih 14 dana.</summary>
    public double? AverageGrade { get; set; }
    public List<DailyActivity> Last14Days { get; set; } = new();
}

public class DailyActivity
{
    public DateOnly Date { get; set; }
    public int Submissions { get; set; }
    public double? AverageGrade { get; set; }
}

/// <summary>Dashboard administratora: kartice i graf upisa po mjesecima.</summary>
public class AdminDashboardResponse
{
    public int ActiveStudents { get; set; }
    public int Teachers { get; set; }
    public int PendingEnrollments { get; set; }
    public int AppointmentsThisWeek { get; set; }
    public List<MonthlyCount> EnrollmentsPerMonth { get; set; } = new();
}

public class MonthlyCount
{
    public int Year { get; set; }
    public int Month { get; set; }
    public int Count { get; set; }
}

/// <summary>Napredak učenika.</summary>
public class ProgressResponse
{
    public int MemorizedAyahs { get; set; }
    public decimal MemorizedPercent { get; set; }
    /// <summary>Broj sura koje je učenik završio u tekućem mjesecu.</summary>
    public int SurahsCompletedThisMonth { get; set; }
    public List<JuzProgress> Juzs { get; set; } = new();
    public List<SurahProgress> Surahs { get; set; } = new();
    public List<WeeklyGrade> WeeklyGrades { get; set; } = new();
    /// <summary>Greške u zadnjih 30 dana.</summary>
    public List<MistakeTypeCount> MistakesByType { get; set; } = new();
}

public class JuzProgress
{
    public int Juz { get; set; }
    public int TotalAyahs { get; set; }
    public int MemorizedAyahs { get; set; }
    public decimal Percent { get; set; }
}

public class SurahProgress
{
    public int SurahId { get; set; }
    public string SurahName { get; set; } = null!;
    public int AyahCount { get; set; }
    public int MemorizedAyahs { get; set; }
    /// <summary>„Naučena“, „Djelimično“ ili „Nije započeta“.</summary>
    public string Status { get; set; } = null!;
}

public class WeeklyGrade
{
    public DateOnly WeekStart { get; set; }
    public int Reviews { get; set; }
    public double? AverageGrade { get; set; }
}

public class MistakeTypeCount
{
    public int MistakeTypeId { get; set; }
    public string Name { get; set; } = null!;
    public string ColorHex { get; set; } = null!;
    public int Count { get; set; }
}
