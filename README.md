# dotfiles

Windows 11 and Ubuntu on WSL 2 development environments with a shared Tokyo Night Oh My Posh prompt, Nerd Fonts, fuzzy search, smart directory navigation and Yazi. Windows hosts WezTerm and Windows Terminal; Ubuntu uses Zsh. Target environment: Ubuntu on WSL 2, on x86-64 or ARM64. The installer accepts any Ubuntu release; 24.04 and 26.04 LTS are the original target releases, and package compatibility on other releases is not guaranteed. Individual Windows apps may not offer ARM64 builds.

## Repository layout

```text
dotfiles/
├── .gitattributes
├── .gitignore
├── README.md
├── apps.json
├── install.ps1
├── install-wsl.sh
├── git/
│   ├── .gitconfig
│   └── .gitignore_global
├── powershell/
│   └── Microsoft.PowerShell_profile.ps1
├── shared/
│   └── devprompt.omp.json
├── linux/
│   ├── .zshrc
│   ├── packages.txt
│   └── highlight.py
├── windows-terminal/
│   └── settings.json
└── wezterm/
    └── .wezterm.lua
```

## Windows installation

Install or update Microsoft App Installer if `winget --version` fails. Clone the repository or extract the trusted ZIP and review the scripts. For a full installation, open **Windows PowerShell as administrator** using the same Windows account that will use the development environment, then change to the extracted `dotfiles` directory. Do not enter credentials for a different administrator account: user-scoped apps, fonts and settings would then target that account. Regular terminal tabs do not need to be elevated after setup.

The installer checks elevation before attempting package installation, initializes and probes the WinGet community source with source agreement acceptance, and stops with a diagnostic if WinGet is unavailable or the source is not ready. A separate manual app installation should not be needed to accept agreements. If the check fails, open Microsoft App Installer/ensure it is updated, check your internet connection and review the log before retrying.

The command below accepts WinGet source and application license agreements on your behalf and requests silent, non-interactive package installation. Review the package list and applicable agreements before running it. Third-party installers can still have exceptions; first-run application configuration is not automated.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 -SetExecutionPolicy
```

Bypass applies to the installer process only. `-SetExecutionPolicy` explicitly sets CurrentUser RemoteSigned in PowerShell 7; omit it to preserve your policy. Organization policies take precedence. The copied profile alone is unblocked, so a trusted ZIP can be used without recursively removing security markings. Close and reopen terminals after installation.

| Option | Purpose |
|---|---|
| `-Fastfetch` | Install Fastfetch as well |
| `-SkipApps` | Install core terminal tools and modules, skip apps.json and Node.js setup |
| `-ConfigOnly` | Copy settings only, no package/font/module installation or policy change |
| `-SetExecutionPolicy` | Opt into RemoteSigned for PowerShell 7 |

For an already configured Windows PC, run the following from a regular, non-elevated PowerShell session:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 -ConfigOnly
```

The installer checks each WinGet package using the community source, skips installed packages without upgrading them, and distinguishes a package not being found from an unexpected lookup failure. It checks native exit codes and reports failures in a summary. If WSL package installation fails, Docker Desktop is not attempted until the issue is resolved. Existing Git configuration and global ignore rules are preserved. Other existing destination files are backed up under `%LOCALAPPDATA%\dotfiles\backups\<timestamp>-<PID>` before replacement; restore individual files from that directory if needed. Windows Terminal settings are replaced as a whole; review them first if you have customized profiles. PowerShell tabs in Windows Terminal open without elevation by default (`elevate: false`); use an elevated terminal only when needed. OneDrive-managed files can be backed up if accessible; filesystem links and directories are rejected. If a cloud file cannot be read, make it available locally and retry.

PowerShell installation uses winget's default package type (which can be MSIX). The installer checks `pwsh.exe` on PATH and the standard WindowsApps execution alias and MSI locations, then verifies that PowerShell can launch before installing modules or setting the execution policy. If PowerShell is not found, reopen the terminal and check that its app execution alias is enabled, then rerun the installer.

A `Restart required` or `Pending` status pauses installation before any remaining packages, Node setup, fonts, modules or configuration copy. The installer does not request an automatic reboot. Restart Windows and run the same installer command again as administrator; completed packages will be skipped. The summary returns exit code 1 for failures (including a failed preflight), 2 if a restart is required without other failures, and 0 when setup completes successfully. If both a failure and a reboot are reported, review the log and reboot before retrying.

Each run writes a timestamped text log under `%LOCALAPPDATA%\dotfiles\logs\install-<timestamp>-<PID>.log`. The console prints its exact location. The log includes native command output, exit codes, package lookup results and the final status of each attempted step. WinGet's own diagnostic logs are also available via `winget --open-logs`.

### Project directories

The full Windows installer (including `-SkipApps`) creates the following directories under the intended Windows user's home directory (`$HOME\projects`). The standard and `--dev` Ubuntu installers create the same layout under the normal Linux user's home (`~/projects`):

```text
projects/
├── playwright/
├── k6/
├── devops/
└── postman/
```

Only missing directories are created. Existing directories and project files are not replaced or modified. Configuration-only modes do not create project directories. Keep native Windows and WSL project workspaces separate.

### Fresh Windows PC checklist

- [ ] Windows Update completed; any existing pending restarts resolved.
- [ ] Microsoft App Installer is installed and `winget --version` works.
- [ ] Hardware virtualization is enabled for WSL 2 and Docker Desktop.
- [ ] Trusted repository checkout/ZIP reviewed; full installer launched as administrator under the intended account.
- [ ] Any requested reboot completed and the same installer rerun until the summary succeeds.
- [ ] New terminal opened; app/tool versions and the profile verified.
- [ ] Windows project directories exist under `$HOME\projects`.
- [ ] WSL distribution installed/initialized separately and Docker Desktop first-run setup completed if needed.

## Apps

`apps.json` is a WinGet export, so it holds package IDs only (no versions, keys or logins). Prefer the full installer for a new PC. To install just the apps on a machine, run the following in elevated PowerShell under the intended account (this import does not enforce all of the full installer's silent-install and reboot handling):

```powershell
winget import -i .\apps.json --accept-package-agreements --accept-source-agreements --disable-interactivity --no-upgrade --ignore-unavailable
```

`--ignore-unavailable` skips any package winget can't find instead of stopping.

To refresh the list from this PC:

```powershell
winget export -o apps.json
```

The raw export also includes Windows runtimes (VC++ Redistributables, WindowsAppRuntime, UI.Xaml, VCLibs), Edge and OneDrive. They're left out of the committed file because apps pull in what they need and Windows ships the rest. Remove those lines again after exporting.

After the first run:

- **Command-line tools:** `apps.json` includes fzf, fd, ripgrep, zoxide, Yazi, Poppler (`pdftoppm`), Neovim and WezTerm. The profile only activates each one if it's installed, so a missing tool won't cause errors. Open a **new** terminal so the new PATH entries are picked up.
- **zoxide:** it starts empty and learns the folders you visit. Use `cd` normally for a while, then `z <part-of-name>` to jump (`zi` for an interactive picker).
- **Yazi:** type `y` to open it. When you quit, PowerShell changes to the folder you were browsing. Yazi uses `file.exe` from Git for Windows, and the profile points to it automatically. PDF previews in Yazi use `pdftoppm` from Poppler. If PDFs don't preview, check that `Get-Command pdftoppm` finds it in a new terminal.
- **fzf / PSFzf:** `Ctrl+T` fuzzy-finds files, `Ctrl+R` fuzzy-searches history.
- **Node:** The full Windows installer installs NVM for Windows and, if `node.exe` is not on PATH, installs and activates Node.js LTS using `nvm install lts` and `nvm use lts`. Existing active Node.js versions are preserved; the installer validates Node and npm without upgrading them. `-SkipApps` and `-ConfigOnly` do not run Node setup or validation. If NVM needs a restart, reboot and rerun the full installer. If activation fails, review the installation log and confirm that the installer was elevated under the intended Windows account. If needed, run `nvm use lts` in an elevated PowerShell session under that account. Verify in a fresh terminal with `node --version` and `npm --version`. The Node segment in the prompt appears once Node is available.
- **Docker Desktop:** needs WSL 2 and virtualization turned on in BIOS/UEFI. Restart and launch it once to finish setup.
- **Ollama:** models aren't included. Pull them with `ollama pull <model>`.

## Where the files go

| File in this repo | Destination |
|---|---|
| `shared/devprompt.omp.json` | `%USERPROFILE%\devprompt.omp.json` |
| `powershell/Microsoft.PowerShell_profile.ps1` | the path printed by `$PROFILE` in PowerShell 7 (usually `Documents\PowerShell\`, or inside OneDrive if Documents is redirected) |
| `git/.gitconfig` | `%USERPROFILE%\.gitconfig` |
| `git/.gitignore_global` | `%USERPROFILE%\.gitignore_global` |
| `windows-terminal/settings.json` | `%LOCALAPPDATA%\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json` |
| `wezterm/.wezterm.lua` | `%USERPROFILE%\.wezterm.lua` |

## Updating

Before changing or copying files into the repository, run `git status` and `git pull --ff-only` from a clean checkout. After changing a file on this PC, copy it back into the repo and commit:

```powershell
Copy-Item $PROFILE .\powershell\Microsoft.PowerShell_profile.ps1
Copy-Item "$HOME\devprompt.omp.json" .\shared\devprompt.omp.json
Copy-Item "$HOME\.gitconfig" .\git\.gitconfig
Copy-Item "$HOME\.gitignore_global" .\git\.gitignore_global
Copy-Item "$HOME\.wezterm.lua" .\wezterm\.wezterm.lua
# Windows Terminal: Ctrl+Shift+, opens settings.json
```

On another PC, pull the repository and run the installer with `-ConfigOnly` to refresh settings only.

## Notes

- **Fonts:** Windows Terminal and WezTerm both use `MesloLGL Nerd Font` at size 14. The full installer checks `MesloLGL Nerd Font` and `JetBrainsMono NF` through the Windows system font collection in a fresh Windows PowerShell process. It checks the regular typeface and a Powerline glyph, skips installation if the required family is usable, and rechecks after installing missing or unusable fonts. Each font installation result is separate from its validation result. A `Check` status is a warning (not an installation failure): the Windows font collection may need a restart, or the probe may have failed. A successful font probe does not guarantee rendering in an already-running terminal. `-ConfigOnly` does not install or validate fonts.
  - If icons are missing or Windows Terminal falls back to Consolas, restart Windows and reopen the terminal. Check **Settings > Personalization > Fonts** and the terminal's font selector for the exact family name.
  - If the font is still unavailable, run `oh-my-posh font install meslo` (or `jetbrainsmono`) in a normal, non-elevated PowerShell session to install for the current user, then restart the terminal. If needed, install the matching font manually from [Nerd Fonts](https://www.nerdfonts.com/font-downloads). Review the installation log if validation continues to fail.
- **Admin tabs:** the PowerShell profile in `settings.json` has `"elevate": false`, so normal PowerShell tabs do not request administrator privileges. Open a separate elevated terminal when required.
- **Optional tools:** the profile checks for Oh My Posh, Terminal-Icons, PSFzf, fzf, fd, Yazi, zoxide and Ollama before using them. A missing tool won't cause startup errors.
- **WezTerm:** prefers an installed Ubuntu WSL distribution as its default domain, otherwise launches `pwsh.exe`. The launch menu (`Alt+L`) lists PowerShell 7, Windows PowerShell, CMD, Git Bash (expects Git at `C:\Program Files\Git`) and detected WSL distributions (excluding Docker internal distributions). Entries for Windows tools that are not installed will not work.
- **WSL / Azure Cloud Shell:** Windows Terminal includes a generic `WSL` profile that launches the default installed distribution in its Linux home directory (`wsl.exe --cd ~`), without depending on automatic discovery or a hardcoded Ubuntu name. Check the default distribution using `wsl --list --verbose` (marked with `*`). Windows Terminal may also automatically discover distribution-specific profiles. Azure Cloud Shell remains in the settings. The generic WSL profile requires an installed WSL distribution.
- **Helper commands in the profile:** `ll`, `..`, `...`, `ol` (colored `ollama list`), `y` (Yazi, keeps the folder you ended in), `z` / `zi` (zoxide), `hl` / `hlm` (highlight errors, warnings and numbers in piped output).
- **Git config:** your name, email, `main` as the default branch for new repos, and `core.excludesfile` pointing at `~/.gitignore_global`.
- **Gitignore files:** `.gitignore` in this repo keeps backups, secrets, keys and PowerShell history out of it. `git/.gitignore_global` covers OS and editor junk in every repo. Project-generated files (`node_modules/`, `test-results/`, `playwright-report/`) still belong in each project's own `.gitignore`.
- **Don't commit secrets.** Keep tokens and API keys out of the profile, and never commit PowerShell's history file (`ConsoleHost_history.txt`).

## Useful checks

```powershell
$PSVersionTable.PSVersion     # should be 7.x
Get-Command oh-my-posh        # confirms Oh My Posh is on PATH
oh-my-posh --version
```

## WSL 2 (Ubuntu)

Windows and WSL are separate environments. Keep Windows WezTerm, fonts, PowerShell and desktop apps. Both installers copy `shared/devprompt.omp.json` into their respective home directories.

### First-time setup

Installing the `Microsoft.WSL` package via the Windows installer is not the same as enabling all WSL 2 prerequisites or installing and initializing Ubuntu. For first-time WSL setup, open Windows PowerShell **as administrator** under the intended Windows account. If WSL or a distribution requires a restart, restart before continuing:

```powershell
wsl --list --verbose
wsl --list --online
# Example: choose the actual name of an Ubuntu release from the list.
wsl --install -d Ubuntu-24.04
```

If you already have Ubuntu, keep it. For a new distribution, check `wsl --list --online` and choose the desired release. Finish the interactive first-run username/password setup (this is intentionally not automated). Open the default distribution with `wsl --cd ~`, or choose its actual name in WezTerm Alt+L (for example, WSL: Ubuntu).

Inside Ubuntu, copy or clone this repository into your Linux home directory, or navigate to the extracted Windows Downloads folder under `/mnt/c/Users/<username>/Downloads/`. The installer resolves paths relative to itself; no permanent checkout is required. For a fresh checkout in your Linux home (skip cloning if the repository is already present):

```bash
sudo apt update
sudo apt install -y git
cd ~
git clone https://github.com/fkhan313/dotfiles.git
cd ~/dotfiles
bash install-wsl.sh --dev
zsh
```

Omit `--dev` if you do not need Node.js, NVM, k6, OpenCode, Postman CLI or Betterleaks. Run the Bash installer as your normal Ubuntu user, **not** with `sudo bash` and not as root. It validates sudo access before the package-installation stage and uses sudo only for system-level operations. Enter your Ubuntu password when requested; sudo authentication can expire during a long run.

To make Zsh permanent, run `chsh -s "$(command -v zsh)"`, exit the shell and open a new WSL tab. To revert, run `chsh -s /bin/bash`. You can try Zsh without changing the default. WezTerm uses native WSL domains; choose a WSL entry from Alt+L to launch in the Linux home directory. Ctrl+V remains paste, not Zsh quoted-insert.

### Installer options and scope

- `bash install-wsl.sh`: copy Linux configuration first, create project directories, then install APT CLI tools and Oh My Posh and attempt Yazi and Fastfetch from upstream releases.
- `bash install-wsl.sh --dev`: install Linux NVM, Node LTS, Grafana k6, OpenCode, Postman CLI and Betterleaks. Windows NVM is independent. If k6 is missing, the installer adds [Grafana’s signed APT repository](https://grafana.com/docs/k6/latest/set-up/install-k6/) so Ubuntu can install and update k6. If OpenCode is not on PATH, the installer downloads and runs the [official OpenCode v2 installer](https://opencode.ai/docs/) without modifying shell configuration. OpenCode is installed to `~/.opencode/bin`, which the managed Zsh configuration adds to PATH independently of NVM. Update it with `opencode upgrade`. If `postman` is not on PATH, the [official Postman CLI installer](https://learning.postman.com/docs/postman-cli/postman-cli-installation/) installs it under `~/.local`, independently of NVM and without changing shell startup files. The script isolates upstream coding-agent instruction changes in the temporary installer directory. Update Postman CLI with `postman update`. Betterleaks is installed from the [official v2.0.3 release](https://github.com/betterleaks/betterleaks/releases/tag/v2.0.3) into `~/.local/bin` after checking the archive against the release SHA-256 checksums. Existing installations on PATH are preserved; to update, review the newer upstream release and replace the binary through a trusted installation method.
- `bash install-wsl.sh --config-only`: copy configuration only (requires tools already installed). No project directories, sudo validation or APT commands.
- Configuration is copied before package installation, so an unhandled sudo, package or download failure leaves the managed configuration in place. Before installing the core packages, the script refreshes APT sources (repository refresh errors are fatal) and checks each package in `linux/packages.txt` for an installation candidate. If any are missing, the bulk installation is not attempted; review the named packages and your Ubuntu release, architecture and enabled repositories. The k6 candidate is checked after its signed repository is configured.
- APT installations use `-y` and `DEBIAN_FRONTEND=noninteractive` only for the individual installation commands. This requests default answers to package configuration questions without changing debconf settings system-wide. Sudo authentication, prompts outside debconf (including third-party installer behavior), first-run Ubuntu setup and shell changes are not bypassed.
- Required setup failures produce a nonzero exit with the failed stage and, for command errors, the line and exit code. Optional Yazi and Fastfetch failures still warn and continue. Fix the cause and rerun the same installer command (with `--dev` if needed). Existing managed configuration is backed up on each run.
- A timestamped log is saved in `~/.local/state/dotfiles/logs/install-<timestamp>-<PID>.log` for each run that passes argument, normal-user and Ubuntu checks. The console prints the exact path and displays both output streams. Logs can contain local paths and diagnostic information; review before sharing. The installer does not trace shell commands or store sudo passwords.
- Existing Linux configuration is backed up in `~/.local/state/dotfiles/backups/`. Existing Git config and global ignore file are preserved; for a fresh Linux home the repository Git identity is copied. Local shell overrides belong in `~/.config/dotfiles/local.zsh`.
- Downloads use upstream release URLs and are generally not pinned or checksum-verified. The NVM installer version is pinned; Betterleaks is pinned and its archive is checksum-verified against the upstream release manifest. Review installer before running. APT versions may be older than Windows versions; in particular Yazi may require newer fzf or fd for certain features. If optional install fails, see https://yazi-rs.github.io/docs/installation/ or https://github.com/fastfetch-cli/fastfetch/releases. The installer targets the Linux home directory and does not intentionally change Windows settings. Review any custom symlinked home/config directories before running. Ubuntu package availability and ARM64 application support depend on upstream releases.

To find the latest installer log:

```bash
ls -lt ~/.local/state/dotfiles/logs/
```

### Appearance and commands

The prompt and fzf use Tokyo Night colors. WezTerm uses Catppuccin Mocha and MesloLGL Nerd Font. Linux memory statistics refer to WSL, not the entire Windows host. Zsh predictions are inline (not PSReadLine ListView); syntax highlighting and completion are approximate equivalents. Native Linux `file` and `pdftoppm` replace Windows executables. `ll` lists hidden files with icons, `y` changes directories on exit, `z`/`zi` use zoxide, `hl`/`hlm` color piped output, `ol` colors Ollama models (native CLI or Windows executable fallback). Ctrl+T and Ctrl+R are fzf file/history search; use the distribution's fzf integration or a newer fzf release if needed. WezTerm splits and new tabs use the current pane domain. Open WSL from Alt+L, not by typing `wsl.exe` into a PowerShell pane, to keep subsequent splits in Linux. Windows shell launch entries explicitly use the Windows default domain.

### Post-installation: WSL development environment

Complete these steps after running the WSL installer and configuring Zsh. They are manual integration steps; neither installer configures VS Code extensions or Docker Desktop integration.

#### WezTerm — native WSL integration

If the installed Windows WezTerm configuration is older than the repository version, open Windows PowerShell in the Windows dotfiles repository and update it:

```powershell
Copy-Item "$HOME\.wezterm.lua" "$HOME\.wezterm.lua.$(Get-Date -Format yyyyMMdd-HHmmss).bak"
Copy-Item .\wezterm\.wezterm.lua "$HOME\.wezterm.lua" -Force
```

The first command assumes an existing configuration; skip it if the file does not exist. Alternatively, use the Windows installer with `-ConfigOnly` to refresh all managed Windows configuration files.

Close and reopen WezTerm, press Alt+L, and choose the native WSL entry (for example, `WSL: Ubuntu`). Run `pwd` inside Ubuntu; the expected starting directory is your Linux home (`/home/<username>`). Test your new-tab and split-pane shortcuts from that WSL tab; new panes should remain in Ubuntu and normally inherit the current Linux directory. Launching `wsl.exe` inside a PowerShell pane does not provide the same native-domain behavior.

#### Linux project directory

Keep projects that use Linux Git, Node.js, Playwright or Linux containers in Ubuntu's native filesystem rather than `/mnt/c`. This generally improves file I/O and file-watcher performance and provides native Linux permissions.

The standard and development installers create the four project directories automatically. To create them manually if needed, run inside Ubuntu:

```bash
mkdir -p ~/projects/{playwright,k6,devops,postman}
cd ~/projects
pwd
```

Clone or create project repositories here. To open the current Linux directory in Windows File Explorer, run `explorer.exe .`, or browse `\\wsl.localhost\Ubuntu\home\<username>\projects` (substitute the actual distribution and username). Avoid editing Linux files through the distribution's underlying virtual disk or AppData storage.

#### VS Code — WSL integration

Keep VS Code installed on Windows; a separate Linux desktop installation is not needed.

1. Open Windows VS Code, press Ctrl+Shift+X and install **WSL** by Microsoft, or run the following in Windows PowerShell:

   ```powershell
   code --install-extension ms-vscode-remote.remote-wsl
   ```

2. Open Ubuntu and launch a Linux project:

   ```bash
   cd ~/projects
   code .
   ```

   On the first connection, VS Code automatically installs its server inside Ubuntu. For an individual project, run `code .` from that project's directory instead.

3. Verify that the remote indicator at the bottom-left of VS Code displays `WSL: Ubuntu` (or your actual distribution name).
4. Open the integrated terminal and verify the Linux environment:

   ```bash
   pwd
   echo "$SHELL"
   ps -p $$ -o comm=
   node --version
   git --version
   ```

   The project path should be under `/home/<username>/projects`, the shell should be Zsh if configured as the default, and Node should be available if the installer was run with `--dev`.
5. In the Extensions panel, use **Install in WSL: Ubuntu** for development extensions as needed. Examples include Playwright Test for VSCode, ESLint, Prettier, GitHub Copilot, GitLens, Python, Container Tools, YAML and Extension Pack for Java. UI-only extensions generally stay on Windows.

To match the WezTerm terminal font and shell, open the Command Palette (Ctrl+Shift+P) in the WSL-connected window and choose **Preferences: Open Remote Settings (JSON)**. Merge these optional settings into the existing JSON object:

```json
{
    "terminal.integrated.fontFamily": "MesloLGL Nerd Font",
    "terminal.integrated.fontSize": 14,
    "terminal.integrated.defaultProfile.linux": "zsh",
    "terminal.integrated.cursorBlinking": true
}
```

The Windows Nerd Font must already be installed. Zsh and Oh My Posh provide the prompt; VS Code's theme controls the terminal background and palette. To return to a Windows workspace, choose **WSL: Close Remote Connection** from the Command Palette (or **File → Close Remote Connection**).

Official documentation: [Developing in WSL](https://code.visualstudio.com/docs/remote/wsl).

#### Docker Desktop — enable WSL 2 integration

Docker Desktop runs on Windows and provides Docker access inside Ubuntu through WSL integration. Installing Docker Desktop on Windows alone does not guarantee that integration is enabled for the desired distribution.

1. Launch Docker Desktop on Windows.
2. Open **Settings → General**.
3. Enable **Use the WSL 2 based engine**, if the option is available.
4. Navigate to **Settings → Resources → WSL Integration**.
5. Enable **Integration with my default WSL distro** if Ubuntu is the default distribution, or explicitly enable the toggle for the Ubuntu distribution you want to use.
6. Select **Apply & Restart** (or **Apply**, if shown). If WSL Integration is not visible, check that Docker Desktop is in Linux containers mode.

With Docker Desktop running, open Ubuntu and verify both the CLI and the engine connection:

```bash
docker --version
docker compose version
docker info
docker ps
docker run --rm hello-world
```

The final command pulls and runs a small test image; `Hello from Docker!` confirms that Docker can run containers. Internet access is needed if the image is not cached.

Do not install a separate Docker Engine inside Ubuntu when using Docker Desktop integration. Keep Docker-based Linux projects under `~/projects`. After reinstalling Ubuntu or adding a distribution, check its integration toggle again. If `docker` is missing or cannot connect to the engine, verify that Docker Desktop is running and integration is enabled for the correct distribution, then reopen Ubuntu.

Official documentation: [Docker Desktop WSL 2 integration](https://docs.docker.com/desktop/features/wsl/).

### Development tools (optional, install separately)

- Ollama: keep your Windows service and models; `ollama.exe list` can work via WSL interoperability if the executable is on PATH. Native Linux installation is optional (https://ollama.com/download/linux).
- GitHub Copilot CLI: follow https://docs.github.com/en/copilot/how-tos/set-up/install-copilot-cli and authenticate separately. Do not copy credentials into this repo.
- Playwright: after Node is installed, run `npm ci` and `npx playwright install --with-deps` inside your project. Keep projects under `~/projects`, not `/mnt/c`, when working primarily in Linux.
- Postman Desktop stays on Windows; Postman CLI is installed in Ubuntu with `--dev`. Verify with `postman --version` and run an exported collection with `postman collection run collection.json`. See https://learning.postman.com/docs/postman-cli/postman-cli-installation/.

### Betterleaks — secret scanning with `--dev`

Betterleaks is available to all projects in this Ubuntu user account. It does not require Node, Go, Docker or a project-specific package installation. From a repository directory:

```bash
betterleaks --version
betterleaks git . --analyze=false --validate=false  # scan committed Git history
betterleaks fs . --analyze=false --validate=false   # scan files on disk, including uncommitted files
```

Credential validation and analysis are disabled by default in v2.0.3; explicitly setting `--analyze=false --validate=false` also overrides any corresponding environment variables. For local targets this prevents credential validation or analysis requests to providers. Treat findings as sensitive and revoke or rotate exposed credentials; removing a secret from a working file does not erase it from Git history. Installing the CLI alone does not configure project-specific pre-commit hooks or CI.

### Verify

```bash
printf '%s\n' "$ZSH_VERSION"
command -v oh-my-posh fzf fd rg zoxide yazi nvim pdftoppm eza fastfetch
printf 'success warning failed 42\n' | hl
ll
fastfetch
```

Try Ctrl+T, Ctrl+R, and `y` (quit with `q` and check `pwd`). The WSL installer is separate from `install.ps1`; do not rerun the Windows installer just to set up Linux.

### Post-installation checklist

- [ ] Ubuntu is running on WSL 2 (`wsl --list --verbose` from Windows).
- [ ] If you used `--dev`, run `node --version`, `npm --version`, `k6 version`, `opencode --version`, `postman --version` and `betterleaks --version` in Ubuntu and confirm each prints a version.
- [ ] WSL installer completed; required tools are available and any optional missing tools are understood.
- [ ] Zsh is the default shell and Oh My Posh, icons and custom commands work.
- [ ] WezTerm launches a native WSL tab in the Linux home; splits and new tabs stay in Linux.
- [ ] Linux project directories (`~/projects/{playwright,k6,devops,postman}`) exist.
- [ ] GitHub CLI is installed (`gh --version`).
- [ ] GitHub authentication is configured (`gh auth login`, `gh auth setup-git`) and verified (`gh auth status`).
- [ ] VS Code WSL extension is installed and a Linux project opens with the WSL remote indicator.
- [ ] Required VS Code development extensions are installed in WSL; terminal font and shell are configured if desired.
- [ ] Docker Desktop uses the WSL 2 engine and integration is enabled for Ubuntu, if Docker is needed.
- [ ] `docker compose version`, `docker ps` and the `hello-world` container succeed, if Docker is needed.

### Updating an existing setup

For an already configured Ubuntu environment, use `bash install-wsl.sh --config-only` (do not combine with `--dev`). Existing configuration is backed up before copying. A missing required tool in final validation yields a nonzero exit; optional Yazi and Fastfetch are reported without failing validation. For a missing required tool, reopen Zsh and check the tool if it is loaded only from your interactive shell. Use `bash install-wsl.sh --dev` if development packages (including Node LTS, k6, OpenCode, Postman CLI or Betterleaks) are needed. Git attributes enforce LF on Git checkouts, not on arbitrary manual copies; keep shell files LF when editing on Windows.

For an existing Windows installation, use `-ConfigOnly` to install the updated WezTerm and Windows Terminal settings. To update only WezTerm, back up `$HOME\.wezterm.lua` and copy `wezterm/.wezterm.lua` into its place. Open a new native WSL tab via Alt+L to test splits. No need to reinstall Ubuntu.
