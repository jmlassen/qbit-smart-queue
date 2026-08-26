FROM mcr.microsoft.com/powershell:latest

WORKDIR /app

EXPOSE 8090

ENTRYPOINT ["pwsh", "-NoProfile", "-File", "/app/entrypoint.ps1"]
