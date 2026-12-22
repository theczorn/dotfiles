#!/usr/bin/env bash
# bootstrap.sh — one-shot, safe-to-repeat setup for CachyOS / Arch (and macOS later).
#
# What it does, in order:
#   1. Installs the packages in packages/*.txt (or the Brewfile on a Mac).
#   2. Downloads the zsh plugin manager (zinit).
#   3. Moves any existing files that would be replaced into ~/.dotfiles-backup/<time>/.
#   4. Links every config into place with GNU Stow.
#   5. Finishes setup: default shell, git + delta, Claude Code, pi, llama.cpp
#      service, Code - OSS extensions, wallpapers, command-not-found database.
#
# Usage:
#   ./bootstrap.sh                    # everything
#   ./bootstrap.sh --no-packages      # skip installing packages (links + setup only)
#   ./bootstrap.sh --packages-only    # only install packages
#   ./bootstrap.sh --macos | --arch   # override platform detection
#   ./bootstrap.sh -h | --help
 
# Run it, don't source it: sourced, `set -e` and `exit` would act on your own
# interactive shell, and the next failing command would close your terminal.
[[ "${BASH_SOURCE[0]:-}" == "$0" ]] || { echo "Run bootstrap.sh, don't source it: ./bootstrap.sh" >&2; return 1; }
 
set -euo pipefail
 
# ---------------------------------------------------------------------------
# Constants & helpers
# ---------------------------------------------------------------------------
 
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_REAL="$(cd "$REPO_DIR" && pwd -P)"   # same folder with links resolved, to compare with readlink -f
cd "$REPO_DIR"
 
# Stow packages: one folder each in this repo.
COMMON=(zsh starship atuin bat git lazygit kitty nano claude)
MACOS_ONLY=()
LINUX_ONLY=(code pi llama yay hyprland waybar rofi swaync swayosd theme wlogout wireplumber)
 
BACKUP_DIR="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
 
if [[ -t 1 ]]; then
    BLUE='\033[1;34m'; GREEN='\033[1;32m'; YELLOW='\033[1;33m'
    RED='\033[1;31m'; DIM='\033[2m'; RESET='\033[0m'
else
    BLUE=''; GREEN=''; YELLOW=''; RED=''; DIM=''; RESET=''
fi
 
print_section() { printf "\n${BLUE}== %s ==${RESET}\n" "$1"; }
print_info()    { printf "${DIM}  • %s${RESET}\n" "$1"; }
print_success() { printf "${GREEN}  ✓ %s${RESET}\n" "$1"; }
print_warning() { printf "${YELLOW}  ! %s${RESET}\n" "$1"; }
print_error()   { printf "${RED}  ✗ %s${RESET}\n" "$1" >&2; }
print_skip()    { printf "${DIM}  ⊘ %s${RESET}\n" "$1"; }
 
command_exists() { command -v "$1" >/dev/null 2>&1; }
 
# Read a list file: drop comments (whole-line and trailing) and blank lines.
read_manifest() {
    local file="$1"
    [[ -f "$file" ]] || return 0
    sed -e 's/#.*//' -e 's/[[:space:]]*$//' -e 's/^[[:space:]]*//' "$file" | grep -v '^$' || true
}
 
# Package lists may mark a line with "# skip-if: <command>": the package is
# skipped when that command already exists (an app you installed another way,
# such as building llama.cpp yourself). Prints "package<TAB>command".
read_package_entries() {
    local file="$1" line pkg cmd
    [[ -f "$file" ]] || return 0
    while IFS= read -r line || [[ -n "$line" ]]; do
        pkg="${line%%#*}"
        pkg="${pkg//[[:space:]]/}"
        [[ -z "$pkg" ]] && continue
        cmd=""
        if [[ "$line" =~ \#[[:space:]]*skip-if:[[:space:]]*([^[:space:]]+) ]]; then
            cmd="${BASH_REMATCH[1]}"
        fi
        printf '%s\t%s\n' "$pkg" "$cmd"
    done < "$file"
}
 
# ---------------------------------------------------------------------------
# Arguments
# ---------------------------------------------------------------------------
 
OS_OVERRIDE=""
SKIP_PACKAGES=0
PACKAGES_ONLY=0
 
usage() {
    sed -n '2,17p' "$0" | sed 's/^# \{0,1\}//'
    exit "${1:-0}"
}
 
while [[ $# -gt 0 ]]; do
    case "$1" in
        --macos)         OS_OVERRIDE="macos" ;;
        --arch)          OS_OVERRIDE="arch" ;;
        --no-packages)   SKIP_PACKAGES=1 ;;
        --packages-only) PACKAGES_ONLY=1 ;;
        -h|--help)       usage 0 ;;
        *)               print_error "Unknown option: $1"; usage 1 ;;
    esac
    shift
done
 
# ---------------------------------------------------------------------------
# Platform detection
# ---------------------------------------------------------------------------
 
detect_os() {
    if [[ -n "$OS_OVERRIDE" ]]; then
        echo "$OS_OVERRIDE"; return
    fi
    case "$(uname -s)" in
        Darwin) echo "macos"; return ;;
        Linux)  ;;
        *) print_error "Unsupported OS: $(uname -s)"; exit 1 ;;
    esac
    if [[ -r /etc/os-release ]]; then
        # shellcheck disable=SC1091
        . /etc/os-release
        local id="${ID:-}${ID_LIKE:+ ${ID_LIKE}}"
        case " $id " in
            *cachyos*|*arch*|*manjaro*|*endeavouros*) echo "arch"; return ;;
        esac
    fi
    print_error "This setup supports CachyOS/Arch and macOS. Use --arch if this is an Arch-based system."
    exit 1
}
 
OS="$(detect_os)"
 
if [[ "$REPO_DIR" != "$HOME/dotfiles" ]]; then
    print_warning "This repo is at $REPO_DIR. update-all expects it at ~/dotfiles."
    print_info "Move it there if you want update-all to pull new changes automatically."
fi
 
# ---------------------------------------------------------------------------
# Prerequisites
# ---------------------------------------------------------------------------
 
# Homebrew is "healthy" only if it can actually run.
brew_healthy() { command_exists brew && brew config >/dev/null 2>&1; }
 
adopt_brew_prefix() {
    local prefix
    for prefix in /opt/homebrew /usr/local; do
        [[ -x "$prefix/bin/brew" ]] || continue
        "$prefix/bin/brew" config >/dev/null 2>&1 || continue
        eval "$("$prefix/bin/brew" shellenv)" || true
        if brew_healthy; then
            print_info "Using Homebrew at $prefix."
            return 0
        fi
    done
    return 1
}
 
ensure_prereqs_macos() {
    print_section "Prerequisites (macOS)"
    if adopt_brew_prefix || brew_healthy; then
        print_skip "Homebrew already installed."
    else
        print_info "Installing Homebrew..."
        /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
        adopt_brew_prefix || brew_healthy || { print_error "Homebrew install failed; see https://brew.sh"; exit 1; }
    fi
    brew install stow git jq
}
 
ensure_prereqs_arch() {
    print_section "Prerequisites (CachyOS / Arch)"
    sudo pacman -S --needed --noconfirm base-devel git stow jq
    if ! command_exists yay; then
        print_info "Building yay (AUR helper) from the AUR..."
        local tmp; tmp="$(mktemp -d)"
        git clone https://aur.archlinux.org/yay.git "$tmp/yay"
        (cd "$tmp/yay" && makepkg -si --noconfirm)
        rm -rf "$tmp"
        print_success "yay installed."
    else
        print_skip "yay already installed."
    fi
}
 
require_git_and_stow() {
    local missing=""
    git  --version >/dev/null 2>&1 || missing="git"
    stow --version >/dev/null 2>&1 || missing="${missing:+$missing }stow"
    jq   --version >/dev/null 2>&1 || missing="${missing:+$missing }jq"
    [[ -z "$missing" ]] && return 0
    print_error "Required tool(s) missing: $missing"
    case "$OS" in
        macos) print_info "brew install $missing" ;;
        arch)  print_info "sudo pacman -S --needed $missing" ;;
    esac
    exit 1
}
 
# ---------------------------------------------------------------------------
# Packages
# ---------------------------------------------------------------------------
 
install_packages_macos() {
    print_section "Installing packages (Brewfile)"
    brew bundle install --file="$REPO_DIR/Brewfile"
}
 
# Install official-repo packages with pacman and the rest with yay, safely:
# - already installed (or provided by something installed): left alone
# - "# skip-if: <command>" and that command exists: left alone
# - not in the repos: tried in the AUR; in neither: skipped with a warning
# - a package that conflicts with something you already have is NOT forced:
#   pacman/yay answer "no" to removing your existing package, that one package
#   is reported, and the rest still install.
PKG_NEW=() PKG_PRESENT=() PKG_HAVE_CMD=() PKG_FAILED=() PKG_MISSING=()
 
# Install a list of packages: all at once, or one at a time if that fails.
install_batch() {
    local tool="$1"; shift
    (( $# > 0 )) || return 0
    local runner=(yay)
    [[ "$tool" == "pacman" ]] && runner=(sudo pacman)
    if "${runner[@]}" -S --needed --noconfirm "$@"; then
        PKG_NEW+=("$@")
        return 0
    fi
    print_warning "Installing those together failed (usually a clash with an app you already have)."
    print_info "Retrying one at a time so the others still install..."
    local p
    for p in "$@"; do
        if "${runner[@]}" -S --needed --noconfirm "$p"; then
            PKG_NEW+=("$p")
        else
            PKG_FAILED+=("$p")
        fi
    done
    return 0
}
 
install_packages_arch() {
    print_section "Installing packages (pacman + yay)"
    local pkg cmd list repo=() aur=() aur_ok=()
 
    for list in arch aur; do
        while IFS=$'\t' read -r pkg cmd; do
            [[ -z "$pkg" ]] && continue
            if [[ -n "$cmd" ]] && command_exists "$cmd"; then
                PKG_HAVE_CMD+=("$pkg ($cmd)")
            elif pacman -T "$pkg" >/dev/null 2>&1; then
                PKG_PRESENT+=("$pkg")
            elif [[ "$list" == "arch" ]] && { pacman -Si "$pkg" >/dev/null 2>&1 || pacman -Sg "$pkg" >/dev/null 2>&1; }; then
                repo+=("$pkg")
            else
                aur+=("$pkg")
            fi
        done < <(read_package_entries "$REPO_DIR/packages/$list.txt")
    done
 
    install_batch pacman ${repo[@]+"${repo[@]}"}
 
    for pkg in ${aur[@]+"${aur[@]}"}; do
        if yay -Si "$pkg" >/dev/null 2>&1; then
            aur_ok+=("$pkg")
        else
            PKG_MISSING+=("$pkg")
        fi
    done
    install_batch yay ${aur_ok[@]+"${aur_ok[@]}"}
 
    # Packages already here as another package's dependency stay that way unless marked,
    # so `pacman -Rns` or orphan cleanup can remove them later.
    if (( ${#PKG_PRESENT[@]} > 0 )); then
        local deps=()
        mapfile -t deps < <(pacman -Qqd "${PKG_PRESENT[@]}" 2>/dev/null || true)
        if (( ${#deps[@]} > 0 )); then
            sudo pacman -D --asexplicit "${deps[@]}" >/dev/null \
                && print_success "Marked as explicitly installed: ${deps[*]}"
        fi
    fi
 
    print_section "Package summary"
    print_success "Newly installed: ${#PKG_NEW[@]}"
    print_skip "Already installed: ${#PKG_PRESENT[@]}"
    if (( ${#PKG_HAVE_CMD[@]} > 0 )); then
        print_skip "Kept your own copy instead of installing: ${PKG_HAVE_CMD[*]}"
    fi
    if (( ${#PKG_FAILED[@]} > 0 )); then
        print_warning "Couldn't install (your existing apps were left untouched): ${PKG_FAILED[*]}"
        print_info "To see why, run: yay -S <name>   (it will name the clashing package)"
    fi
    if (( ${#PKG_MISSING[@]} > 0 )); then
        print_warning "Not found in the repos or the AUR, skipped: ${PKG_MISSING[*]}"
        print_info "The name may have changed: yay -Ss <name>, then fix packages/*.txt"
    fi
    return 0
}
 
install_flatpak_apps() {
    command_exists flatpak || { print_skip "flatpak not installed — skipping Flatpak apps."; return; }
    local pkgs=()
    mapfile -t pkgs < <(read_manifest "$REPO_DIR/packages/flatpak.txt")
    (( ${#pkgs[@]} > 0 )) || return 0
    print_section "Installing Flatpak apps (flathub)"
    flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo
    flatpak install -y flathub "${pkgs[@]}"
    return 0
}
 
# ---------------------------------------------------------------------------
# zsh plugin manager
# ---------------------------------------------------------------------------
 
bootstrap_zinit() {
    local zinit_home="${XDG_DATA_HOME:-$HOME/.local/share}/zinit/zinit.git"
    if [[ ! -d "$zinit_home/.git" ]]; then
        print_info "Downloading zinit..."
        mkdir -p "$(dirname "$zinit_home")"
        git clone --depth 1 https://github.com/zdharma-continuum/zinit.git "$zinit_home"
        print_success "zinit downloaded."
    else
        print_skip "zinit already downloaded."
    fi
}
 
# ---------------------------------------------------------------------------
# Stow (with backups)
# ---------------------------------------------------------------------------
 
# Before linking a package, make room for it without losing anything:
# - a file already linked to this repo: left alone
# - a real file with the same contents as the repo's: removed (nothing to keep)
# - any other file or link in the way (for example the .zshrc CachyOS creates,
#   or a copy an app wrote over one of our links): moved to ~/.dotfiles-backup/
# If a folder on the way is itself a link to somewhere else (another dotfiles
# manager, another drive), nothing is touched and the package is skipped.
# If a folder on the way is a link INTO this repo (a "folded" link from a plain
# `stow <pkg>` run), the files behind it are the repo's own: they are never
# compared, moved or deleted, and stow --restow --no-folding unfolds the link.
# What gets moved or removed is recorded so restore_package can undo it.
PREP_MOVED=() PREP_REMOVED=()
 
prepare_package() {
    local pkg="$1" src rel target dir real
    PREP_MOVED=() PREP_REMOVED=()
    while IFS= read -r -d '' src; do
        rel="${src#"$REPO_DIR/$pkg/"}"
        target="$HOME/$rel"
 
        dir="$(dirname "$target")"
        while [[ "$dir" != "$HOME" && "$dir" != "/" ]]; do
            if [[ -L "$dir" && "$(readlink -f "$dir")" != "$REPO_REAL"/* ]]; then
                print_warning "$pkg: ${dir/#$HOME/~} is a link to $(readlink -f "$dir"); not touching it."
                print_info "Skipping $pkg. Remove or move that link, then run this script again."
                return 1
            fi
            dir="$(dirname "$dir")"
        done
 
        [[ -e "$target" || -L "$target" ]] || continue
        real="$(readlink -f -- "$target")"
        # Already resolves to this repo file: its own link, or a folded folder link
        # into this package. Comparing and deleting it would delete the repo's copy.
        if [[ "$real" == "$(readlink -f -- "$src")" ]]; then
            continue
        fi
        # A real file elsewhere in the repo (a folded link from another package):
        # it belongs to the repo, so stop rather than move it out.
        if [[ ! -L "$target" && "$real" == "$REPO_REAL"/* ]]; then
            print_warning "$pkg: ~/$rel leads into this repo (${real/#$HOME/~}) through a folder link."
            print_info "Skipping $pkg. Replace that folder link with a real folder, then run this script again."
            return 1
        fi
        if [[ -f "$target" && ! -L "$target" ]] && cmp -s "$target" "$src"; then
            rm -f "$target"
            PREP_REMOVED+=("$rel")
            continue
        fi
        mkdir -p "$BACKUP_DIR/$(dirname "$rel")"
        mv "$target" "$BACKUP_DIR/$rel"
        PREP_MOVED+=("$rel")
        print_warning "Moved your existing ~/$rel to ${BACKUP_DIR/#$HOME/~}/"
    done < <(find "$REPO_DIR/$pkg" \( -type f -o -type l \) -print0)
    return 0
}
 
# After a failed stow, undo prepare_package for that package so you're never left
# with neither your old file nor a link (no ~/.zshrc means zsh's first-run menu in
# every terminal; no Hyprland config means no keybinds): moved files go back, and
# removed duplicates are copied back from the repo.
restore_package() {
    local pkg="$1" rel target
    for rel in ${PREP_MOVED[@]+"${PREP_MOVED[@]}"}; do
        target="$HOME/$rel"
        if [[ -L "$target" && "$(readlink -f -- "$target")" == "$(readlink -f -- "$REPO_DIR/$pkg/$rel")" ]]; then
            rm -f -- "$target"      # a link stow made before it gave up
        fi
        if [[ -e "$target" || -L "$target" ]]; then
            print_warning "Left ~/$rel as it is; your old copy is still in ${BACKUP_DIR/#$HOME/~}/"
            continue
        fi
        mkdir -p "$(dirname "$target")"
        mv -- "$BACKUP_DIR/$rel" "$target" && print_info "Put back your ~/$rel"
    done
    for rel in ${PREP_REMOVED[@]+"${PREP_REMOVED[@]}"}; do
        target="$HOME/$rel"
        [[ -e "$target" || -L "$target" ]] && continue
        mkdir -p "$(dirname "$target")"
        cp -p -- "$REPO_DIR/$pkg/$rel" "$target" && print_info "Put back ~/$rel"
    done
    return 0
}
 
stow_package() {
    local pkg="$1" err
    if [[ ! -d "$REPO_DIR/$pkg" ]]; then
        print_warning "Package '$pkg' not found — skipping."
        return 0
    fi
    prepare_package "$pkg" || return 0
    err="$(mktemp)"
    if stow --restow --no-folding --target="$HOME" --dir="$REPO_DIR" "$pkg" 2>"$err"; then
        print_success "linked: $pkg"
    else
        print_error "stow failed for $pkg:"
        sed 's/^/      /' "$err" >&2
        restore_package "$pkg"
    fi
    rm -f "$err"
    return 0
}
 
stow_packages() {
    print_section "Linking configs into place (stow)"
    local pkg
    for pkg in "${COMMON[@]}"; do stow_package "$pkg"; done
    case "$OS" in
        macos) for pkg in ${MACOS_ONLY[@]+"${MACOS_ONLY[@]}"}; do stow_package "$pkg"; done ;;
        arch)  for pkg in "${LINUX_ONLY[@]}"; do stow_package "$pkg"; done ;;
    esac
}
 
# ---------------------------------------------------------------------------
# Finishing steps
# ---------------------------------------------------------------------------
 
set_default_shell() {
    local zsh_path
    zsh_path="$(command -v zsh || true)"
    [[ -n "$zsh_path" ]] || { print_warning "zsh not installed — default shell unchanged."; return; }
    # Ask the system for your login shell ($SHELL can be stale until you log out).
    local current=""
    if command_exists getent; then
        current="$(getent passwd "$(id -un)" | cut -d: -f7)"
    elif command_exists dscl; then
        current="$(dscl . -read "$HOME" UserShell 2>/dev/null | awk '{print $2}')"
    fi
    current="${current:-${SHELL:-}}"
    if [[ "$(basename "$current")" == "zsh" ]]; then
        print_skip "zsh is already your default shell."
        return 0
    fi
    print_info "Making zsh your default shell (asks for your password)..."
    if chsh -s "$zsh_path"; then
        print_success "Default shell is now zsh (takes effect at your next login)."
    else
        print_warning "Couldn't change the shell. Run: chsh -s $zsh_path"
    fi
    return 0
}
 
setup_git_delta() {
    local inc="$HOME/.config/git/delta.gitconfig"
    if grep -qxF "$inc" < <(git config --global --get-all include.path 2>/dev/null); then
        print_skip "git already uses delta."
    else
        git config --global --add include.path "$inc"
        print_success "git now shows diffs through delta."
    fi
    if ! git config --global user.name >/dev/null 2>&1; then
        print_info "No git name/email yet. When you're ready:"
        print_info "  git config --global user.name \"Your Name\""
        print_info "  git config --global user.email \"you@example.com\""
    fi
    return 0
}
 
post_stow() {
    print_section "Finishing setup"
 
    chmod +x "$REPO_DIR"/zsh/.scripts/*.sh "$REPO_DIR"/claude/.claude/*.sh \
        "$REPO_DIR"/claude/.claude/hook-scripts/*.sh "$REPO_DIR"/llama/.local/bin/* \
        "$REPO_DIR"/hyprland/.config/hypr/scripts/*.sh "$REPO_DIR"/waybar/.config/waybar/scripts/*.sh \
        "$REPO_DIR"/rofi/.config/rofi/scripts/*.sh "$REPO_DIR"/theme/.local/bin/* 2>/dev/null || true
 
    set_default_shell
    setup_git_delta
 
    # bat: rebuild its cache so the theme setting is picked up
    if command_exists bat; then
        bat cache --build >/dev/null 2>&1 && print_success "bat cache rebuilt."
    fi
 
    # atuin: import existing zsh history once
    if command_exists atuin && [[ -f "$HOME/.zsh_history" ]]; then
        local count
        count="$(atuin history list 2>/dev/null | wc -l | tr -d ' ')"
        if [[ "${count:-0}" -lt 5 ]]; then
            atuin import auto >/dev/null 2>&1 || true
            print_success "atuin imported your existing history."
        fi
    fi
 
    setup_claude_code
    if [[ "$OS" == "arch" ]]; then
        setup_pi
        setup_llama
        setup_code_extensions
        setup_wallpapers
        setup_theme
        setup_linux_services
    fi
    return 0
}
 
setup_claude_code() {
    if ! command_exists claude && [[ ! -x "$HOME/.local/bin/claude" ]]; then
        print_info "Installing Claude Code (official installer)..."
        if curl -fsSL https://claude.ai/install.sh | bash; then
            print_success "Claude Code installed. Run 'claude' to sign in."
        else
            print_warning "Claude Code install failed. Retry later: curl -fsSL https://claude.ai/install.sh | bash"
        fi
    else
        print_skip "Claude Code already installed."
    fi
 
    # Wire the status line and desktop notifications into Claude Code's own
    # settings file (Claude writes to that file, so it isn't linked from the repo).
    local cs="$HOME/.claude/settings.json"
    mkdir -p "$HOME/.claude"
    [[ -f "$cs" ]] || echo '{}' > "$cs"
    jq '
      .statusLine //= {"type": "command", "command": "~/.claude/statusline.sh"}
      # re-run on a timer too, so wallpaper colors show without a new message
      | .statusLine.refreshInterval //= 5
      | .hooks.Notification //= [{"hooks": [{"type": "command", "command": "~/.claude/hook-scripts/notification.sh"}]}]
    ' "$cs" > "$cs.tmp" && mv "$cs.tmp" "$cs"
    print_success "Claude Code status line and notifications set."
    return 0
}
 
setup_pi() {
    local ps="$HOME/.pi/agent/settings.json"
    mkdir -p "$HOME/.pi/agent"
    [[ -f "$ps" ]] || echo '{}' > "$ps"
    # "wallpaper" is gruvbox-dark recolored by theme-sync
    jq '.theme = "wallpaper" | .hideThinkingBlock = true' "$ps" > "$ps.tmp" && mv "$ps.tmp" "$ps"
    print_success "pi theme set to follow the wallpaper, thinking text hidden (Ctrl+T shows it)."
    return 0
}
 
setup_llama() {
    "$HOME/.local/bin/llama-pi-sync" || print_warning "llama-pi-sync failed (see message above)."
    if command_exists systemctl && systemctl --user daemon-reload 2>/dev/null; then
        systemctl --user enable llama-server.service >/dev/null 2>&1 \
            && print_success "llama-server service enabled (starts at login once a model is set)."
    else
        print_warning "No systemd user session here; enable later: systemctl --user enable llama-server"
    fi
    return 0
}
 
setup_code_extensions() {
    command_exists code || { print_skip "Code - OSS not installed — skipping extensions."; return; }
    local ext
    while IFS= read -r ext; do
        [[ -z "$ext" ]] && continue
        code --install-extension "$ext" >/dev/null 2>&1 \
            && print_success "Code - OSS extension: $ext" \
            || print_warning "Couldn't install Code - OSS extension $ext"
    done < <(read_manifest "$REPO_DIR/packages/code-extensions.txt")
    return 0
}
 
setup_wallpapers() {
    local target="$HOME/Pictures/wallpapers"
    mkdir -p "$HOME/Pictures"
    if [[ -L "$target" || ! -e "$target" ]]; then
        ln -sfn "$REPO_DIR/wallpapers" "$target"
        print_success "$target points at the repo's wallpapers folder."
    else
        print_skip "$target already exists as a real folder; left alone."
    fi
    return 0
}
 
setup_theme() {
    # Writes every app's color file from the current palette (Gruvbox until the
    # first wallpaper change). Rewrites nothing when the files are already current.
    "$HOME/.local/bin/theme-sync" && print_success "Theme color files are up to date."
    return 0
}

setup_linux_services() {
    # command-not-found needs pkgfile's database
    if command_exists pkgfile; then
        sudo pkgfile --update >/dev/null 2>&1 && print_success "pkgfile database updated."
        sudo systemctl enable --now pkgfile-update.timer >/dev/null 2>&1 || true
    fi
    # One ssh-agent per login (Hyprland's settings point SSH_AUTH_SOCK at it)
    if command_exists systemctl; then
        local unit
        for unit in ssh-agent.socket ssh-agent.service; do
            if grep -q "^$unit" < <(systemctl --user list-unit-files "$unit" 2>/dev/null); then
                systemctl --user enable "$unit" >/dev/null 2>&1 && print_success "ssh-agent enabled ($unit)."
                break
            fi
        done
        # Hyprland's top bar, notifications, idle/lock manager and admin-password
        # pop-up run as services of the uwsm Hyprland session only. Their own
        # "enable" would hook them to graphical-session.target, which Plasma
        # starts too, so they would also appear in KDE.
        systemctl --user daemon-reload 2>/dev/null || true
        systemctl --user add-wants wayland-session-xdg-autostart@hyprland.desktop.target \
            waybar.service swaync.service swayosd.service hypridle.service hyprpolkitagent.service \
            >/dev/null 2>&1 && print_success "Hyprland session services attached (uwsm)."
        # Plasma's wallpaper (including its slideshow) recolors the apps too.
        systemctl --user add-wants plasma-workspace.target theme-plasma.service \
            >/dev/null 2>&1 && print_success "Plasma wallpaper colors attached."
    fi
    return 0
}
 
# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------
 
print_section "Dotfiles setup — platform: $OS"
 
if (( SKIP_PACKAGES == 0 )); then
    case "$OS" in
        macos) ensure_prereqs_macos; install_packages_macos ;;
        arch)  ensure_prereqs_arch;  install_packages_arch; install_flatpak_apps ;;
    esac
else
    print_skip "Skipping package install (--no-packages)."
fi
 
if (( PACKAGES_ONLY == 1 )); then
    print_section "Done (--packages-only)"
    exit 0
fi
 
require_git_and_stow
 
print_section "zsh plugin manager"
bootstrap_zinit
 
stow_packages
post_stow
 
print_section "Done"
print_info "Log out and back in (or reboot) so zsh becomes your shell."
print_info "Run tools/cleanup.sh only after that fresh login."
print_info "At the login screen, pick 'Hyprland (uwsm-managed)' to try the tiled desktop, or 'Plasma' for KDE."
print_info "Your llama.cpp model is still a placeholder: see ~/.config/llama-server/llama-server.env"
 