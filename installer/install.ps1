# Flora Mágica - per-user installer (run by Setup.exe from its temporary folder).
# Installs to %LOCALAPPDATA%\Programs\Flora Magica, adds shortcuts and an "Apps & features" entry.
# No administrator rights are needed. -Silent installs with defaults (desktop shortcut, no launch).
param([switch]$Silent)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

$AppName   = 'Flora Mágica'
$Version   = '__VERSION__'
$Src       = Split-Path -Parent $MyInvocation.MyCommand.Path
$Dest      = Join-Path $env:LOCALAPPDATA 'Programs\Flora Magica'
$StartMenu = Join-Path ([Environment]::GetFolderPath('Programs')) "$AppName.lnk"
$Desktop   = Join-Path ([Environment]::GetFolderPath('Desktop')) "$AppName.lnk"
$RegKey    = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\FloraMagica'

$cream = [System.Drawing.Color]::FromArgb(255, 244, 224)
$ink   = [System.Drawing.Color]::FromArgb(74, 46, 30)

$form = New-Object System.Windows.Forms.Form
$form.Text = "$AppName $Version - Setup"
$form.ClientSize = New-Object System.Drawing.Size(460, 300)
$form.StartPosition = 'CenterScreen'
$form.FormBorderStyle = 'FixedDialog'
$form.MaximizeBox = $false
$form.BackColor = $cream
$form.Icon = New-Object System.Drawing.Icon (Join-Path $Src 'icon.ico')

$logo = New-Object System.Windows.Forms.PictureBox
$logo.Image = [System.Drawing.Image]::FromFile((Join-Path $Src 'icon.png'))
$logo.SizeMode = 'Zoom'
$logo.Location = New-Object System.Drawing.Point(20, 20)
$logo.Size = New-Object System.Drawing.Size(96, 96)
$form.Controls.Add($logo)

$title = New-Object System.Windows.Forms.Label
$title.Text = $AppName
$title.Font = New-Object System.Drawing.Font('Segoe UI', 20, [System.Drawing.FontStyle]::Bold)
$title.ForeColor = [System.Drawing.Color]::FromArgb(122, 63, 160)
$title.Location = New-Object System.Drawing.Point(130, 22)
$title.AutoSize = $true
$form.Controls.Add($title)

$sub = New-Object System.Windows.Forms.Label
$sub.Text = "A cozy magic flower shop.`r`nVersion $Version"
$sub.Font = New-Object System.Drawing.Font('Segoe UI', 10)
$sub.ForeColor = $ink
$sub.Location = New-Object System.Drawing.Point(133, 66)
$sub.AutoSize = $true
$form.Controls.Add($sub)

$where = New-Object System.Windows.Forms.Label
$where.Text = "The game will be installed for your user in:`r`n$Dest"
$where.Font = New-Object System.Drawing.Font('Segoe UI', 9)
$where.ForeColor = $ink
$where.Location = New-Object System.Drawing.Point(22, 130)
$where.Size = New-Object System.Drawing.Size(420, 40)
$form.Controls.Add($where)

$chkDesk = New-Object System.Windows.Forms.CheckBox
$chkDesk.Text = 'Create a desktop shortcut'
$chkDesk.Checked = $true
$chkDesk.Font = New-Object System.Drawing.Font('Segoe UI', 9)
$chkDesk.ForeColor = $ink
$chkDesk.Location = New-Object System.Drawing.Point(24, 180)
$chkDesk.AutoSize = $true
$form.Controls.Add($chkDesk)

$chkRun = New-Object System.Windows.Forms.CheckBox
$chkRun.Text = 'Play now when the installation finishes'
$chkRun.Checked = $true
$chkRun.Font = New-Object System.Drawing.Font('Segoe UI', 9)
$chkRun.ForeColor = $ink
$chkRun.Location = New-Object System.Drawing.Point(24, 206)
$chkRun.AutoSize = $true
$form.Controls.Add($chkRun)

$btnInstall = New-Object System.Windows.Forms.Button
$btnInstall.Text = 'Install'
$btnInstall.Font = New-Object System.Drawing.Font('Segoe UI', 10, [System.Drawing.FontStyle]::Bold)
$btnInstall.Location = New-Object System.Drawing.Point(244, 248)
$btnInstall.Size = New-Object System.Drawing.Size(100, 34)
$btnInstall.DialogResult = 'OK'
$form.Controls.Add($btnInstall)
$form.AcceptButton = $btnInstall

$btnCancel = New-Object System.Windows.Forms.Button
$btnCancel.Text = 'Cancel'
$btnCancel.Font = New-Object System.Drawing.Font('Segoe UI', 10)
$btnCancel.Location = New-Object System.Drawing.Point(350, 248)
$btnCancel.Size = New-Object System.Drawing.Size(90, 34)
$btnCancel.DialogResult = 'Cancel'
$form.Controls.Add($btnCancel)
$form.CancelButton = $btnCancel

if (-not $Silent -and $form.ShowDialog() -ne 'OK') { exit 0 }
if ($Silent) { $chkRun.Checked = $false }

try {
    # the game must be closed before its files can be replaced
    Get-Process -Name 'FloraMagica' -ErrorAction SilentlyContinue | ForEach-Object {
        $null = [System.Windows.Forms.MessageBox]::Show("Please close $AppName first, then press OK.", "$AppName Setup", 'OK', 'Information')
    }
    New-Item -ItemType Directory -Force -Path $Dest | Out-Null
    foreach ($f in 'FloraMagica.exe', 'FloraMagica.pck', 'icon.ico', 'uninstall.ps1') {
        Copy-Item -LiteralPath (Join-Path $Src $f) -Destination $Dest -Force
    }
    $exe = Join-Path $Dest 'FloraMagica.exe'
    $shell = New-Object -ComObject WScript.Shell
    $links = @($StartMenu)
    if ($chkDesk.Checked) { $links += $Desktop }
    foreach ($l in $links) {
        $s = $shell.CreateShortcut($l)
        $s.TargetPath = $exe
        $s.WorkingDirectory = $Dest
        $s.IconLocation = "$Dest\icon.ico"
        $s.Description = 'A cozy magic flower shop'
        $s.Save()
    }
    $size = [int]((Get-ChildItem $Dest | Measure-Object Length -Sum).Sum / 1KB)
    New-Item -Path $RegKey -Force | Out-Null
    $props = @{
        DisplayName = $AppName; DisplayVersion = $Version; DisplayIcon = "$Dest\icon.ico"
        InstallLocation = $Dest; EstimatedSize = $size; NoModify = 1; NoRepair = 1
        UninstallString = "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$Dest\uninstall.ps1`""
    }
    foreach ($k in $props.Keys) {
        $type = if ($props[$k] -is [int]) { 'DWord' } else { 'String' }
        New-ItemProperty -Path $RegKey -Name $k -Value $props[$k] -PropertyType $type -Force | Out-Null
    }
    if ($Silent) {
    } elseif ($chkRun.Checked) {
        Start-Process -FilePath $exe -WorkingDirectory $Dest
    } else {
        $null = [System.Windows.Forms.MessageBox]::Show("$AppName is installed. Find it in the Start menu.", "$AppName Setup", 'OK', 'Information')
    }
} catch {
    if (-not $Silent) {
        $null = [System.Windows.Forms.MessageBox]::Show("Installation failed:`r`n$($_.Exception.Message)", "$AppName Setup", 'OK', 'Error')
    }
    exit 1
}
