# dotfiles

My Windows setup: PowerShell 7 with an Oh My Posh prompt (folder, Git, Node, memory, clock), Tokyo Night colors, file icons, history predictions, Windows Terminal settings, and a list of apps to install with winget.

## What's in here

```
dotfiles/
├── README.md
├── .gitignore                             # files to keep out of this repo
├── install.ps1
├── apps.json                              # apps to install with winget
├── git/
│   ├── .gitconfig                         # Git name, email, default branch, global ignore path
│   └── .gitignore_global                  # ignore rules applied to every repo on this PC
├── powershell/
│   ├── Microsoft.PowerShell_profile.ps1   # PowerShell 7 profile
│   └── devprompt.omp.json                 # Oh My Posh theme
└── windows-terminal/
    └── settings.json                      # Windows Terminal settings
```

## Set up a new PC

1. Make sure `winget` works (`winget --version`). If not, install "App Installer" from the Microsoft Store.
2. Get this repo (`git clone <your-repo-url> dotfiles`, or download the ZIP and unzip it).
3. Open PowerShell in the `dotfiles` folder and run:

   ```powershell
   powershell -ExecutionPolicy Bypass -File .\install.ps1
   ```

   `Bypass` applies to this one run only. The script sets `RemoteSigned` for your user at the end.
4. Close every terminal window and open **Windows Terminal** again.
5. Restart the PC if Docker Desktop or WSL asks for it.

### Options

| Option | What it does |
|---|---|
| `-Fastfetch` | Also installs Fastfetch |
| `-SkipApps` | Sets up the terminal only and skips everything in `apps.json` |

### What the script does, in order

1. Installs PowerShell 7, Windows Terminal and Oh My Posh with winget
2. Installs the Meslo Nerd Font
3. Installs the Terminal-Icons module for PowerShell 7
4. Copies the prompt theme and the PowerShell profile into place
5. Copies the Windows Terminal settings into place
6. Copies the Git config and global gitignore into your home folder
7. Installs everything in `apps.json`
8. Allows local profile scripts to run

Existing config files are saved as `.bak` before being replaced.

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

- **Node:** NVM for Windows is installed but no Node version is. In a new terminal, run `nvm install lts` then `nvm use lts`. The Node segment in the prompt appears once Node is available.
- **Docker Desktop:** needs WSL 2 and virtualization turned on in BIOS/UEFI. Restart and launch it once to finish setup.
- **Ollama:** models aren't included. Pull them with `ollama pull <model>`.

## Where the files go

| File in this repo | Destination |
|---|---|
| `powershell/devprompt.omp.json` | `%USERPROFILE%\devprompt.omp.json` |
| `powershell/Microsoft.PowerShell_profile.ps1` | the path printed by `$PROFILE` in PowerShell 7 (usually `Documents\PowerShell\`, or inside OneDrive if Documents is redirected) |
| `git/.gitconfig` | `%USERPROFILE%\.gitconfig` |
| `git/.gitignore_global` | `%USERPROFILE%\.gitignore_global` |
| `windows-terminal/settings.json` | `%LOCALAPPDATA%\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json` |

## Updating

After changing a file on this PC, copy it back into the repo and commit:

```powershell
Copy-Item $PROFILE .\powershell\Microsoft.PowerShell_profile.ps1
Copy-Item "$HOME\devprompt.omp.json" .\powershell\devprompt.omp.json
Copy-Item "$HOME\.gitconfig" .\git\.gitconfig
Copy-Item "$HOME\.gitignore_global" .\git\.gitignore_global
# Windows Terminal: Ctrl+Shift+, opens settings.json
```

On another PC: `git pull`, then run `.\install.ps1` again (add `-SkipApps` to only refresh the terminal setup).

## Notes

- **Font:** the terminal profile uses `MesloLGL Nerd Font`. If you see boxes or question marks instead of icons, the font isn't installed or isn't selected in the profile.
- **Admin tabs:** the PowerShell profile in `settings.json` has `"elevate": true`, so every PowerShell 7 tab opens as Administrator and asks for UAC. Delete that line if you don't want it.
- **Optional tools:** the profile checks for Oh My Posh, Terminal-Icons and Ollama before using them. A missing tool won't cause startup errors.
- **Ubuntu / Azure Cloud Shell:** the Terminal settings list both. On a PC without WSL, the Ubuntu entry just won't work.
- **Helper commands in the profile:** `ll`, `..`, `...`, `ol` (colored `ollama list`), `hl` / `hlm` (highlight errors, warnings and numbers in piped output).
- **Git config:** your name, email, `main` as the default branch for new repos, and `core.excludesfile` pointing at `~/.gitignore_global`.
- **Gitignore files:** `.gitignore` in this repo keeps backups, secrets, keys and PowerShell history out of it. `git/.gitignore_global` covers OS and editor junk in every repo. Project-generated files (`node_modules/`, `test-results/`, `playwright-report/`) still belong in each project's own `.gitignore`.
- **Don't commit secrets.** Keep tokens and API keys out of the profile, and never commit PowerShell's history file (`ConsoleHost_history.txt`).

## Useful checks

```powershell
$PSVersionTable.PSVersion     # should be 7.x
Get-Command oh-my-posh        # confirms Oh My Posh is on PATH
oh-my-posh --version
```
