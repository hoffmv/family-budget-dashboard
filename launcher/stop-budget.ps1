$ErrorActionPreference = "Stop"
$ProjectDir = (Split-Path $PSScriptRoot -Parent)
Set-Location $ProjectDir
& docker compose down 2>&1 | Out-Null
