# dotfiles

Windows 11 and Ubuntu on WSL 2 development environments with a shared Tokyo Night Oh My Posh prompt, Nerd Fonts, fuzzy search, smart directory navigation and Yazi. Windows hosts WezTerm and Windows Terminal; Ubuntu uses Zsh. Target releases: Ubuntu 24.04 and 26.04 LTS, on x86-64 or ARM64. Individual Windows apps may not offer ARM64 builds.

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

Install Microsoft App Installer if `winget --version` fails. Clone the repository or extract the trusted ZIP, review the scripts, and open Windows PowerShell as your normal user in the extracted `dotfiles` directory. Individual package installers may request elevation.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 -SetExecutionPolicy
```

Bypass applies to the installer process only. `-SetExecutionPolicy` explicitly sets CurrentUser RemoteSigned in PowerShell 7; omit it to preserve your policy. Organization policies take precedence. The copied profile alone is unblocked, so a trusted ZIP can be used without recursively removing security markings. Close and reopen terminals after installation.

| Option | Purpose |
|---|---|
| `-Fastfetch` | Install Fastfetch as well |
| `-SkipApps` | Install core terminal tools and modules, skip apps.json |
| `-ConfigOnly` | Copy settings only, no package/font/module installation or policy change |
| `-SetExecutionPolicy` | Opt into RemoteSigned for PowerShell 7 |

For an already configured Windows PC:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 -ConfigOnly
```

The installer checks each winget package, skips installed packages, checks native exit codes, and reports failures in a summary. Existing Git configuration and global ignore rules are preserved. Other existing destination files are backed up under `%LOCALAPPDATA%\dotfiles\backups\<timestamp>-<PID>` before replacement; restore individual files from that directory if needed. Windows Terminal settings are replaced as a whole; review them first if you have customized profiles. PowerShell tabs in Windows Terminal open as Administrator (`elevate: true`). OneDrive-managed files can be backed up if accessible; filesystem links and directories are rejected. If a cloud file cannot be read, make it available locally and retry.

A `Restart required` status means installation needs a reboot to finish; `Pending` means reboot and rerun the installer. The summary returns exit code 1 for failures, 2 for pending installations without other failures, and 0 otherwise. If a restart is reported, reboot before checking tools or retrying.

## Apps

`apps.json` is a winget export, so it holds package IDs only (no versions, keys or logins). To install just the apps on a machine:

```powershell
winget import -i .\apps.json --accept-package-agreements --accept-source-agreements --ignore-unavailable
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
- **Node:** NVM for Windows is installed but no Node version is. In a new terminal, run `nvm install lts` then `nvm use lts`. The Node segment in the prompt appears once Node is available.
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

After changing a file on this PC, copy it back into the repo and commit:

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

- **Fonts:** Windows Terminal uses `MesloLGL Nerd Font` and WezTerm uses `JetBrainsMono Nerd Font Mono`. If you see boxes or question marks instead of icons, the font isn't installed or isn't selected in that terminal's config. Re-run `oh-my-posh font install <name>` if needed.
- **Admin tabs:** the PowerShell profile in `settings.json` has `"elevate": true`, so every PowerShell 7 tab opens as Administrator and asks for UAC. Delete that line if you don't want it.
- **Optional tools:** the profile checks for Oh My Posh, Terminal-Icons, PSFzf, fzf, fd, Yazi, zoxide and Ollama before using them. A missing tool won't cause startup errors.
- **WezTerm:** launches `pwsh.exe` by default. The launch menu (`Alt+L`) lists PowerShell 7, Windows PowerShell, CMD, Git Bash (expects Git at `C:\Program Files\Git`) and detected WSL distributions (excluding Docker internal distributions). Entries for Windows tools that are not installed will not work.
- **Ubuntu / Azure Cloud Shell:** the Terminal settings list both. On a PC without WSL, the Ubuntu entry just won't work.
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

## WSL 2 (Ubuntu 24.04 or 26.04 LTS)

Windows and WSL are separate environments. Keep Windows WezTerm, fonts, PowerShell and desktop apps. Both installers copy `shared/devprompt.omp.json` into their respective home directories.

### First-time setup

From Windows PowerShell (administrator if installation requires it):

```powershell
wsl --list --verbose
wsl --list --online
# Example: choose the actual name of a supported release from the list.
wsl --install -d Ubuntu-24.04
```

If you already have Ubuntu 24.04 or 26.04, keep it. For a new distribution, check `wsl --list --online` and choose the desired release. Finish the first-run username/password setup. Open the default distribution with `wsl --cd ~`, or choose its actual name in WezTerm Alt+L (for example, WSL: Ubuntu).

Inside Ubuntu, copy or clone this repository into your Linux home directory, or navigate to the extracted Windows Downloads folder under `/mnt/c/Users/<username>/Downloads/`. The installer resolves paths relative to itself; no permanent checkout is required. For a checkout in your Linux home:

```bash
cd ~/dotfiles
bash install-wsl.sh
zsh
```

To make Zsh permanent, run `chsh -s "$(command -v zsh)"`, exit the shell and open a new WSL tab. To revert, run `chsh -s /bin/bash`. You can try Zsh without changing the default. WezTerm uses native WSL domains; choose a WSL entry from Alt+L to launch in the Linux home directory. Ctrl+V remains paste, not Zsh quoted-insert.

### Installer options and scope

- `bash install-wsl.sh`: install APT CLI tools, Oh My Posh, attempt Yazi and Fastfetch from upstream releases, and copy Linux configuration.
- `bash install-wsl.sh --dev`: additionally install Linux NVM and Node LTS. Does not reuse Windows NVM.
- `bash install-wsl.sh --config-only`: copy configuration only (requires tools already installed).
- Existing Linux configuration is backed up in `~/.local/state/dotfiles/backups/`. Existing Git config and global ignore file are preserved; for a fresh Linux home the repository Git identity is copied. Local shell overrides belong in `~/.config/dotfiles/local.zsh`.
- Downloads use upstream release URLs and are not pinned or checksum-verified except that the NVM installer version is pinned. Review installer before running. APT versions may be older than Windows versions; in particular Yazi may require newer fzf or fd for certain features. If optional install fails, see https://yazi-rs.github.io/docs/installation/ or https://github.com/fastfetch-cli/fastfetch/releases. The installer targets the Linux home directory and does not intentionally change Windows settings. Review any custom symlinked home/config directories before running. Ubuntu package availability and ARM64 application support depend on upstream releases.

### Appearance and commands

The prompt and fzf use Tokyo Night colors. WezTerm uses Catppuccin Mocha and JetBrainsMono Nerd Font Mono. Linux memory statistics refer to WSL, not the entire Windows host. Zsh predictions are inline (not PSReadLine ListView); syntax highlighting and completion are approximate equivalents. Native Linux `file` and `pdftoppm` replace Windows executables. `ll` lists hidden files with icons, `y` changes directories on exit, `z`/`zi` use zoxide, `hl`/`hlm` color piped output, `ol` colors Ollama models (native CLI or Windows executable fallback). Ctrl+T and Ctrl+R are fzf file/history search; use the distribution's fzf integration or a newer fzf release if needed. WezTerm splits and new tabs use the current pane domain. Open WSL from Alt+L, not by typing `wsl.exe` into a PowerShell pane, to keep subsequent splits in Linux. Windows shell launch entries explicitly use the Windows default domain.

### Development tools (optional, install separately)

- Docker Desktop: enable Settings → Resources → WSL Integration for Ubuntu. Do not install a second daemon unless you intentionally want one.
- Ollama: keep your Windows service and models; `ollama.exe list` can work via WSL interoperability if the executable is on PATH. Native Linux installation is optional (https://ollama.com/download/linux).
- k6: use the official Ubuntu installation instructions at https://grafana.com/docs/k6/latest/set-up/install-k6/.
- GitHub Copilot CLI: follow https://docs.github.com/en/copilot/how-tos/set-up/install-copilot-cli and authenticate separately. Do not copy credentials into this repo.
- Playwright: after Node is installed, run `npm ci` and `npx playwright install --with-deps` inside your project. Keep projects under `~/projects`, not `/mnt/c`, when working primarily in Linux.
- VS Code: install the WSL extension on Windows and run `code .` in the Linux project directory.
- Postman Desktop stays on Windows; Linux Postman CLI is optional: https://learning.postman.com/docs/postman-cli/postman-cli-installation/.

### Verify

```bash
printf '%s\n' "$ZSH_VERSION"
command -v oh-my-posh fzf fd rg zoxide yazi nvim pdftoppm eza fastfetch
printf 'success warning failed 42\n' | hl
ll
fastfetch
```

Try Ctrl+T, Ctrl+R, and `y` (quit with `q` and check `pwd`). The WSL installer is separate from `install.ps1`; do not rerun the Windows installer just to set up Linux.

### Updating an existing setup

For an already configured Ubuntu environment, use `bash install-wsl.sh --config-only` (do not combine with `--dev`). Existing configuration is backed up before copying. A missing required tool in final validation yields a nonzero exit; optional Yazi and Fastfetch are reported without failing validation. For a missing required tool, reopen Zsh and check the tool if it is loaded only from your interactive shell. Use `bash install-wsl.sh --dev` if packages or Node LTS are needed. Git attributes enforce LF on Git checkouts, not on arbitrary manual copies; keep shell files LF when editing on Windows.

For an existing Windows installation, use `-ConfigOnly` to install the updated WezTerm and Windows Terminal settings. To update only WezTerm, back up `$HOME\.wezterm.lua` and copy `wezterm/.wezterm.lua` into its place. Open a new native WSL tab via Alt+L to test splits. No need to reinstall Ubuntu.
