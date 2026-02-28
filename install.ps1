#Requires -Version 5.1
$ErrorActionPreference = "Stop"
$ProjectDir = $PSScriptRoot

# ── Banner ──
Write-Host ""
Write-Host "  ================================================" -ForegroundColor Cyan
Write-Host "    Family Budget Dashboard - Installer" -ForegroundColor Cyan
Write-Host "  ================================================" -ForegroundColor Cyan
Write-Host "    Actual Budget + Debt Payoff Dashboard" -ForegroundColor DarkCyan
Write-Host "    One-click install with Docker" -ForegroundColor DarkCyan
Write-Host "  ================================================" -ForegroundColor Cyan
Write-Host ""

# ── Check Administrator ──
$currentPrincipal = New-Object Security.Principal.WindowsPrincipal(
    [Security.Principal.WindowsIdentity]::GetCurrent()
)
$isAdmin = $currentPrincipal.IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator
)

if (-not $isAdmin) {
    Write-Host "[!] Not running as Administrator. Relaunching elevated..." -ForegroundColor Yellow
    $scriptPath = $MyInvocation.MyCommand.Definition
    Start-Process powershell.exe -Verb RunAs -ArgumentList @(
        "-NoProfile",
        "-ExecutionPolicy", "Bypass",
        "-File", "`"$scriptPath`""
    )
    exit
}

Write-Host "[OK] Running as Administrator" -ForegroundColor Green

# ── Check Docker Desktop ──
$dockerExe = "C:\Program Files\Docker\Docker\Docker Desktop.exe"

if (-not (Test-Path $dockerExe)) {
    Write-Host ""
    Write-Host "[!] Docker Desktop not found. Downloading..." -ForegroundColor Yellow
    $installerUrl = "https://desktop.docker.com/win/main/amd64/Docker%20Desktop%20Installer.exe"
    $installerPath = Join-Path $env:TEMP "DockerDesktopInstaller.exe"

    Write-Host "    Downloading from docker.com (this may take a few minutes)..."
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest -Uri $installerUrl -OutFile $installerPath -UseBasicParsing

    Write-Host "    Installing Docker Desktop (silent install)..."
    Start-Process -FilePath $installerPath -ArgumentList "install", "--quiet", "--accept-license" -Wait

    # Check if WSL2 is available
    $wslCheck = & wsl --status 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Host "    Enabling WSL2..." -ForegroundColor Yellow
        & wsl --install --no-distribution 2>&1 | Out-Null
    }

    Write-Host ""
    Write-Host "[!] Docker Desktop installed." -ForegroundColor Green
    Write-Host "    A REBOOT MAY BE REQUIRED for WSL2/Hyper-V changes." -ForegroundColor Yellow
    Write-Host ""
    Write-Host "    After rebooting:" -ForegroundColor White
    Write-Host "      1. Open Docker Desktop once and accept the terms" -ForegroundColor White
    Write-Host "      2. Re-run: .\install.ps1" -ForegroundColor White
    Write-Host ""
    Read-Host "Press Enter to exit"
    exit
} else {
    Write-Host "[OK] Docker Desktop found" -ForegroundColor Green
}

# ── Start Docker Desktop if not running ──
$dockerProcess = Get-Process "Docker Desktop" -ErrorAction SilentlyContinue
if (-not $dockerProcess) {
    Write-Host "[..] Starting Docker Desktop..." -ForegroundColor Yellow
    Start-Process $dockerExe -WindowStyle Minimized
}

# ── Wait for Docker daemon ──
Write-Host "[..] Waiting for Docker daemon..." -ForegroundColor Yellow
$timeout = 180
$elapsed = 0
while ($elapsed -lt $timeout) {
    $result = & docker info 2>&1
    if ($LASTEXITCODE -eq 0) { break }
    Start-Sleep -Seconds 3
    $elapsed += 3
    if (($elapsed % 15) -eq 0) {
        Write-Host "     Still waiting... ($elapsed seconds)" -ForegroundColor DarkGray
    }
}
if ($elapsed -ge $timeout) {
    Write-Host "[FAIL] Docker daemon did not start within $timeout seconds." -ForegroundColor Red
    Write-Host "       Open Docker Desktop manually and try again." -ForegroundColor Red
    Read-Host "Press Enter to exit"
    exit 1
}
Write-Host "[OK] Docker daemon is ready" -ForegroundColor Green

# ── Check actual-data volume ──
$volumeCheck = & docker volume inspect actual-data 2>&1
if ($LASTEXITCODE -ne 0) {
    Write-Host "[..] Creating 'actual-data' Docker volume..." -ForegroundColor Yellow
    & docker volume create actual-data | Out-Null
    Write-Host "[OK] Volume 'actual-data' created" -ForegroundColor Green
} else {
    Write-Host "[OK] Volume 'actual-data' exists" -ForegroundColor Green
}

# ── Build and start compose stack ──
Set-Location $ProjectDir

Write-Host "[..] Building containers (first run may take 1-2 minutes)..." -ForegroundColor Yellow
& docker compose build 2>&1 | ForEach-Object { Write-Host "     $_" -ForegroundColor DarkGray }
if ($LASTEXITCODE -ne 0) {
    Write-Host "[FAIL] Docker build failed." -ForegroundColor Red
    Read-Host "Press Enter to exit"
    exit 1
}
Write-Host "[OK] Containers built" -ForegroundColor Green

Write-Host "[..] Starting services..." -ForegroundColor Yellow
& docker compose up -d 2>&1 | ForEach-Object { Write-Host "     $_" -ForegroundColor DarkGray }
if ($LASTEXITCODE -ne 0) {
    Write-Host "[FAIL] Failed to start services." -ForegroundColor Red
    Read-Host "Press Enter to exit"
    exit 1
}

# ── Wait for site to respond ──
Write-Host "[..] Waiting for services to be ready..." -ForegroundColor Yellow
$timeout = 60
$elapsed = 0
$siteUrl = "http://localhost:5006"
while ($elapsed -lt $timeout) {
    try {
        $response = Invoke-WebRequest -Uri $siteUrl -UseBasicParsing -TimeoutSec 3 -ErrorAction Stop
        if ($response.StatusCode -eq 200) { break }
    } catch {}
    Start-Sleep -Seconds 2
    $elapsed += 2
}
if ($elapsed -ge $timeout) {
    Write-Host "[WARN] Site did not respond within $timeout seconds." -ForegroundColor Yellow
    Write-Host "       It may still be starting. Try opening the URL manually." -ForegroundColor Yellow
} else {
    Write-Host "[OK] Services are running" -ForegroundColor Green
}

# ── Create desktop shortcuts ──
Write-Host "[..] Creating desktop shortcuts..." -ForegroundColor Yellow
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$ProjectDir\launcher\create-shortcut.ps1"
Write-Host "[OK] Desktop shortcuts created" -ForegroundColor Green

# ── Detect local IP for phone access ──
$localIP = (Get-NetIPAddress -AddressFamily IPv4 |
    Where-Object { $_.InterfaceAlias -notmatch "Loopback" -and $_.PrefixOrigin -ne "WellKnown" } |
    Select-Object -First 1).IPAddress

# ── Done ──
Write-Host ""
Write-Host "  ================================================" -ForegroundColor Green
Write-Host "    Installation Complete!" -ForegroundColor Green
Write-Host "  ================================================" -ForegroundColor Green
Write-Host ""
Write-Host "  Actual Budget:    http://localhost:5006" -ForegroundColor White
Write-Host "  Debt Dashboard:   http://localhost:5006/debt/" -ForegroundColor White
if ($localIP) {
    Write-Host "  Phone/Tablet:     http://${localIP}:5006" -ForegroundColor White
}
Write-Host ""
Write-Host "  Desktop shortcuts created:" -ForegroundColor White
Write-Host "    'Family Budget' - Start everything and open browser" -ForegroundColor DarkCyan
Write-Host "    'Stop Budget'   - Shut down the services" -ForegroundColor DarkCyan
Write-Host ""
Write-Host "  Edit debt info:   dashboard\debt_config.json" -ForegroundColor DarkGray
Write-Host ""
Read-Host "Press Enter to close"
