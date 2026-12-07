<#
.SYNOPSIS
    Sets up the PowerShell 7 + Oh My Posh + Windows Terminal + WezTerm environment on a new PC.

.USAGE
    Open any PowerShell window in this folder and run:
        .\install.ps1
    Add -Fastfetch to also install Fastfetch.
    Add -SkipApps to skip installing the apps listed in apps.json.

    Existing files are backed up (*.bak) before being replaced.
#>
param([switch]$Fastfetch, [switch]$SkipApps)

$ErrorActionPreference = 'Stop'
$repo = $PSScriptRoot

function Update-SessionPath {
    $machine = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    $user    = [Environment]::GetEnvironmentVariable('Path', 'User')
    $env:Path = "$machine;$user"
}

function Copy-WithBackup {
    param([string]$Source, [string]$Destination)
    $dir = Split-Path $Destination
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    if (Test-Path $Destination) {
        Copy-Item $Destination "$Destination.bak" -Force
        Write-Host "    backed up existing file -> $Destination.bak"
    }
    Copy-Item $Source $Destination -Force
    Write-Host "    copied -> $Destination"
}

# ---------- 1. Apps ----------
Write-Host "==> Installing apps with winget" -ForegroundColor Cyan
$apps = @('Microsoft.PowerShell', 'Microsoft.WindowsTerminal', 'JanDeDobbeleer.OhMyPosh')
if ($Fastfetch) { $apps += 'Fastfetch-cli.Fastfetch' }
foreach ($id in $apps) {
    Write-Host "    $id"
    winget install --id $id -e --accept-package-agreements --accept-source-agreements
}
Update-SessionPath

# ---------- 2. Fonts ----------
# Meslo is used by Windows Terminal, JetBrainsMono by WezTerm.
Write-Host "==> Installing Nerd Fonts (Meslo, JetBrainsMono)" -ForegroundColor Cyan
foreach ($font in 'Meslo', 'JetBrainsMono') {
    try {
        oh-my-posh font install $font
        if ($LASTEXITCODE -ne 0) { throw "exit code $LASTEXITCODE" }
    }
    catch {
        Write-Warning "Font '$font' failed to install. Run 'oh-my-posh font install $font' manually after reopening the terminal."
    }
}

# ---------- 3. PowerShell modules (installed for PowerShell 7) ----------
Write-Host "==> Installing Terminal-Icons and PSFzf for PowerShell 7" -ForegroundColor Cyan
$pwsh = (Get-Command pwsh -ErrorAction SilentlyContinue).Source
if (-not $pwsh) { $pwsh = Join-Path $env:ProgramFiles 'PowerShell\7\pwsh.exe' }
if (Test-Path $pwsh) {
    foreach ($module in 'Terminal-Icons', 'PSFzf') {
        Write-Host "    $module"
        & $pwsh -NoProfile -Command "Install-Module $module -Scope CurrentUser -Force"
    }
} else {
    Write-Warning "pwsh not found. Open PowerShell 7 and run: Install-Module Terminal-Icons, PSFzf -Scope CurrentUser"
}

# ---------- 4. Theme + profile ----------
Write-Host "==> Copying prompt theme and PowerShell profile" -ForegroundColor Cyan
Copy-WithBackup "$repo\powershell\devprompt.omp.json" (Join-Path $HOME 'devprompt.omp.json')

# Resolve Documents the same way PowerShell 7 does (handles OneDrive redirection)
$docs = [Environment]::GetFolderPath('MyDocuments')
$pwshProfile = Join-Path $docs 'PowerShell\Microsoft.PowerShell_profile.ps1'
Copy-WithBackup "$repo\powershell\Microsoft.PowerShell_profile.ps1" $pwshProfile

# ---------- 5. Windows Terminal settings ----------
Write-Host "==> Copying Windows Terminal settings" -ForegroundColor Cyan
$wtSettings = Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json'
Copy-WithBackup "$repo\windows-terminal\settings.json" $wtSettings

# ---------- 6. Git config + global gitignore ----------
Write-Host "==> Copying Git config and global gitignore" -ForegroundColor Cyan
Copy-WithBackup "$repo\git\.gitconfig" (Join-Path $HOME '.gitconfig')
Copy-WithBackup "$repo\git\.gitignore_global" (Join-Path $HOME '.gitignore_global')

# ---------- 7. WezTerm config ----------
Write-Host "==> Copying WezTerm config" -ForegroundColor Cyan
Copy-WithBackup "$repo\wezterm\.wezterm.lua" (Join-Path $HOME '.wezterm.lua')

# ---------- 8. Apps from apps.json ----------
$appsFile = Join-Path $repo 'apps.json'
if ($SkipApps) {
    Write-Host "==> Skipping apps (-SkipApps)" -ForegroundColor Yellow
}
elseif (Test-Path $appsFile) {
    Write-Host "==> Installing apps from apps.json (this can take a while)" -ForegroundColor Cyan
    winget import -i $appsFile --accept-package-agreements --accept-source-agreements --ignore-unavailable
}
else {
    Write-Warning "apps.json not found, skipping app install."
}

# ---------- 9. Execution policy ----------
Write-Host "==> Allowing local profile scripts to run" -ForegroundColor Cyan
Set-ExecutionPolicy -Scope CurrentUser RemoteSigned -Force

Write-Host ""
Write-Host "Done. Close all terminal windows and open Windows Terminal again." -ForegroundColor Green
