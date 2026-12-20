# Build iz korijena repozitorija: docker compose build (context: .)
FROM mcr.microsoft.com/dotnet/sdk:10.0.405 AS build
WORKDIR /src
COPY Irteqi.Model/Irteqi.Model.csproj Irteqi.Model/
COPY Irteqi.Services/Irteqi.Services.csproj Irteqi.Services/
COPY Irteqi.API/Irteqi.API.csproj Irteqi.API/
RUN dotnet restore Irteqi.API/Irteqi.API.csproj
COPY Irteqi.Model/ Irteqi.Model/
COPY Irteqi.Services/ Irteqi.Services/
COPY Irteqi.API/ Irteqi.API/
RUN dotnet publish Irteqi.API/Irteqi.API.csproj -c Release -o /app --no-restore

FROM mcr.microsoft.com/dotnet/aspnet:10.0.16
WORKDIR /app
COPY --from=build /app .
ENV ASPNETCORE_URLS=http://+:5000
EXPOSE 5000
ENTRYPOINT ["dotnet", "Irteqi.API.dll"]
