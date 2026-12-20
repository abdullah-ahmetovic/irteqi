# Build iz korijena repozitorija: docker compose build (context: .)
FROM mcr.microsoft.com/dotnet/sdk:10.0.405 AS build
WORKDIR /src
COPY Irteqi.Model/Irteqi.Model.csproj Irteqi.Model/
COPY Irteqi.Worker/Irteqi.Worker.csproj Irteqi.Worker/
RUN dotnet restore Irteqi.Worker/Irteqi.Worker.csproj
COPY Irteqi.Model/ Irteqi.Model/
COPY Irteqi.Worker/ Irteqi.Worker/
RUN dotnet publish Irteqi.Worker/Irteqi.Worker.csproj -c Release -o /app --no-restore

FROM mcr.microsoft.com/dotnet/runtime:10.0.16
WORKDIR /app
COPY --from=build /app .
ENTRYPOINT ["dotnet", "Irteqi.Worker.dll"]
