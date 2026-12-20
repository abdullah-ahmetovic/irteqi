using Irteqi.Services.Database;
using Irteqi.Services.Database.Seed;
using Microsoft.EntityFrameworkCore;

// Sva konfiguracija je u .env fajlu u korijenu repozitorija (u Dockeru je prosljeđuje docker-compose).
DotNetEnv.Env.TraversePath().Load();

var builder = WebApplication.CreateBuilder(args);

var connectionString = Environment.GetEnvironmentVariable("SQL_CONNECTION")
    ?? throw new InvalidOperationException("U .env fajlu nedostaje SQL_CONNECTION.");

builder.Services.AddDbContext<IrteqiDbContext>(o => o.UseSqlServer(connectionString));
builder.Services.AddControllers();
builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen();

var app = builder.Build();

// Pri pokretanju: primijeni migracije i upiši početne podatke (idempotentno).
using (var scope = app.Services.CreateScope())
{
    var db = scope.ServiceProvider.GetRequiredService<IrteqiDbContext>();
    await db.Database.MigrateAsync();
    await QuranSeeder.SeedAsync(db);
}

app.UseSwagger();
app.UseSwaggerUI();

app.UseAuthorization();
app.MapControllers();

app.Run();
