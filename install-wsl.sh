#!/usr/bin/env bash
# Ubuntu / WSL2. Run as the normal Linux user, never as root.
set -Eeuo pipefail
repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
config_only=0; dev=0
for arg in "$@"; do
    case "$arg" in
        --config-only) config_only=1 ;;
        --dev) dev=1 ;;
        *) echo "Usage: bash install-wsl.sh [--config-only] [--dev]"; exit 2 ;;
    esac
done
(( ! config_only || ! dev )) || { echo "Choose --config-only or --dev, not both."; exit 2; }
[[ $EUID -ne 0 ]] || { echo 'Run as your normal Ubuntu user, not root.'; exit 1; }
. /etc/os-release
[[ ${ID:-} == ubuntu ]] || { echo 'This installer currently supports Ubuntu only.'; exit 1; }
run_id="$(date +%Y%m%d-%H%M%S)-$$"
backup="$HOME/.local/state/dotfiles/backups/$run_id"
log_dir="$HOME/.local/state/dotfiles/logs"
log_file="$log_dir/install-$run_id.log"
mkdir -p -- "$log_dir"
# Restrict the log file without changing permissions of installed tools/configs.
(umask 077; : > "$log_file")
# Keep both streams visible and write them to the log; never enable shell tracing.
exec 3>&1 4>&2
exec > >(tee -a "$log_file" >&3) 2>&1
log_pid=$!
tmp=''
stage='configuration'
report_error() {
    local code=$1 line=$2 command=$3
    printf 'ERROR: %s failed (line %s, exit %s): %s\n' "$stage" "$line" "$code" "$command" >&2
}
finish() {
    local code=$?
    trap - EXIT ERR
    if [[ -n "$tmp" ]]; then
        rm -rf -- "$tmp" || echo 'WARNING: Could not remove temporary download directory.' >&2
    fi
    if (( code != 0 )); then
        printf 'Setup stopped during %s (exit %s). Review the log and rerun after resolving the problem.\n' "$stage" "$code" >&2
    fi
    printf 'Installation log: %s\n' "$log_file"
    # Close the log pipe and wait for tee to flush before returning the exit code.
    exec 1>&3 2>&4 3>&- 4>&-
    if ! wait "$log_pid"; then
        echo "ERROR: Could not complete installation log: $log_file" >&2
        if (( code == 0 )); then code=1; fi
    fi
    exit "$code"
}
trap 'report_error "$?" "$LINENO" "$BASH_COMMAND"' ERR
trap finish EXIT
printf 'Starting Ubuntu setup (config-only=%s, dev=%s).\nInstallation log: %s\n' "$config_only" "$dev" "$log_file"

apt_install() {
    # Set the frontend for this command only; never change system-wide debconf settings.
    sudo DEBIAN_FRONTEND=noninteractive apt-get install -y "$@"
}
check_apt_packages() {
    local package policy candidate
    local -a missing_packages=()
    for package in "$@"; do
        if ! policy=$(LC_ALL=C apt-cache policy "$package"); then
            printf 'ERROR: APT package lookup failed for %s.\n' "$package" >&2
            return 1
        fi
        candidate=$(awk '$1 == "Candidate:" { print $2; exit }' <<< "$policy")
        if [[ -z "$candidate" || "$candidate" == '(none)' ]]; then
            missing_packages+=("$package")
        fi
    done
    if (( ${#missing_packages[@]} )); then
        printf 'ERROR: Packages without an APT installation candidate:\n' >&2
        printf '  %s\n' "${missing_packages[@]}" >&2
        echo 'Check Ubuntu release, architecture and enabled APT repositories; installation of this package group was not attempted.' >&2
        return 1
    fi
}
copy_config() {
    local src=$1 dst=$2 rel
    mkdir -p -- "$(dirname -- "$dst")"
    if [[ -e "$dst" || -L "$dst" ]]; then
        rel=${dst#"$HOME/"}
        mkdir -p -- "$backup/$(dirname -- "$rel")"
        cp -a -- "$dst" "$backup/$rel"
        # Do not follow existing symlinks into Windows or another checkout.
        [[ ! -L "$dst" ]] || rm -- "$dst"
    fi
    install -m 644 -- "$src" "$dst"
}
mkdir -p "$HOME/.local/bin" "$HOME/.config/dotfiles"
export PATH="$HOME/.local/bin:$HOME/.opencode/bin:$PATH"
# Configure the home directory first, even if package installation later fails.
copy_config "$repo/shared/devprompt.omp.json" "$HOME/devprompt.omp.json"
copy_config "$repo/linux/.zshrc" "$HOME/.zshrc"
copy_config "$repo/linux/highlight.py" "$HOME/.config/dotfiles/highlight.py"
# Preserve existing Git identity, credentials and local overrides.
if [[ ! -e "$HOME/.gitconfig" && ! -L "$HOME/.gitconfig" ]]; then
    copy_config "$repo/git/.gitconfig" "$HOME/.gitconfig"
else
    echo 'Existing ~/.gitconfig preserved; review git/.gitconfig manually.'
fi
if [[ ! -e "$HOME/.gitignore_global" && ! -L "$HOME/.gitignore_global" ]]; then
    copy_config "$repo/git/.gitignore_global" "$HOME/.gitignore_global"
else
    echo 'Existing ~/.gitignore_global preserved; merge repository rules manually if desired.'
fi
echo "Configuration installed. Existing files backed up under $backup (if any)."
if (( ! config_only )); then
    stage='project directories'
    # mkdir -p preserves existing directories and project contents.
    mkdir -p -- "$HOME/projects/"{playwright,k6,devops,postman}
    printf 'Project directories ready under %s/projects (playwright, k6, devops, postman).\n' "$HOME"
    stage='sudo access'
    if ! command -v sudo >/dev/null || ! sudo -v; then
        echo 'ERROR: Sudo access is required to install Ubuntu packages. Use your normal Ubuntu account with sudo privileges, or use --config-only.' >&2
        exit 1
    fi
    stage='APT source refresh'
    sudo apt-get -o APT::Update::Error-Mode=any update
    stage='APT package availability'
    mapfile -t packages < "$repo/linux/packages.txt"
    check_apt_packages "${packages[@]}"
    stage='core APT packages'
    apt_install "${packages[@]}"
    stage='fd compatibility link'
    if ! command -v fd >/dev/null && command -v fdfind >/dev/null && [[ ! -e "$HOME/.local/bin/fd" && ! -L "$HOME/.local/bin/fd" ]]; then
        ln -s "$(command -v fdfind)" "$HOME/.local/bin/fd"
    fi
    stage='temporary download directory'
    tmp=$(mktemp -d)
    stage='Oh My Posh'
    if ! command -v oh-my-posh >/dev/null; then
        curl -fsSL https://ohmyposh.dev/install.sh -o "$tmp/omp.sh"
        bash "$tmp/omp.sh" -d "$HOME/.local/bin"
    fi
    stage='architecture detection'
    arch=$(dpkg --print-architecture)
    case "$arch" in
        amd64) target=x86_64; fastfetch_arch=amd64 ;;
        arm64) target=aarch64; fastfetch_arch=aarch64 ;;
        *) target=''; fastfetch_arch=''; echo "WARNING: upstream binaries unavailable for $arch" >&2 ;;
    esac
    # Optional upstream packages: errors are reported without losing shell setup.
    stage='optional Yazi'
    if [[ -n "$target" ]] && ! command -v yazi >/dev/null; then
        if curl -fsSL "https://github.com/sxyazi/yazi/releases/latest/download/yazi-$target-unknown-linux-gnu.zip" -o "$tmp/yazi.zip" && unzip -q "$tmp/yazi.zip" -d "$tmp/yazi" && install -m 755 "$tmp/yazi/yazi-$target-unknown-linux-gnu/"{yazi,ya} "$HOME/.local/bin/"; then :; else echo 'WARNING: Yazi install failed; see README.' >&2; fi
    fi
    stage='optional Fastfetch'
    if [[ -n "$target" ]] && ! command -v fastfetch >/dev/null; then
        if curl -fsSL "https://github.com/fastfetch-cli/fastfetch/releases/latest/download/fastfetch-linux-$fastfetch_arch.deb" -o "$tmp/fastfetch.deb" && apt_install "$tmp/fastfetch.deb"; then :; else echo 'WARNING: Fastfetch install failed; see README.' >&2; fi
    fi
    if (( dev )); then
        stage='Grafana k6'
        if ! command -v k6 >/dev/null; then
            echo 'Installing Grafana k6...'
            curl -fsSL https://dl.k6.io/key.gpg -o "$tmp/k6-key.asc"
            gpg --dearmor -o "$tmp/k6.gpg" "$tmp/k6-key.asc"
            sudo install -m 0644 "$tmp/k6.gpg" /usr/share/keyrings/k6-archive-keyring.gpg
            echo 'deb [signed-by=/usr/share/keyrings/k6-archive-keyring.gpg] https://dl.k6.io/deb stable main' > "$tmp/k6.list"
            sudo install -m 0644 "$tmp/k6.list" /etc/apt/sources.list.d/k6.list
            sudo apt-get -o APT::Update::Error-Mode=any update
            check_apt_packages k6
            apt_install k6
        fi

        stage='Betterleaks'
        # Install the standalone Betterleaks CLI for all WSL projects.
        if ! command -v betterleaks >/dev/null; then
            echo 'Installing Betterleaks...'
            betterleaks_version=2.0.3
            case "$arch" in
                amd64) betterleaks_arch=x64 ;;
                arm64) betterleaks_arch=arm64 ;;
                *) echo "ERROR: Betterleaks binaries unavailable for $arch" >&2; exit 1 ;;
            esac
            betterleaks_archive="betterleaks_${betterleaks_version}_linux_${betterleaks_arch}.tar.gz"
            betterleaks_url="https://github.com/betterleaks/betterleaks/releases/download/v${betterleaks_version}"
            mkdir -p "$tmp/betterleaks"
            curl -fsSL "$betterleaks_url/$betterleaks_archive" -o "$tmp/betterleaks/$betterleaks_archive"
            curl -fsSL "$betterleaks_url/checksums.txt" -o "$tmp/betterleaks/checksums.txt"
            (
                cd "$tmp/betterleaks"
                awk -v archive="$betterleaks_archive" '$2 == archive { print }' checksums.txt | sha256sum --check
                tar -xzf "$betterleaks_archive" betterleaks
            )
            install -m 755 "$tmp/betterleaks/betterleaks" "$HOME/.local/bin/betterleaks"
        fi

        stage='NVM and Node.js LTS'
        # Pin the NVM installer; Node itself tracks the LTS line.
        if [[ ! -s "$HOME/.nvm/nvm.sh" ]]; then
            curl -fsSL https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.3/install.sh -o "$tmp/nvm.sh"
            PROFILE=/dev/null bash "$tmp/nvm.sh"
        fi
        # NVM is not guaranteed to be nounset-safe.
        set +u
        export NVM_DIR="$HOME/.nvm"
        source "$NVM_DIR/nvm.sh"
        nvm install --lts
        nvm alias default 'lts/*'
        set -u

        stage='OpenCode'
        # Install OpenCode independently of Node/NVM; dotfiles manages PATH.
        if ! command -v opencode >/dev/null; then
            echo 'Installing OpenCode...'
            curl -fsSL https://opencode.ai/v2/install -o "$tmp/opencode.sh"
            bash "$tmp/opencode.sh" --no-modify-path
        fi

        stage='Postman CLI'
        # Install Postman CLI independently of Node/NVM; dotfiles manages PATH.
        if ! command -v postman >/dev/null; then
            echo 'Installing Postman CLI...'
            curl -fsSL https://dl-cli.pstmn.io/install/unix.sh -o "$tmp/postman.sh"
            # Keep upstream installer changes out of global coding-agent instructions.
            CLAUDE_CONFIG_DIR="$tmp/postman-claude" CODEX_HOME="$tmp/postman-codex" \
                sh "$tmp/postman.sh" --prefix "$HOME/.local" --no-modify-path
        fi
    fi
fi
stage='tool validation'
missing=0
printf '\nTool validation (current PATH):\n'
required_tools=(zsh git oh-my-posh fzf fd rg zoxide nvim eza python3 pdftoppm)
optional_tools=(yazi fastfetch)
for tool in "${required_tools[@]}"; do
    if command -v "$tool" >/dev/null; then printf '  OK       %s\n' "$tool"; else printf '  MISSING  %s\n' "$tool"; missing=1; fi
done
for tool in "${optional_tools[@]}"; do
    if command -v "$tool" >/dev/null; then printf '  OK       %s\n' "$tool"; else printf '  OPTIONAL MISSING  %s\n' "$tool"; fi
done
if (( dev )); then
    for tool in node npm k6 opencode postman betterleaks; do
        if command -v "$tool" >/dev/null; then printf '  OK       %s\n' "$tool"; else printf '  MISSING  %s\n' "$tool"; missing=1; fi
    done
fi
echo 'Try: zsh   |   Make default: chsh -s "$(command -v zsh)"'
echo 'Open a fresh WSL session after changing the default shell.'

if (( missing )); then echo "Configuration copied, but some tools are missing; review warnings." >&2; exit 1; fi
