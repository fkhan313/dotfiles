<#
.SYNOPSIS
    Configure Windows 11 PowerShell 7, Oh My Posh, Windows Terminal and WezTerm.
.DESCRIPTION
    Full installation requires elevation under the intended Windows account.
    -ConfigOnly copies settings without package installation or policy changes.
    -SetExecutionPolicy explicitly opts into CurrentUser RemoteSigned in PowerShell 7.
#>
param([switch]$Fastfetch, [switch]$SkipApps, [switch]$ConfigOnly, [switch]$SetExecutionPolicy)
$ErrorActionPreference = 'Stop'
$repo = $PSScriptRoot
if ($ConfigOnly -and ($Fastfetch -or $SetExecutionPolicy)) { throw '-ConfigOnly cannot be combined with -Fastfetch or -SetExecutionPolicy.' }
$runId = (Get-Date -Format 'yyyyMMdd-HHmmss-fff') + '-' + $PID
$backup = Join-Path $env:LOCALAPPDATA ('dotfiles\backups\' + $runId)
$logDir = Join-Path $env:LOCALAPPDATA 'dotfiles\logs'
New-Item -ItemType Directory -Path $logDir -Force | Out-Null
$logPath = Join-Path $logDir ("install-$runId.log")
$results = New-Object 'System.Collections.Generic.List[object]'
$installNode = $false
$pwsh = $null
function Write-InstallLog([string]$Message) {
    Add-Content -LiteralPath $logPath -Encoding UTF8 -Value ("[{0:yyyy-MM-dd HH:mm:ss}] {1}" -f (Get-Date), $Message)
}
Write-Host "Installation log: $logPath"
Write-InstallLog "Starting setup (ConfigOnly=$ConfigOnly, SkipApps=$SkipApps, Fastfetch=$Fastfetch, SetExecutionPolicy=$SetExecutionPolicy)"
function Report($Name, $Status, $Detail = '') {
    $results.Add([pscustomobject]@{ Item=$Name; Status=$Status; Detail=$Detail })
    Write-InstallLog "$Name | $Status | $Detail"
    if ($Status -eq 'Failed') { Write-Warning "$Name : $Detail" }
}
function Complete-Setup {
    $results | Format-Table -AutoSize | Out-Host
    Write-Host "Backup location (if files replaced): $backup"
    Write-Host "Installation log: $logPath"
    $needsRestart = ($results.Status -contains 'Restart required') -or ($results.Status -contains 'Pending')
    if ($needsRestart) { Write-Warning 'Restart Windows, then rerun the same installer command to finish setup.' }
    if ($results.Status -contains 'Failed') {
        Write-Warning 'Setup completed with failures. Review the summary and log before retrying.'
        Write-InstallLog 'Setup exited with failures (1).'
        return 1
    }
    if ($needsRestart) {
        Write-InstallLog 'Setup paused pending restart (2).'
        return 2
    }
    Write-Host 'Configuration complete. Open a new terminal and verify tools and profile.' -ForegroundColor Green
    Write-InstallLog 'Setup completed (0).'
    return 0
}
function Test-Administrator {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = [Security.Principal.WindowsPrincipal]::new($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
function Initialize-ProjectDirectories {
    # Create only missing directories under the intended Windows account.
    # Never replace an existing path or modify files inside a project.
    foreach ($relative in 'projects','projects\playwright','projects\k6','projects\devops','projects\postman') {
        $path = Join-Path $HOME $relative
        $name = "Directory: $relative"
        try {
            if (Test-Path -LiteralPath $path -PathType Container) {
                Report $name 'Skipped' 'Directory already exists'
            } elseif (Test-Path -LiteralPath $path) {
                throw "Path exists but is not a directory: $path"
            } else {
                New-Item -ItemType Directory -Path $path -ErrorAction Stop | Out-Null
                Report $name 'OK' $path
            }
        } catch { Report $name 'Failed' $_.Exception.Message }
    }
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
function Invoke-LoggedNative {
    param([string]$Exe,[string[]]$Arguments,[switch]$Quiet,[switch]$Utf8Output)
    $previousPreference = $ErrorActionPreference
    $previousEncoding = $null
    try {
        # Keep native exit handling consistent in Windows PowerShell and PowerShell 7.
        $PSNativeCommandUseErrorActionPreference = $false
        if (-not (Get-Command $Exe -ErrorAction SilentlyContinue)) { throw "Executable not found: $Exe" }
        if ($Utf8Output) {
            # PowerShell decodes redirected native stdout/stderr using Console.OutputEncoding.
            # Oh My Posh emits UTF-8; do not change the encoding for other native tools.
            try {
                $previousEncoding = [Console]::OutputEncoding
                [Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
            } catch {
                Write-InstallLog "Could not set UTF-8 console output for $Exe : $($_.Exception.Message)"
                Write-Warning "Could not set UTF-8 console output for $Exe; continuing."
            }
        }
        Write-InstallLog "Running: $Exe $($Arguments -join ' ')"
        $ErrorActionPreference = 'Continue'
        $global:LASTEXITCODE = $null
        & $Exe @Arguments 2>&1 | ForEach-Object {
            Write-InstallLog ([string]$_)
            if (-not $Quiet) { $_ | Out-Host }
        }
        $code = $global:LASTEXITCODE
        $ErrorActionPreference = $previousPreference
        if ($null -eq $code) { throw 'Native command did not return an exit code.' }
        Write-InstallLog "Exit code: $code"
        return $code
    } finally {
        $ErrorActionPreference = $previousPreference
        if ($null -ne $previousEncoding) {
            try { [Console]::OutputEncoding = $previousEncoding }
            catch {
                Write-InstallLog "Could not restore console output encoding: $($_.Exception.Message)"
                Write-Warning 'Could not restore console output encoding.'
            }
        }
    }
}
function Invoke-CheckedNative {
    param([string]$Name,[string]$Exe,[string[]]$Arguments,[switch]$Winget,[switch]$Utf8Output)
    try {
        $code = Invoke-LoggedNative -Exe $Exe -Arguments $Arguments -Utf8Output:$Utf8Output
        if ($code -eq 0) { Report $Name 'OK' }
        elseif ($Winget -and $code -eq -1978335189) { Report $Name 'Skipped' 'No applicable upgrade' }
        elseif ($Winget -and $code -in @(-1978335135, -1978334963)) { Report $Name 'Skipped' 'Already installed' }
        elseif ($Winget -and $code -in @(-1978334967, -1978334965, 3010, 1641)) { Report $Name 'Restart required' "Installation requires a restart (exit code $code)" }
        elseif ($Winget -and $code -eq -1978334966) { Report $Name 'Pending' 'Restart Windows, then rerun installation' }
        else { Report $Name 'Failed' "Exit code $code" }
    } catch { Report $Name 'Failed' $_.Exception.Message }
}
function Set-PowerShell7UserPolicy([string]$PowerShellExe) {
    $name = 'PowerShell 7 execution policy'
    # The installer's -ExecutionPolicy Bypass is stored in a process environment
    # variable and otherwise propagates to pwsh. Remove it only for this child
    # invocation to inspect the policy that a fresh session will actually use.
    $previousPolicy = [Environment]::GetEnvironmentVariable('PSExecutionPolicyPreference', 'Process')
    $policyCommand = @'
$ErrorActionPreference = 'Stop'
if ((Get-ExecutionPolicy -Scope CurrentUser) -ne 'RemoteSigned') {
    try {
        Set-ExecutionPolicy -Scope CurrentUser RemoteSigned -Force
    } catch {
        # A higher-priority policy can still report an override after saving.
        # Only continue if the requested CurrentUser setting was actually saved.
        if ((Get-ExecutionPolicy -Scope CurrentUser) -ne 'RemoteSigned') { throw }
        Write-Warning 'CurrentUser policy was saved; checking the effective policy.'
    }
}
$currentUser = Get-ExecutionPolicy -Scope CurrentUser
$effectivePolicy = Get-ExecutionPolicy
Write-Output ('CurrentUser: {0}; Effective: {1}' -f $currentUser, $effectivePolicy)
if ($currentUser -ne 'RemoteSigned') { throw 'CurrentUser execution policy was not saved as RemoteSigned.' }
if ($effectivePolicy -notin @('RemoteSigned','Unrestricted','Bypass')) {
    Get-ExecutionPolicy -List | Out-Host
    throw 'Effective policy remains restrictive. Review higher-priority policies; do not override Group Policy.'
}
exit 0
'@
    try {
        [Environment]::SetEnvironmentVariable('PSExecutionPolicyPreference', $null, 'Process')
        # Encode the inline command to avoid Windows PowerShell 5.1 native
        # quoting issues with multi-line commands.
        $encodedCommand = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($policyCommand))
        Write-InstallLog 'Verifying CurrentUser and effective PowerShell 7 policies without the inherited process override.'
        Invoke-CheckedNative -Name $name -Exe $PowerShellExe -Arguments @('-NoProfile','-NonInteractive','-EncodedCommand',$encodedCommand) -Utf8Output
    } catch { Report $name 'Failed' $_.Exception.Message }
    finally {
        [Environment]::SetEnvironmentVariable('PSExecutionPolicyPreference', $previousPolicy, 'Process')
    }
}
function Get-WindowsFontStatus([string]$Family) {
    # Probe from a fresh Windows PowerShell 5.1 process each time so WPF's
    # per-process font collection can be refreshed after an installation.
    $windowsPowerShell = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $fontProbe = @'
$ErrorActionPreference = 'Stop'
$familyName = '__FAMILY_NAME__'
try {
    Add-Type -AssemblyName PresentationCore
    $font = [System.Windows.Media.Fonts]::SystemFontFamilies |
        Where-Object { $_.Source -eq $familyName } |
        Select-Object -First 1
    if (-not $font) {
        Write-Output ('Font family not found: {0}' -f $familyName)
        exit 2
    }
    # Check the regular typeface, rather than only a registry entry or font name.
    # U+E0B0 is a Powerline separator included in Nerd Fonts.
    $regular = $font.GetTypefaces() | Where-Object {
        $_.Style -eq [System.Windows.FontStyles]::Normal -and
        $_.Weight -eq [System.Windows.FontWeights]::Normal -and
        $_.Stretch -eq [System.Windows.FontStretches]::Normal
    }
    foreach ($typeface in $regular) {
        [System.Windows.Media.GlyphTypeface]$glyph = $null
        if ($typeface.TryGetGlyphTypeface([ref]$glyph) -and $null -ne $glyph -and
            $glyph.CharacterToGlyphMap.ContainsKey(0xE0B0)) {
            Write-Output ('Font family and regular Nerd Font typeface available: {0}' -f $familyName)
            exit 0
        }
    }
    Write-Output ('Font family found, but regular Nerd Font typeface or Powerline glyph unavailable: {0}' -f $familyName)
    exit 3
} catch {
    Write-Output ('Font probe error: {0}' -f $_.Exception.Message)
    exit 1
}
'@
    try {
        $fontProbe = $fontProbe.Replace('__FAMILY_NAME__', $Family.Replace("'", "''"))
        $encodedCommand = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($fontProbe))
        Write-InstallLog "Checking Windows font family: $Family"
        $code = Invoke-LoggedNative -Exe $windowsPowerShell -Arguments @('-NoProfile','-NonInteractive','-EncodedCommand',$encodedCommand) -Quiet
        switch ($code) {
            0 { return 'Available' }
            2 { return 'Missing' }
            3 { return 'Unusable' }
            default { return 'Unknown' }
        }
    } catch {
        Write-InstallLog "Font validation could not run for $Family : $($_.Exception.Message)"
        return 'Unknown'
    }
}
function Install-NerdFont([string]$Package, [string]$Family) {
    $name = "Font $Package"
    $validation = "$name validation"
    $status = Get-WindowsFontStatus $Family
    if ($status -eq 'Available') {
        Report $name 'Skipped' "$Family already available"
    } else {
        Write-Host "Installing font $Package (initial validation: $status)"
        Invoke-CheckedNative -Name $name -Exe 'oh-my-posh' -Arguments @('font','install',$Package) -Utf8Output
        # Validate even if the install command failed; keep its result separate.
        $status = Get-WindowsFontStatus $Family
    }
    if ($status -eq 'Available') {
        Report $validation 'OK' "$Family detected; regular typeface and Powerline glyph available"
    } else {
        $detail = "$Family validation: $status. Restart Windows and verify the font in Windows Terminal or WezTerm; see log."
        Report $validation 'Check' $detail
        Write-Warning "$validation : $detail"
    }
}
function Initialize-Winget {
    if (-not (Get-Command winget -CommandType Application -ErrorAction SilentlyContinue)) {
        Report 'WinGet readiness' 'Failed' 'Install or update Microsoft App Installer, reopen PowerShell, then rerun.'
        return $false
    }
    try {
        $code = Invoke-LoggedNative -Exe 'winget' -Arguments @('--version')
        if ($code -ne 0) { throw "WinGet could not start (exit code $code). Install or update Microsoft App Installer." }
        # A read-only query opens the community source and accepts its first-use
        # agreements before we start installing anything. Do not query msstore.
        $code = Invoke-LoggedNative -Exe 'winget' -Arguments @('search','--id','Microsoft.PowerShell','--exact','--source','winget','--accept-source-agreements','--disable-interactivity')
        if ($code -ne 0) { throw "WinGet community source is not ready (exit code $code). Check the log, internet connection and App Installer; retry after resolving the error." }
        Report 'WinGet readiness' 'OK' 'Community source accessible and source agreements accepted'
        return $true
    } catch {
        Report 'WinGet readiness' 'Failed' $_.Exception.Message
        return $false
    }
}
function Install-WingetPackage([string]$Id) {
    try {
        $code = Invoke-LoggedNative -Exe 'winget' -Arguments @('list','--id',$Id,'--exact','--source','winget','--accept-source-agreements','--disable-interactivity') -Quiet
        if ($code -eq 0) {
            Report $Id 'Skipped' 'Already installed'
            return
        }
        # 0x8A150014 = NO_APPLICATIONS_FOUND, not a generic lookup failure.
        if ($code -ne -1978335212) {
            Report $Id 'Failed' "WinGet installed-package lookup failed (exit code $code); see log. Installation not attempted."
            return
        }
        Invoke-CheckedNative -Name $Id -Exe 'winget' -Arguments @('install','--id',$Id,'--exact','--source','winget','--silent','--disable-interactivity','--accept-package-agreements','--accept-source-agreements','--no-upgrade') -Winget
    } catch { Report $Id 'Failed' $_.Exception.Message }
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
    if (-not (Test-Administrator)) {
        Report 'Administrator privileges' 'Failed' 'Open Windows PowerShell as administrator using your intended Windows user account, then rerun the same command. -ConfigOnly does not require elevation.'
        exit (Complete-Setup)
    }
    Report 'Administrator privileges' 'OK'
    if (-not (Initialize-Winget)) { exit (Complete-Setup) }
    Initialize-ProjectDirectories
    $apps = @('Microsoft.PowerShell','Microsoft.WindowsTerminal','JanDeDobbeleer.OhMyPosh')
    if ($Fastfetch) { $apps += 'Fastfetch-cli.Fastfetch' }
    if (-not $SkipApps) {
        $manifest = Get-Content -LiteralPath "$repo\apps.json" -Raw | ConvertFrom-Json
        foreach ($source in $manifest.Sources) { foreach ($package in $source.Packages) { $apps += $package.PackageIdentifier } }
    } else { Report 'apps.json' 'Skipped' '-SkipApps' }
    $installNode = $apps -contains 'CoreyButler.NVMforWindows'
    foreach ($id in ($apps | Select-Object -Unique)) {
        # Docker Desktop uses WSL 2 in this setup. Do not attempt a dependent
        # installation when the WSL package failed to install.
        if ($id -eq 'Docker.DockerDesktop' -and ($results | Where-Object { $_.Item -eq 'Microsoft.WSL' -and $_.Status -eq 'Failed' })) {
            Report $id 'Failed' 'Not attempted because Microsoft.WSL failed; resolve WSL and rerun.'
            continue
        }
        Install-WingetPackage $id
        if ($results[$results.Count - 1].Status -in @('Restart required','Pending')) {
            # Do not allow downstream applications/configuration to run before
            # the package requesting a reboot has finished installing.
            Report 'Remaining setup' 'Pending' 'Restart Windows and rerun the same command; installed packages will be skipped.'
            exit (Complete-Setup)
        }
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
        Initialize-NodeLts
    }
    Install-NerdFont -Package 'Meslo' -Family 'MesloLGL Nerd Font'
    Install-NerdFont -Package 'JetBrainsMono' -Family 'JetBrainsMono NF'
    $pwsh = Find-PowerShell7
    if ($pwsh) {
        foreach ($module in 'Terminal-Icons','PSFzf') {
            Invoke-CheckedNative -Name "Module $module" -Exe $pwsh -Arguments @('-NoProfile','-NonInteractive','-Command',("`$ErrorActionPreference = 'Stop'; if (-not (Get-Module -ListAvailable -Name '{0}')) {{ Install-Module '{0}' -Repository PSGallery -Scope CurrentUser -Force -AcceptLicense -Confirm:`$false }}" -f $module))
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
    else { Set-PowerShell7UserPolicy -PowerShellExe $pwsh }
} else { Report 'Execution policy' 'Skipped' 'Unchanged; opt in with -SetExecutionPolicy if needed' }
Update-SessionPath
foreach ($tool in 'pwsh','oh-my-posh','wezterm','git','fzf','fd','rg','zoxide','yazi','nvim') {
    if (Get-Command $tool -ErrorAction SilentlyContinue) { Report "PATH: $tool" 'OK' }
    elseif ($tool -in @('pwsh','oh-my-posh')) { Report "PATH: $tool" 'Failed' 'Not found; reopen terminal and check' }
    else { Report "PATH: $tool" 'Check' 'Not found; optional tool or PATH refresh needed' }
}
if ($installNode) {
    Invoke-CheckedNative -Name 'Node.js validation' -Exe 'node.exe' -Arguments @('--version')
    # npm.cmd avoids PowerShell execution-policy restrictions on npm.ps1.
    Invoke-CheckedNative -Name 'npm validation' -Exe 'npm.cmd' -Arguments @('--version')
}
exit (Complete-Setup)
