using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using System.Text.Json.Serialization;
using Irteqi.API.Auth;
using Irteqi.API.Filters;
using Irteqi.Services;
using Irteqi.Services.Database;
using Irteqi.Services.Database.Seed;
using Irteqi.Services.Interfaces;
using Irteqi.Services.Messaging;
using Irteqi.Services.Recommender;
using Irteqi.Services.StateMachine;
using Irteqi.Services.Storage;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;
using Microsoft.IdentityModel.Tokens;
using Microsoft.OpenApi;

// Sva konfiguracija je u .env fajlu u korijenu repozitorija (u Dockeru je prosljeđuje docker-compose).
DotNetEnv.Env.TraversePath().Load();

var builder = WebApplication.CreateBuilder(args);

var connectionString = Environment.GetEnvironmentVariable("SQL_CONNECTION")
    ?? throw new InvalidOperationException("U .env fajlu nedostaje SQL_CONNECTION.");
var jwt = JwtSettings.FromEnvironment();

builder.Services.AddDbContext<IrteqiDbContext>(o => o.UseSqlServer(connectionString));
builder.Services.AddHttpContextAccessor();
MappingConfig.Register();

// Servisi koji koriste DbContext su Scoped (jedan po zahtjevu).
builder.Services.AddScoped<ICurrentUserService, CurrentUserService>();
builder.Services.AddScoped<IPasswordHasher<User>, PasswordHasher<User>>();
builder.Services.AddScoped<IMessagePublisher, LoggingMessagePublisher>();
builder.Services.AddScoped<IAuthService, AuthService>();
builder.Services.AddScoped<IUserService, UserService>();
builder.Services.AddScoped<IRoleService, RoleService>();
builder.Services.AddScoped<ICountryService, CountryService>();
builder.Services.AddScoped<ICityService, CityService>();
builder.Services.AddScoped<ILevelService, LevelService>();
builder.Services.AddScoped<IMistakeTypeService, MistakeTypeService>();
builder.Services.AddScoped<IAppointmentTypeService, AppointmentTypeService>();
builder.Services.AddScoped<IScheduleSlotService, ScheduleSlotService>();
builder.Services.AddScoped<ISurahService, SurahService>();
builder.Services.AddScoped<IAyahService, AyahService>();
builder.Services.AddScoped<IAccessService, AccessService>();
builder.Services.AddScoped<IStatusChangeService, StatusChangeService>();
builder.Services.AddScoped<IStatusChangeLogService, StatusChangeLogService>();
builder.Services.AddScoped<INotificationService, NotificationService>();
builder.Services.AddScoped<IEnrollmentService, EnrollmentService>();
builder.Services.AddScoped<ITeacherService, TeacherService>();
builder.Services.AddScoped<IStudentService, StudentService>();
builder.Services.AddScoped<IPlanService, PlanService>();
builder.Services.AddScoped<IPlanTaskService, PlanTaskService>();
builder.Services.AddScoped<IMemorizedSegmentService, MemorizedSegmentService>();
builder.Services.AddScoped<ISubmissionService, SubmissionService>();
builder.Services.AddScoped<IRecommendationService, RecommendationService>();
builder.Services.AddScoped<IAppointmentService, AppointmentService>();
builder.Services.AddSingleton<IFileStorage>(new FileStorage(Environment.GetEnvironmentVariable("STORAGE_PATH") ?? "storage"));
builder.Services.AddSingleton(new AcademyClock(Environment.GetEnvironmentVariable("ACADEMY_TIMEZONE") ?? "Europe/Sarajevo"));
builder.Services.AddSingleton(jwt);
builder.Services.AddSingleton<JwtTokenService>();

builder.Services
    .AddAuthentication(JwtBearerDefaults.AuthenticationScheme)
    .AddJwtBearer(o =>
    {
        o.MapInboundClaims = true; // "sub" → ClaimTypes.NameIdentifier
        o.TokenValidationParameters = new TokenValidationParameters
        {
            ValidateIssuer = true,
            ValidIssuer = jwt.Issuer,
            ValidateAudience = true,
            ValidAudience = jwt.Audience,
            ValidateIssuerSigningKey = true,
            IssuerSigningKey = jwt.SigningKey,
            ValidateLifetime = true,
            ClockSkew = TimeSpan.FromMinutes(1),
        };
        o.Events = new JwtBearerEvents
        {
            // Potpis je ispravan — još provjeriti da token nije opozvan (odjava) i da korisnik nije blokiran.
            OnTokenValidated = async context =>
            {
                var jti = context.Principal?.FindFirstValue(JwtRegisteredClaimNames.Jti);
                var userId = context.Principal?.FindFirstValue(ClaimTypes.NameIdentifier);
                var auth = context.HttpContext.RequestServices.GetRequiredService<IAuthService>();
                if (jti is null || !int.TryParse(userId, out var id) || !await auth.IsTokenActiveAsync(jti, id))
                    context.Fail("Token više nije važeći.");
            },
        };
    });
builder.Services.AddAuthorization();

// Enumi (statusi, uloge klijenta) se šalju kao tekst, npr. "Pending", a ne kao broj.
builder.Services.AddControllers(o => o.Filters.Add<ExceptionFilter>())
    .AddJsonOptions(o => o.JsonSerializerOptions.Converters.Add(new JsonStringEnumConverter()));
builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen(o =>
{
    o.SwaggerDoc("v1", new OpenApiInfo { Title = "Irteqi API", Version = "v1" });
    o.AddSecurityDefinition("Bearer", new OpenApiSecurityScheme
    {
        Type = SecuritySchemeType.Http,
        Scheme = "bearer",
        BearerFormat = "JWT",
        Description = "Token iz /Auth/login (bez riječi Bearer).",
    });
    o.AddSecurityRequirement(document => new OpenApiSecurityRequirement
    {
        [new OpenApiSecuritySchemeReference("Bearer", document)] = [],
    });
});

var app = builder.Build();

// Pri pokretanju: primijeni migracije i upiši početne podatke (idempotentno).
using (var scope = app.Services.CreateScope())
{
    var db = scope.ServiceProvider.GetRequiredService<IrteqiDbContext>();
    await db.Database.MigrateAsync();
    await QuranSeeder.SeedAsync(db);
    await UserSeeder.SeedAsync(db, scope.ServiceProvider.GetRequiredService<IPasswordHasher<User>>());
}

app.UseSwagger();
app.UseSwaggerUI();

app.UseAuthentication();
app.UseAuthorization();
app.MapControllers();

app.Run();
