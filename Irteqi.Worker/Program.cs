using Irteqi.Model.Messages;
using Irteqi.Worker;
using Irteqi.Worker.Email;

// Ista .env konfiguracija kao za API. U Dockeru vrijednosti dolaze iz docker-compose (one imaju prednost).
DotNetEnv.Env.NoClobber().TraversePath().Load();

var builder = Host.CreateApplicationBuilder(args);
builder.Services.AddSingleton(RabbitMqSettings.FromEnvironment());
builder.Services.AddSingleton(SmtpSettings.FromEnvironment());
builder.Services.AddSingleton<IEmailSender, EmailSender>();
builder.Services.AddHostedService<EmailQueueConsumer>();

var host = builder.Build();
host.Run();
