<#
.SYNOPSIS
    Configure Windows 11 PowerShell 7, Oh My Posh, Windows Terminal and WezTerm.
.DESCRIPTION
    -ConfigOnly copies settings without package installation or policy changes.
    -SetExecutionPolicy explicitly opts into CurrentUser RemoteSigned in PowerShell 7.
#>
param([switch]$Fastfetch, [switch]$SkipApps, [switch]$ConfigOnly, [switch]$SetExecutionPolicy)
$ErrorActionPreference = 'Stop'
$repo = $PSScriptRoot
if ($ConfigOnly -and ($Fastfetch -or $SetExecutionPolicy)) { throw '-ConfigOnly cannot be combined with -Fastfetch or -SetExecutionPolicy.' }
$backup = Join-Path $env:LOCALAPPDATA ('dotfiles\backups\' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff') + '-' + $PID)
$results = New-Object 'System.Collections.Generic.List[object]'
$installNode = $false
$nodeDeferred = $false
$pwsh = $null
function Report($Name, $Status, $Detail = '') {
    $results.Add([pscustomobject]@{ Item=$Name; Status=$Status; Detail=$Detail })
    if ($Status -eq 'Failed') { Write-Warning "$Name : $Detail" }
}
function Update-SessionPath {
    $machine = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    $user = [Environment]::GetEnvironmentVariable('Path', 'User')
    $env:Path = [Environment]::ExpandEnvironmentVariables("$machine;$user;$env:Path")
}
function Find-PowerShell7 {
    # Resolve the executable/alias from PATH first, then check standard MSIX and MSI
    # locations. Do not depend on the MSI directory existing on a fresh PC.
    $candidates = @(
        Get-Command pwsh.exe -CommandType Application -All -ErrorAction SilentlyContinue |
            ForEach-Object { $_.Source }
        Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\pwsh.exe'
        Join-Path $env:ProgramFiles 'PowerShell\7\pwsh.exe'
    )
    foreach ($candidate in ($candidates | Where-Object { $_ } | Select-Object -Unique)) {
        try {
            # An app execution alias can exist without launching a usable PowerShell.
            $PSNativeCommandUseErrorActionPreference = $false
            $global:LASTEXITCODE = $null
            & $candidate -NoProfile -NonInteractive -Command 'exit 0' *> $null
            if ($global:LASTEXITCODE -eq 0) { return $candidate }
        } catch {
            # Try the next candidate if this path or alias cannot be launched.
        }
    }
    return $null
}
function Invoke-CheckedNative {
    param([string]$Name,[string]$Exe,[string[]]$Arguments,[switch]$Winget)
    $previousPreference = $ErrorActionPreference
    try {
        # Handle exit codes consistently in Windows PowerShell and PowerShell 7.
        $PSNativeCommandUseErrorActionPreference = $false
        if (-not (Get-Command $Exe -ErrorAction SilentlyContinue)) { throw "Executable not found: $Exe" }
        $ErrorActionPreference = 'Continue'
        $global:LASTEXITCODE = $null
        & $Exe @Arguments | Out-Host
        $ErrorActionPreference = $previousPreference
        $code = $global:LASTEXITCODE
        if ($null -eq $code) { throw 'Native command did not return an exit code.' }
        if ($code -eq 0) { Report $Name 'OK' }
        elseif ($Winget -and $code -eq -1978335189) { Report $Name 'Skipped' 'No applicable upgrade' }
        elseif ($Winget -and $code -in @(-1978335135, -1978334963)) { Report $Name 'Skipped' 'Already installed' }
        elseif ($Winget -and $code -in @(-1978334967, -1978334965, 3010, 1641)) { Report $Name 'Restart required' "Installation requires a restart (exit code $code)" }
        elseif ($Winget -and $code -eq -1978334966) { Report $Name 'Pending' 'Restart Windows, then rerun installation' }
        else { Report $Name 'Failed' "Exit code $code" }
    } catch { Report $Name 'Failed' $_.Exception.Message }
    finally { $ErrorActionPreference = $previousPreference }
}
function Initialize-NodeLts {
    # Preserve an existing Node executable/version, even if it was not installed by NVM.
    if (Get-Command node.exe -CommandType Application -ErrorAction SilentlyContinue) {
        Report 'Node.js setup' 'Skipped' 'Existing Node.js preserved'
        return
    }
    if (-not (Get-Command nvm.exe -CommandType Application -ErrorAction SilentlyContinue)) {
        Report 'Node.js setup' 'Failed' 'NVM not found; reopen the terminal and rerun the installer'
        return
    }
    Invoke-CheckedNative -Name 'Node.js LTS installation' -Exe 'nvm.exe' -Arguments @('install','lts')
    if ($results[$results.Count - 1].Status -ne 'OK') { return }
    Invoke-CheckedNative -Name 'Node.js LTS activation' -Exe 'nvm.exe' -Arguments @('use','lts')
    Update-SessionPath
}
function Copy-WithBackup {
    param([string]$Source,[string]$Destination,[string]$Key,[switch]$Preserve,[switch]$Unblock)
    try {
        $existing = Get-Item -LiteralPath $Destination -Force -ErrorAction SilentlyContinue
        if ($existing) {
            if ($Preserve) { Report $Key 'Skipped' 'Existing file preserved'; return }
            # Cloud placeholders may be reparse points without being filesystem links.
            if ($existing.PSIsContainer -or $existing.LinkType) { throw 'Destination is a directory or filesystem link; review manually.' }
            $saved = Join-Path $backup $Key
            New-Item -ItemType Directory -Path (Split-Path $saved) -Force | Out-Null
            Copy-Item -LiteralPath $Destination -Destination $saved -Force
        }
        New-Item -ItemType Directory -Path (Split-Path $Destination) -Force | Out-Null
        Copy-Item -LiteralPath $Source -Destination $Destination -Force
        if ($Unblock) { Unblock-File -LiteralPath $Destination }
        Report $Key 'OK' $Destination
    } catch { Report $Key 'Failed' $_.Exception.Message }
}
if (-not $ConfigOnly) {
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) { throw 'winget is required. Install Microsoft App Installer first.' }
    $apps = @('Microsoft.PowerShell','Microsoft.WindowsTerminal','JanDeDobbeleer.OhMyPosh')
    if ($Fastfetch) { $apps += 'Fastfetch-cli.Fastfetch' }
    if (-not $SkipApps) {
        $manifest = Get-Content -LiteralPath "$repo\apps.json" -Raw | ConvertFrom-Json
        foreach ($source in $manifest.Sources) { foreach ($package in $source.Packages) { $apps += $package.PackageIdentifier } }
    } else { Report 'apps.json' 'Skipped' '-SkipApps' }
    $installNode = $apps -contains 'CoreyButler.NVMforWindows'
    foreach ($id in ($apps | Select-Object -Unique)) {
        # list --exact returns success for installed packages; do not upgrade them implicitly.
        $PSNativeCommandUseErrorActionPreference = $false
        $previousPreference = $ErrorActionPreference
        $found = $false
        try {
            $ErrorActionPreference = 'Continue'
            $global:LASTEXITCODE = $null
            & winget list --id $id -e --accept-source-agreements *> $null
            $found = ($null -ne $global:LASTEXITCODE -and $global:LASTEXITCODE -eq 0)
        } finally { $ErrorActionPreference = $previousPreference }
        if ($found) { Report $id 'Skipped' 'Already installed'; continue }
        Invoke-CheckedNative -Name $id -Exe 'winget' -Arguments @('install','--id',$id,'-e','--accept-package-agreements','--accept-source-agreements') -Winget
    }
    if ($installNode) {
        # Newly installed NVM sets these in the registry; refresh the current process
        # before expanding PATH so the same installer run can find NVM and Node.
        foreach ($name in 'NVM_HOME','NVM_SYMLINK') {
            if (-not [Environment]::GetEnvironmentVariable($name, 'Process')) {
                $value = [Environment]::GetEnvironmentVariable($name, 'User')
                if (-not $value) { $value = [Environment]::GetEnvironmentVariable($name, 'Machine') }
                if ($value) { [Environment]::SetEnvironmentVariable($name, $value, 'Process') }
            }
        }
    }
    Update-SessionPath
    if ($installNode) {
        if ($results | Where-Object { $_.Item -eq 'CoreyButler.NVMforWindows' -and $_.Status -in @('Restart required','Pending') }) {
            $nodeDeferred = $true
            Report 'Node.js setup' 'Pending' 'Restart Windows and rerun the full installer'
        } else {
            Initialize-NodeLts
        }
    }
    foreach ($font in 'Meslo','JetBrainsMono') {
        Invoke-CheckedNative -Name "Font $font" -Exe 'oh-my-posh' -Arguments @('font','install',$font)
    }
    $pwsh = Find-PowerShell7
    if ($pwsh) {
        foreach ($module in 'Terminal-Icons','PSFzf') {
            Invoke-CheckedNative -Name "Module $module" -Exe $pwsh -Arguments @('-NoProfile','-Command',("`$ErrorActionPreference = 'Stop'; if (-not (Get-Module -ListAvailable -Name '{0}')) {{ Install-Module '{0}' -Scope CurrentUser -Force }}" -f $module))
        }
    } else { Report 'PowerShell 7 modules' 'Failed' 'pwsh not found; reopen terminal and retry' }
} else { Report 'Packages and fonts' 'Skipped' '-ConfigOnly' }
Copy-WithBackup "$repo\shared\devprompt.omp.json" (Join-Path $HOME 'devprompt.omp.json') 'devprompt.omp.json'
$docs = [Environment]::GetFolderPath('MyDocuments')
$pwshProfile = Join-Path $docs 'PowerShell\Microsoft.PowerShell_profile.ps1'
Copy-WithBackup "$repo\powershell\Microsoft.PowerShell_profile.ps1" $pwshProfile 'PowerShell\Microsoft.PowerShell_profile.ps1' -Unblock
$wtSettings = Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json'
Copy-WithBackup "$repo\windows-terminal\settings.json" $wtSettings 'WindowsTerminal\settings.json'
Copy-WithBackup "$repo\git\.gitconfig" (Join-Path $HOME '.gitconfig') 'git\.gitconfig' -Preserve
Copy-WithBackup "$repo\git\.gitignore_global" (Join-Path $HOME '.gitignore_global') 'git\.gitignore_global' -Preserve
Copy-WithBackup "$repo\wezterm\.wezterm.lua" (Join-Path $HOME '.wezterm.lua') 'wezterm\.wezterm.lua'
if ($SetExecutionPolicy) {
    if (-not $pwsh) { Report 'PowerShell 7 execution policy' 'Failed' 'pwsh not found; reopen terminal and retry' }
    else { Invoke-CheckedNative -Name 'PowerShell 7 execution policy' -Exe $pwsh -Arguments @('-NoProfile','-Command',"`$ErrorActionPreference = 'Stop'; Set-ExecutionPolicy -Scope CurrentUser RemoteSigned -Force; if ((Get-ExecutionPolicy) -notin @('RemoteSigned','Unrestricted','Bypass')) { throw 'Effective policy remains restrictive.' }") }
} else { Report 'Execution policy' 'Skipped' 'Unchanged; opt in with -SetExecutionPolicy if needed' }
Update-SessionPath
foreach ($tool in 'pwsh','oh-my-posh','wezterm','git','fzf','fd','rg','zoxide','yazi','nvim') {
    if (Get-Command $tool -ErrorAction SilentlyContinue) { Report "PATH: $tool" 'OK' }
    elseif ($tool -in @('pwsh','oh-my-posh')) { Report "PATH: $tool" 'Failed' 'Not found; reopen terminal and check' }
    else { Report "PATH: $tool" 'Check' 'Not found; optional tool or PATH refresh needed' }
}
if ($installNode -and -not $nodeDeferred) {
    Invoke-CheckedNative -Name 'Node.js validation' -Exe 'node.exe' -Arguments @('--version')
    # npm.cmd avoids PowerShell execution-policy restrictions on npm.ps1.
    Invoke-CheckedNative -Name 'npm validation' -Exe 'npm.cmd' -Arguments @('--version')
}
$results | Format-Table -AutoSize | Out-Host
Write-Host "Backup location (if files replaced): $backup"
if (($results.Status -contains 'Restart required') -or ($results.Status -contains 'Pending')) { Write-Warning 'Restart Windows before verifying tools or rerunning the installer. Pending packages must be retried.' }
if ($results.Status -contains 'Failed') { Write-Warning 'Setup completed with failures. Review the summary before retrying.'; exit 1 }
if ($results.Status -contains 'Pending') { exit 2 }
if ($results.Status -contains 'Restart required') { exit 0 }
Write-Host 'Configuration complete. Open a new terminal and verify tools and profile.' -ForegroundColor Green
