using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using System.Text.Json.Serialization;
using Irteqi.API.Auth;
using Irteqi.API.Filters;
using Irteqi.API.Hubs;
using Irteqi.API.Jobs;
using Irteqi.Model;
using Irteqi.Model.Messages;
using Irteqi.Services;
using Irteqi.Services.Database;
using Irteqi.Services.Database.Seed;
using Irteqi.Services.Interfaces;
using Irteqi.Services.Messaging;
using Irteqi.Services.Recommender;
using Irteqi.Services.Reports;
using Irteqi.Services.StateMachine;
using Irteqi.Services.Storage;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;
using Microsoft.IdentityModel.Tokens;
using Microsoft.OpenApi;

// Sva konfiguracija je u .env fajlu u korijenu repozitorija. U Dockeru je prosljeđuje docker-compose (env_file);
// NoClobber: varijable koje su već postavljene (Docker, launchSettings) imaju prednost nad .env fajlom.
DotNetEnv.Env.NoClobber().TraversePath().Load();

var builder = WebApplication.CreateBuilder(args);

// Connection string se sastavlja iz dijelova (SQL_HOST, SQL_PORT, SQL_DATABASE, SQL_USER, SQL_PASSWORD).
// Ako je postavljen SQL_CONNECTION (npr. LocalDB za brzo testiranje bez Dockera), on ima prednost.
var connectionString = Environment.GetEnvironmentVariable("SQL_CONNECTION") ??
    $"Server={EnvironmentSettings.Required("SQL_HOST")},{EnvironmentSettings.Required("SQL_PORT")};Database={EnvironmentSettings.Required("SQL_DATABASE")};" +
    $"User Id={EnvironmentSettings.Required("SQL_USER")};Password={EnvironmentSettings.Required("SQL_PASSWORD")};TrustServerCertificate=True";
var jwt = JwtSettings.FromEnvironment();

builder.Services.AddDbContext<IrteqiDbContext>(o => o.UseSqlServer(connectionString));
builder.Services.AddHttpContextAccessor();
MappingConfig.Register();

// Servisi koji koriste DbContext su Scoped (jedan po zahtjevu).
builder.Services.AddScoped<ICurrentUserService, CurrentUserService>();
builder.Services.AddScoped<IPasswordHasher<User>, PasswordHasher<User>>();
builder.Services.AddSingleton(RabbitMqSettings.FromEnvironment());
builder.Services.AddSingleton<IMessagePublisher, RabbitMqPublisher>();
builder.Services.AddScoped<IAuthService, AuthService>();
builder.Services.AddScoped<IUserService, UserService>();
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
builder.Services.AddScoped<NotificationOutbox>();
builder.Services.AddScoped<INotificationService, NotificationService>();
builder.Services.AddScoped<IEnrollmentService, EnrollmentService>();
builder.Services.AddScoped<ITeacherService, TeacherService>();
builder.Services.AddScoped<IStudentService, StudentService>();
builder.Services.AddScoped<IPlanArchiver, PlanArchiver>();
builder.Services.AddScoped<IMembershipCloser, MembershipCloser>();
builder.Services.AddScoped<IPlanService, PlanService>();
builder.Services.AddScoped<IPlanTaskService, PlanTaskService>();
builder.Services.AddScoped<IMemorizedSegmentService, MemorizedSegmentService>();
builder.Services.AddScoped<ISubmissionService, SubmissionService>();
builder.Services.AddScoped<IRecommendationService, RecommendationService>();
builder.Services.AddScoped<IAppointmentService, AppointmentService>();
builder.Services.AddScoped<INewsService, NewsService>();
builder.Services.AddScoped<IStatisticsService, StatisticsService>();
builder.Services.AddScoped<IReportService, ReportService>();
// QuestPDF je besplatan za studentske i nekomercijalne projekte (Community licenca).
QuestPDF.Settings.License = QuestPDF.Infrastructure.LicenseType.Community;
builder.Services.AddMemoryCache();
builder.Services.AddSingleton<IFileStorage>(new FileStorage(EnvironmentSettings.Required("STORAGE_PATH")));
builder.Services.AddSingleton(new AcademyClock(EnvironmentSettings.Required("ACADEMY_TIMEZONE")));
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
            // SignalR (WebSocket) ne može slati zaglavlje Authorization, pa token dolazi u query stringu.
            OnMessageReceived = context =>
            {
                var token = context.Request.Query["access_token"];
                if (!string.IsNullOrEmpty(token) && context.HttpContext.Request.Path.StartsWithSegments(NotificationsHub.Path))
                    context.Token = token;
                return Task.CompletedTask;
            },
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
// Desktop i mobilna aplikacija ne koriste preglednik; iz preglednika su dozvoljene samo adrese iz CORS_ORIGINS.
builder.Services.AddCors(o => o.AddDefaultPolicy(p => p
    .WithOrigins(EnvironmentSettings.Required("CORS_ORIGINS").Split(',')).AllowAnyHeader().AllowAnyMethod()));
builder.Services.AddSignalR();
builder.Services.AddScoped<NotificationPusher>();
builder.Services.AddHostedService<ExpiredAppointmentsJob>();

// Enumi (statusi, uloge klijenta) se šalju kao tekst, npr. "Pending", a ne kao broj.
builder.Services.AddControllers(o =>
    {
        o.Filters.Add<ExceptionFilter>();
        o.Filters.Add<NotificationPushFilter>();
    })
    .AddJsonOptions(o =>
    {
        o.JsonSerializerOptions.Converters.Add(new JsonStringEnumConverter());
        // Poruke o neispravnom JSON-u ne smiju otkrivati nazive klasa iz koda.
        o.AllowInputFormatterExceptionMessages = false;
    });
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
    await new InitialDataSeeder(db, scope.ServiceProvider.GetRequiredService<IPasswordHasher<User>>(),
        scope.ServiceProvider.GetRequiredService<IFileStorage>(), scope.ServiceProvider.GetRequiredService<AcademyClock>()).SeedAsync();
}

app.UseSwagger();
app.UseSwaggerUI();

app.UseCors();
app.UseAuthentication();
app.UseAuthorization();
app.MapControllers();
app.MapHub<NotificationsHub>(NotificationsHub.Path);

app.Run();
