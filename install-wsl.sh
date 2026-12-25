#!/usr/bin/env bash
# Ubuntu / WSL2. Run as the normal Linux user, never as root.
set -euo pipefail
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
backup="$HOME/.local/state/dotfiles/backups/$(date +%Y%m%d-%H%M%S)-$$"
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
    sudo apt-get update
    mapfile -t packages < "$repo/linux/packages.txt"
    sudo apt-get install -y "${packages[@]}"
    if ! command -v fd >/dev/null && command -v fdfind >/dev/null && [[ ! -e "$HOME/.local/bin/fd" && ! -L "$HOME/.local/bin/fd" ]]; then
        ln -s "$(command -v fdfind)" "$HOME/.local/bin/fd"
    fi
    tmp=$(mktemp -d)
    trap 'rm -rf -- "$tmp"' EXIT
    if ! command -v oh-my-posh >/dev/null; then
        curl -fsSL https://ohmyposh.dev/install.sh -o "$tmp/omp.sh"
        bash "$tmp/omp.sh" -d "$HOME/.local/bin"
    fi
    arch=$(dpkg --print-architecture)
    case "$arch" in
        amd64) target=x86_64; fastfetch_arch=amd64 ;;
        arm64) target=aarch64; fastfetch_arch=aarch64 ;;
        *) target=''; fastfetch_arch=''; echo "WARNING: upstream binaries unavailable for $arch" >&2 ;;
    esac
    # Optional upstream packages: errors are reported without losing shell setup.
    if [[ -n "$target" ]] && ! command -v yazi >/dev/null; then
        if curl -fsSL "https://github.com/sxyazi/yazi/releases/latest/download/yazi-$target-unknown-linux-gnu.zip" -o "$tmp/yazi.zip" && unzip -q "$tmp/yazi.zip" -d "$tmp/yazi" && install -m 755 "$tmp/yazi/yazi-$target-unknown-linux-gnu/"{yazi,ya} "$HOME/.local/bin/"; then :; else echo 'WARNING: Yazi install failed; see README.' >&2; fi
    fi
    if [[ -n "$target" ]] && ! command -v fastfetch >/dev/null; then
        if curl -fsSL "https://github.com/fastfetch-cli/fastfetch/releases/latest/download/fastfetch-linux-$fastfetch_arch.deb" -o "$tmp/fastfetch.deb" && sudo apt-get install -y "$tmp/fastfetch.deb"; then :; else echo 'WARNING: Fastfetch install failed; see README.' >&2; fi
    fi
    if (( dev )); then
        if ! command -v k6 >/dev/null; then
            echo 'Installing Grafana k6...'
            curl -fsSL https://dl.k6.io/key.gpg -o "$tmp/k6-key.asc"
            gpg --dearmor -o "$tmp/k6.gpg" "$tmp/k6-key.asc"
            sudo install -m 0644 "$tmp/k6.gpg" /usr/share/keyrings/k6-archive-keyring.gpg
            echo 'deb [signed-by=/usr/share/keyrings/k6-archive-keyring.gpg] https://dl.k6.io/deb stable main' > "$tmp/k6.list"
            sudo install -m 0644 "$tmp/k6.list" /etc/apt/sources.list.d/k6.list
            sudo apt-get update
            sudo apt-get install -y k6
        fi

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

        # Install OpenCode independently of Node/NVM; dotfiles manages PATH.
        if ! command -v opencode >/dev/null; then
            echo 'Installing OpenCode...'
            curl -fsSL https://opencode.ai/v2/install -o "$tmp/opencode.sh"
            bash "$tmp/opencode.sh" --no-modify-path
        fi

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
