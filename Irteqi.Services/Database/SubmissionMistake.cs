namespace Irteqi.Services.Database;

/// <summary>Greška označena na riječi ajeta.</summary>
public class SubmissionMistake
{
    public int Id { get; set; }
    public int ReviewId { get; set; }
    public Review Review { get; set; } = null!;
    public int AyahId { get; set; }
    public Ayah Ayah { get; set; } = null!;
    /// <summary>Redni broj riječi u ajetu (od 0).</summary>
    public int WordIndex { get; set; }
    public int MistakeTypeId { get; set; }
    public MistakeType MistakeType { get; set; } = null!;
    /// <summary>Trenutak u snimku (sekunde) za „Preslušaj od“.</summary>
    public int? AudioSecond { get; set; }
    public string? Comment { get; set; }
}
