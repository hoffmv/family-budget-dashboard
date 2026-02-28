$ErrorActionPreference = "Stop"
$ProjectDir = (Split-Path $PSScriptRoot -Parent)
$Url = "http://localhost:5006"

# ── Ensure Docker Desktop is running ──
$dockerProcess = Get-Process "Docker Desktop" -ErrorAction SilentlyContinue
if (-not $dockerProcess) {
    Start-Process "C:\Program Files\Docker\Docker\Docker Desktop.exe" -WindowStyle Minimized
}

# ── Wait for Docker daemon to be ready (up to 120s) ──
$timeout = 120
$elapsed = 0
while ($elapsed -lt $timeout) {
    $result = & docker info 2>&1
    if ($LASTEXITCODE -eq 0) { break }
    Start-Sleep -Seconds 3
    $elapsed += 3
}
if ($elapsed -ge $timeout) { exit 1 }

# ── Start compose stack if not already running ──
Set-Location $ProjectDir
$running = & docker compose ps --status running -q 2>&1
if (-not $running) {
    & docker compose up -d 2>&1 | Out-Null
}

# ── Wait for the site to respond (up to 60s) ──
$timeout = 60
$elapsed = 0
while ($elapsed -lt $timeout) {
    try {
        $response = Invoke-WebRequest -Uri $Url -UseBasicParsing -TimeoutSec 3 -ErrorAction Stop
        if ($response.StatusCode -eq 200) { break }
    } catch {}
    Start-Sleep -Seconds 2
    $elapsed += 2
}

# ── Open browser ──
Start-Process $Url
