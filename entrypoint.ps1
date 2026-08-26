Set-StrictMode -Version 2.0
$ErrorActionPreference = "Stop"

Start-Process -FilePath "pwsh" `
    -ArgumentList "-NoProfile", "-File", (Join-Path $PSScriptRoot "web-server.ps1") `
    -NoNewWindow

& (Join-Path $PSScriptRoot "qbit-smart-queue.ps1")
