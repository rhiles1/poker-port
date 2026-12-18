FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build
WORKDIR /source
COPY src/ src/
RUN dotnet publish src/PlanningPoker.Server/PlanningPoker.Server.csproj \
    --configuration Release --output /publish -p:UseAppHost=false

FROM mcr.microsoft.com/dotnet/aspnet:10.0
WORKDIR /app
COPY --from=build /publish/ ./
COPY THIRD-PARTY-NOTICES.txt /usr/share/doc/pokerport/THIRD-PARTY-NOTICES.txt
# WebHost.CreateDefaultBuilder reads URLS, not the newer HTTP_PORTS setting.
ENV ASPNETCORE_URLS=http://+:8080
EXPOSE 8080
USER $APP_UID
ENTRYPOINT ["dotnet", "PlanningPoker.Server.dll"]
