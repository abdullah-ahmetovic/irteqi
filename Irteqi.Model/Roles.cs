namespace Irteqi.Model;

/// <summary>Nazivi uloga — isti u seedu (tabela Roles) i u [Authorize(Roles = ...)] atributima.</summary>
public static class Roles
{
    public const string Admin = "Admin";
    public const string Teacher = "Teacher";
    public const string Student = "Student";
}
