namespace Irteqi.Services.Storage;

/// <summary>
/// Fajlovi (audio predaje, slike) se čuvaju na disku u STORAGE_PATH (u Dockeru volume /app/storage),
/// a u bazi je samo relativna putanja. Preuzimanje ide kroz API uz provjeru prava pristupa.
/// </summary>
public interface IFileStorage
{
    Task<string> SaveAsync(Stream content, string folder, string extension, CancellationToken ct = default);
    Stream OpenRead(string relativePath);
    void Delete(string relativePath);
}

public class FileStorage : IFileStorage
{
    private readonly string _root;

    public FileStorage(string rootPath)
    {
        _root = Path.GetFullPath(rootPath);
        Directory.CreateDirectory(_root);
    }

    public async Task<string> SaveAsync(Stream content, string folder, string extension, CancellationToken ct = default)
    {
        // Ime fajla generiše server (GUID) — ime koje je poslao korisnik se nikad ne koristi kao putanja.
        var relative = Path.Combine(folder, $"{Guid.NewGuid():N}{extension}");
        var full = FullPath(relative);
        Directory.CreateDirectory(Path.GetDirectoryName(full)!);
        await using var file = File.Create(full);
        await content.CopyToAsync(file, ct);
        return relative.Replace('\\', '/');
    }

    public Stream OpenRead(string relativePath)
    {
        var full = FullPath(relativePath);
        if (!File.Exists(full))
            throw new FileNotFoundException("Fajl ne postoji na disku.", relativePath);
        return File.OpenRead(full);
    }

    public void Delete(string relativePath)
    {
        var full = FullPath(relativePath);
        if (File.Exists(full))
            File.Delete(full);
    }

    private string FullPath(string relativePath)
    {
        var full = Path.GetFullPath(Path.Combine(_root, relativePath));
        if (!full.StartsWith(_root, StringComparison.OrdinalIgnoreCase))
            throw new InvalidOperationException("Neispravna putanja fajla.");
        return full;
    }
}

/// <summary>Provjera da je fajl zaista audio: deklarisani MIME tip + prvi bajtovi sadržaja („magic bytes“).</summary>
public static class AudioFileValidator
{
    public const long MaxBytes = 20 * 1024 * 1024;

    public static readonly string[] AllowedMimeTypes = ["audio/mp4", "audio/m4a", "audio/x-m4a", "audio/aac", "audio/aacp"];

    /// <summary>Vraća ekstenziju (.m4a ili .aac) ako je sadržaj ispravan, inače null.</summary>
    public static string? DetectExtension(ReadOnlySpan<byte> header)
    {
        // MP4/M4A kontejner: na bajtovima 4–7 piše „ftyp“.
        if (header.Length >= 8 && header[4] == (byte)'f' && header[5] == (byte)'t' && header[6] == (byte)'y' && header[7] == (byte)'p')
            return ".m4a";
        // AAC ADTS okvir: počinje sinhronizacijom 0xFFF (12 bitova jedinica).
        if (header.Length >= 2 && header[0] == 0xFF && (header[1] & 0xF6) == 0xF0)
            return ".aac";
        return null;
    }
}

/// <summary>Slike (profil, obavijesti): JPEG, PNG ili WebP do 2 MB, provjera MIME tipa i prvih bajtova.</summary>
public static class ImageFileValidator
{
    public const long MaxBytes = 2 * 1024 * 1024;

    public static readonly string[] AllowedMimeTypes = ["image/jpeg", "image/png", "image/webp"];

    public static string? DetectExtension(ReadOnlySpan<byte> header)
    {
        if (header.Length >= 3 && header[0] == 0xFF && header[1] == 0xD8 && header[2] == 0xFF)
            return ".jpg";
        if (header.Length >= 8 && header[..8].SequenceEqual(new byte[] { 0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A }))
            return ".png";
        if (header.Length >= 12 && header[..4].SequenceEqual("RIFF"u8) && header[8..12].SequenceEqual("WEBP"u8))
            return ".webp";
        return null;
    }

    public static string MimeTypeOf(string path) => Path.GetExtension(path).ToLowerInvariant() switch
    {
        ".png" => "image/png",
        ".webp" => "image/webp",
        _ => "image/jpeg",
    };

    /// <summary>Provjerava sliku i snima je u dati folder; vraća relativnu putanju.</summary>
    public static async Task<string> ValidateAndSaveAsync(IFileStorage storage, Stream content, string contentType, long length,
        string folder, CancellationToken ct)
    {
        if (length <= 0)
            throw new Model.Exceptions.UserException("Slika je prazna.");
        if (length > MaxBytes)
            throw new Model.Exceptions.UserException("Slika može imati najviše 2 MB.");
        if (!AllowedMimeTypes.Contains(contentType, StringComparer.OrdinalIgnoreCase))
            throw new Model.Exceptions.UserException("Dozvoljene su samo slike u formatu JPG, PNG ili WebP.");

        using var buffer = new MemoryStream();
        await content.CopyToAsync(buffer, ct);
        var extension = DetectExtension(buffer.GetBuffer().AsSpan(0, (int)Math.Min(buffer.Length, 16)))
            ?? throw new Model.Exceptions.UserException("Fajl nije ispravna slika (JPG, PNG ili WebP).");
        buffer.Position = 0;
        return await storage.SaveAsync(buffer, folder, extension, ct);
    }
}
