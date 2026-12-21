using System.Text.RegularExpressions;

namespace Irteqi.Model;

/// <summary>Broj mobitela može se unijeti sa razmacima ili bez njih, i kao 06X; čuva se uvijek kao „+387 6X XXX XXX“.</summary>
public static class PhoneNumber
{
    private static readonly Regex Mobile = new(@"^(?:\+387|00387|0)(6\d)(\d{3})(\d{3,4})$");

    /// <summary>Uređuje zapis broja. Ako broj nije ispravan, vraća ga kako je unesen, pa ga odbija validacija.</summary>
    public static string? Format(string? value)
    {
        if (string.IsNullOrWhiteSpace(value))
            return null;
        var match = Mobile.Match(Regex.Replace(value, @"[\s\-/]", ""));
        return match.Success ? $"+387 {match.Groups[1]} {match.Groups[2]} {match.Groups[3]}" : value.Trim();
    }
}
