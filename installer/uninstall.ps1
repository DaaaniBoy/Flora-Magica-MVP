# Flora Mágica - uninstaller (registered in Windows "Apps & features").
# -Silent removes the game without questions and always keeps the saved garden.
param([switch]$Silent)
Add-Type -AssemblyName System.Windows.Forms
$AppName = 'Flora Mágica'
$Dest    = Split-Path -Parent $MyInvocation.MyCommand.Path
$RegKey  = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\FloraMagica'
$SaveDir = Join-Path $env:APPDATA "Godot\app_userdata\$AppName"

if (-not $Silent) {
    $ok = [System.Windows.Forms.MessageBox]::Show("Remove $AppName from this computer?", "Uninstall $AppName", 'YesNo', 'Question')
    if ($ok -ne 'Yes') { exit 0 }
}
Get-Process -Name 'FloraMagica' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue

foreach ($l in (Join-Path ([Environment]::GetFolderPath('Programs')) "$AppName.lnk"),
               (Join-Path ([Environment]::GetFolderPath('Desktop')) "$AppName.lnk")) {
    Remove-Item -LiteralPath $l -Force -ErrorAction SilentlyContinue
}
Remove-Item -Path $RegKey -Recurse -Force -ErrorAction SilentlyContinue

if (-not $Silent -and (Test-Path -LiteralPath $SaveDir)) {
    $keep = [System.Windows.Forms.MessageBox]::Show("Also delete your saved garden and settings?`r`n(Choose No to keep them for a future install.)", "Uninstall $AppName", 'YesNo', 'Question', 'Button2')
    if ($keep -eq 'Yes') { Remove-Item -LiteralPath $SaveDir -Recurse -Force -ErrorAction SilentlyContinue }
}
# this script lives in the folder being removed: delete it a moment after we exit
Start-Process -FilePath cmd.exe -ArgumentList "/c timeout /t 2 /nobreak >nul & rmdir /s /q `"$Dest`"" -WindowStyle Hidden
if (-not $Silent) {
    $null = [System.Windows.Forms.MessageBox]::Show("$AppName was removed.", "Uninstall $AppName", 'OK', 'Information')
}
