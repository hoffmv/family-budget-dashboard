$ProjectDir = (Split-Path $PSScriptRoot -Parent)
$LauncherDir = $PSScriptRoot
$WshShell = New-Object -ComObject WScript.Shell
$Desktop = $WshShell.SpecialFolders("Desktop")

# ── "Family Budget" shortcut ──
$startLnk = $WshShell.CreateShortcut("$Desktop\Family Budget.lnk")
$startLnk.TargetPath = "$LauncherDir\start-budget.vbs"
$startLnk.WorkingDirectory = $ProjectDir
$startLnk.WindowStyle = 7  # Minimized
$startLnk.IconLocation = "C:\Windows\System32\shell32.dll,258"
$startLnk.Description = "Start Actual Budget and Debt Dashboard"
$startLnk.Save()

# ── "Stop Budget" shortcut ──
$stopLnk = $WshShell.CreateShortcut("$Desktop\Stop Budget.lnk")
$stopLnk.TargetPath = "$LauncherDir\stop-budget.vbs"
$stopLnk.WorkingDirectory = $ProjectDir
$stopLnk.WindowStyle = 7  # Minimized
$stopLnk.IconLocation = "C:\Windows\System32\shell32.dll,131"
$stopLnk.Description = "Stop Actual Budget and Debt Dashboard"
$stopLnk.Save()

Write-Host "Shortcuts created on desktop: 'Family Budget' and 'Stop Budget'"
