namespace Irteqi.Services;

/// <summary>
/// Dijeli tekst ajeta na riječi za označavanje grešaka. Znakovi pauze (vakf, npr. ۖ ۚ ۛ) i znak sedžde (۩)
/// u Tanzil tekstu stoje kao zasebni „tokeni“ — ovdje se lijepe uz prethodnu riječ, pa se ne broje kao riječi.
/// Isti redni broj riječi (WordIndex) koriste desktop i mobilna aplikacija.
/// </summary>
public static class AyahWords
{
    public static List<string> Split(string arabicText)
    {
        var words = new List<string>();
        foreach (var token in arabicText.Split(' ', StringSplitOptions.RemoveEmptyEntries))
        {
            if (IsOnlyMarks(token) && words.Count > 0)
                words[^1] = words[^1] + " " + token;
            else
                words.Add(token);
        }
        return words;
    }

    private static bool IsOnlyMarks(string token) =>
        token.All(c => (c >= '\u06D6' && c <= '\u06ED') || c == '\u06DE' || c == '\u06E9');
}
