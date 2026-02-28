#Requires -Version 5.1
$ErrorActionPreference = "Stop"
$ProjectDir = $PSScriptRoot

# ── Banner ──
Write-Host ""
Write-Host "  ================================================" -ForegroundColor Cyan
Write-Host "    Family Budget Dashboard - Uninstaller" -ForegroundColor Cyan
Write-Host "  ================================================" -ForegroundColor Cyan
Write-Host ""

# ── Stop containers ──
Write-Host "[..] Stopping services..." -ForegroundColor Yellow
Set-Location $ProjectDir
$composeDown = & docker compose down 2>&1
if ($LASTEXITCODE -eq 0) {
    Write-Host "[OK] Services stopped" -ForegroundColor Green
} else {
    Write-Host "[OK] Services were not running" -ForegroundColor Green
}

# ── Ask about data deletion ──
Write-Host ""
$deleteData = Read-Host "Do you want to DELETE all budget data? This cannot be undone. (y/N)"
if ($deleteData -eq "y" -or $deleteData -eq "Y") {
    Write-Host "[..] Removing 'actual-data' Docker volume..." -ForegroundColor Yellow
    & docker volume rm actual-data 2>&1 | Out-Null
    if ($LASTEXITCODE -eq 0) {
        Write-Host "[OK] Budget data deleted" -ForegroundColor Green
    } else {
        Write-Host "[WARN] Could not remove volume (may not exist)" -ForegroundColor Yellow
    }
} else {
    Write-Host "[OK] Budget data preserved in Docker volume 'actual-data'" -ForegroundColor Green
}

# ── Remove desktop shortcuts ──
Write-Host "[..] Removing desktop shortcuts..." -ForegroundColor Yellow
$WshShell = New-Object -ComObject WScript.Shell
$Desktop = $WshShell.SpecialFolders("Desktop")

$startShortcut = Join-Path $Desktop "Family Budget.lnk"
$stopShortcut = Join-Path $Desktop "Stop Budget.lnk"

if (Test-Path $startShortcut) { Remove-Item $startShortcut -Force }
if (Test-Path $stopShortcut) { Remove-Item $stopShortcut -Force }
Write-Host "[OK] Desktop shortcuts removed" -ForegroundColor Green

# ── Remove Docker images ──
Write-Host "[..] Removing Docker images..." -ForegroundColor Yellow
& docker rmi actual-debt-dashboard-debt-dashboard 2>&1 | Out-Null
& docker rmi actual-debt-dashboard-nginx 2>&1 | Out-Null
Write-Host "[OK] Docker images cleaned up" -ForegroundColor Green

# ── Done ──
Write-Host ""
Write-Host "  ================================================" -ForegroundColor Green
Write-Host "    Uninstall Complete" -ForegroundColor Green
Write-Host "  ================================================" -ForegroundColor Green
Write-Host ""
Write-Host "  Docker Desktop was NOT removed." -ForegroundColor White
Write-Host "  To remove it, use Windows Settings > Apps." -ForegroundColor DarkGray
Write-Host ""
if ($deleteData -ne "y" -and $deleteData -ne "Y") {
    Write-Host "  Your budget data is still saved in Docker." -ForegroundColor White
    Write-Host "  Re-run install.ps1 to restore everything." -ForegroundColor DarkGray
    Write-Host ""
}
Read-Host "Press Enter to close"
