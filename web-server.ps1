param(
    [string]$Prefix = "http://+:8090/",
    [string]$AppDir = $PSScriptRoot
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = "Stop"

$webRoot = Join-Path $AppDir "web"
$logDir = Join-Path $AppDir "logs"
$statusPath = Join-Path $AppDir "status.json"

$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add($Prefix)
$listener.Start()
Write-Host "qBit Smart Queue dashboard listening on $Prefix"

function Send-Bytes {
    param($Context, [byte[]]$Bytes, [string]$ContentType, [int]$StatusCode = 200)
    $Context.Response.StatusCode = $StatusCode
    $Context.Response.ContentType = $ContentType
    $Context.Response.Headers.Add("Cache-Control", "no-store")
    $Context.Response.ContentLength64 = $Bytes.Length
    $Context.Response.OutputStream.Write($Bytes, 0, $Bytes.Length)
    $Context.Response.OutputStream.Close()
}

function Send-Text {
    param($Context, [string]$Body, [string]$ContentType = "text/plain; charset=utf-8", [int]$StatusCode = 200)
    Send-Bytes -Context $Context -Bytes ([System.Text.Encoding]::UTF8.GetBytes($Body)) -ContentType $ContentType -StatusCode $StatusCode
}

function Send-File {
    param($Context, [string]$Path, [string]$ContentType)
    if (-not (Test-Path $Path)) {
        Send-Text -Context $Context -Body "Not found" -StatusCode 404
        return
    }
    Send-Bytes -Context $Context -Bytes ([System.IO.File]::ReadAllBytes($Path)) -ContentType $ContentType
}

while ($listener.IsListening) {
    $context = $listener.GetContext()
    try {
        $path = $context.Request.Url.AbsolutePath

        switch -Regex ($path) {
            '^/$' {
                Send-File -Context $context -Path (Join-Path $webRoot "index.html") -ContentType "text/html; charset=utf-8"
            }
            '^/status\.json$' {
                Send-File -Context $context -Path $statusPath -ContentType "application/json"
            }
            '^/logs/$' {
                $files = @(Get-ChildItem -Path $logDir -Filter "*.log" -File -ErrorAction SilentlyContinue |
                    Sort-Object Name -Descending |
                    ForEach-Object { @{ name = $_.Name; type = "file" } })
                Send-Text -Context $context -Body (ConvertTo-Json -InputObject $files) -ContentType "application/json"
            }
            '^/logs/([^/]+)$' {
                # Only plain "smart-queue-*.log" basenames are served; anything else (including
                # path separators or traversal sequences) is rejected before touching the filesystem.
                $fileName = [System.Uri]::UnescapeDataString($Matches[1])
                if ($fileName -notmatch '^smart-queue-[\w.\-]+\.log$') {
                    Send-Text -Context $context -Body "Not found" -StatusCode 404
                }
                else {
                    Send-File -Context $context -Path (Join-Path $logDir $fileName) -ContentType "text/plain; charset=utf-8"
                }
            }
            default {
                Send-Text -Context $context -Body "Not found" -StatusCode 404
            }
        }
    }
    catch {
        try { Send-Text -Context $context -Body "Internal error" -StatusCode 500 } catch {}
        Write-Host "Web server error: $($_.Exception.Message)"
    }
}
