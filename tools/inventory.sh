#!/usr/bin/env bash
# inventory.sh — list what's installed on this CachyOS/Arch machine.
#
# READ-ONLY: it changes nothing, installs nothing and needs no password.
# It writes one text report to your home folder, for example
#   ~/inventory-20261215-1700.txt
# Look it over, then share it to get help spotting duplicates and leftovers.
#
# What's in the report: system basics (OS, kernel, graphics card, desktops),
# installed packages with size and source, apps that do the same job,
# how this machine compares with ~/dotfiles/packages, apps installed outside
# pacman, enabled background services, and the biggest caches.
# What's NOT in it: file contents, passwords, browser data, or your files.
#
# Usage:  bash ~/dotfiles/tools/inventory.sh

set -uo pipefail
export LC_ALL=C

OUT="$HOME/inventory-$(date +%Y%m%d-%H%M).txt"
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." 2>/dev/null && pwd)"
[[ -d "$REPO_DIR/packages" ]] || REPO_DIR="$HOME/dotfiles"

have() { command -v "$1" >/dev/null 2>&1; }
# Lay a list out in columns when `column` is available.
cols() { if have column; then column -c 100; else cat; fi; }
section() { printf '\n==================== %s ====================\n' "$1"; }
tilde() { sed "s#$HOME#~#g"; }

command -v pacman >/dev/null || { echo "This script is for CachyOS/Arch (pacman not found)."; exit 1; }

# Which repository each installed package came from (cachyos*, core, extra…);
# anything missing from this map was installed from the AUR or by hand.
declare -A REPO_OF=()
while read -r repo name _ flag; do
    [[ "$flag" == "[installed"* ]] && REPO_OF[$name]="$repo"
done < <(pacman -Sl 2>/dev/null)

# Print "name<TAB>repo<TAB>size<TAB>description" for the given packages, biggest first.
package_table() {
    (( $# > 0 )) || { echo "  (none)"; return; }
    pacman -Qi "$@" 2>/dev/null | awk -v FS=' : ' '
        /^Name/            { name=$2 }
        /^Installed Size/  { split($2, a, " "); n=a[1]; u=a[2]
                             m=(u=="KiB")?1024:(u=="MiB")?1048576:(u=="GiB")?1073741824:1
                             bytes=n*m; size=$2 }
        /^Description/     { desc=substr($2, 1, 70) }
        /^$/ && name != ""  { printf "%d\t%s\t%s\t%s\n", bytes, name, size, desc; name="" }
    ' | sort -t$'\t' -k1,1nr | while IFS=$'\t' read -r _ name size desc; do
        printf '  %-34s %-14s %10s  %s\n' "$name" "${REPO_OF[$name]:-AUR/manual}" "$size" "$desc"
    done
}

{
echo "Machine inventory — $(date '+%Y-%m-%d %H:%M')"
echo "Read-only report from dotfiles/tools/inventory.sh. Home folder shown as ~."

section "System"
# shellcheck disable=SC1091
. /etc/os-release 2>/dev/null && echo "OS:            ${PRETTY_NAME:-unknown}"
echo "Kernel:        $(uname -r)"
echo "Login shell:   $(getent passwd "$(id -un)" | cut -d: -f7)"
echo "Desktop now:   ${XDG_CURRENT_DESKTOP:-unknown} (${XDG_SESSION_TYPE:-?})"
sessions=()
for f in /usr/share/wayland-sessions/*.desktop /usr/share/xsessions/*.desktop; do
    [[ -e "$f" ]] && sessions+=("$(basename "$f" .desktop)")
done
echo "Login options: ${sessions[*]:-none found}"
have free && echo "Memory:        $(free -h | awk '/^Mem:/ {print $2 " total, " $7 " available"}')"
echo "Disk (/):      $(df -h / | awk 'NR==2 {print $3 " used of " $2 ", " $4 " free"}')"
if have lspci; then
    echo "Graphics:"
    lspci -k 2>/dev/null | grep -A3 -E 'VGA|3D controller' | grep -E 'VGA|3D|driver in use' | sed 's/^/  /'
fi

section "Kernels and graphics drivers"
pacman -Qq | grep -E '^linux($|-)|nvidia|^mesa$|^vulkan-|^lib32-nvidia|^chwd' | sed 's/^/  /'

section "Package counts"
echo "  Everything installed:          $(pacman -Qq | wc -l)"
echo "  You (or the installer) chose:  $(pacman -Qeq | wc -l)"
echo "  Top-level (nothing needs it):  $(pacman -Qetq | wc -l)"
echo "  From the AUR or by hand:       $(pacman -Qmq | wc -l)"
echo "  Orphans (no longer needed):    $(pacman -Qdtq | wc -l)"

section "Top-level apps: chosen, and nothing else needs them (biggest first)"
echo "  These are the usual candidates for removal. Columns: name, source, size, description."
mapfile -t TOP < <(pacman -Qetq)
package_table "${TOP[@]}"

section "Chosen, but other packages depend on them (names only)"
comm -23 <(pacman -Qeq | sort) <(pacman -Qetq | sort) | cols | sed 's/^/  /'

section "From the AUR or installed by hand"
pacman -Qm | sed 's/^/  /'

section "Orphans: installed as a dependency, now needed by nothing"
mapfile -t ORPH < <(pacman -Qdtq)
package_table "${ORPH[@]}"

section "Apps that do the same job (2+ installed = overlap)"
while IFS='|' read -r label pkgs; do
    found=()
    for p in $pkgs; do pacman -Qq "$p" >/dev/null 2>&1 && found+=("$p"); done
    (( ${#found[@]} == 0 )) && continue
    mark="  "; (( ${#found[@]} > 1 )) && mark="**"
    printf '%s %-26s %s\n' "$mark" "$label" "${found[*]}"
done <<'CATEGORIES'
Shells|bash zsh fish nushell
Shell setups|cachyos-zsh-config cachyos-fish-config oh-my-zsh-git zsh-theme-powerlevel10k starship
Terminals|konsole kitty alacritty ghostty foot wezterm xterm gnome-terminal yakuake
Simple text editors|nano vim gvim micro kate kwrite gedit gnome-text-editor
Code editors|code visual-studio-code-bin vscodium vscodium-bin zed cursor-bin neovim helix
File managers|dolphin nautilus thunar pcmanfm-qt nemo yazi ranger
App launchers|rofi rofi-wayland wofi fuzzel walker
Notifications|swaync mako dunst
Screenshots|spectacle hyprshot grim flameshot
System monitors|plasma-systemmonitor btop htop bottom gnome-system-monitor
AUR helpers|yay paru pamac-aur
Software stores / GUIs|discover octopi pamac-aur shelly cachyos-package-installer
Web browsers|firefox chromium google-chrome brave-bin librewolf zen-browser-bin vivaldi
Wi-Fi managers|networkmanager iwd connman impala
Audio servers|pipewire pipewire-pulse pulseaudio
Local AI|ollama ollama-cuda llama.cpp llama.cpp-cuda llama.cpp-vulkan llama.cpp-cuda-git lmstudio
Wallpaper tools|awww swww hyprpaper swaybg
Lock / idle|hyprlock hypridle swaylock swayidle
Clipboard history|cliphist clipman copyq
Volume / brightness pop-ups|swayosd swayosd-git
Office suites|libreoffice-fresh libreoffice-still onlyoffice-bin
Media players|vlc mpv haruna celluloid
Firewall tools|ufw firewalld
Snapshot tools|snapper timeshift btrfs-assistant grub-btrfs
CATEGORIES

section "Compared with your dotfiles package lists"
if [[ -d "$REPO_DIR/packages" ]]; then
    for list in arch aur; do
        f="$REPO_DIR/packages/$list.txt"; [[ -f "$f" ]] || continue
        echo "  -- $list.txt"
        while IFS= read -r line; do
            pkg="${line%%#*}"; pkg="${pkg//[[:space:]]/}"; [[ -z "$pkg" ]] && continue
            if pacman -Qq "$pkg" >/dev/null 2>&1; then continue
            elif pacman -T "$pkg" >/dev/null 2>&1; then echo "     provided by another package: $pkg"
            else echo "     not installed:               $pkg"; fi
        done < "$f"
    done
    echo "  (packages already installed under the same name aren't listed)"
else
    echo "  ~/dotfiles/packages not found; skipped."
fi

section "Installed outside pacman"
if have flatpak; then
    echo "  Flatpak apps:"; flatpak list --app --columns=application,name 2>/dev/null | sed 's/^/    /'
fi
for d in "$HOME/.local/bin" /usr/local/bin "$HOME/.cargo/bin" "$HOME/go/bin"; do
    [[ -d "$d" ]] && [[ -n "$(ls -A "$d" 2>/dev/null)" ]] && { echo "  $d:"; ls -1 "$d" | sed 's/^/    /'; }
done
appimages=$(find "$HOME" -maxdepth 3 -iname '*.AppImage' 2>/dev/null)
[[ -n "$appimages" ]] && { echo "  AppImages:"; echo "$appimages" | sed 's/^/    /'; }
have npm   && { echo "  npm global packages:"; npm ls -g --depth=0 2>/dev/null | tail -n +2 | sed 's/^/    /'; }
have pipx  && { echo "  pipx apps:"; pipx list --short 2>/dev/null | sed 's/^/    /'; }
have uv    && { echo "  uv tools:"; uv tool list 2>/dev/null | grep -v '^-' | sed 's/^/    /'; }
have cargo && { echo "  cargo apps:"; cargo install --list 2>/dev/null | grep -v '^ ' | sed 's/^/    /'; }

section "Background services that start automatically"
echo "  System:"
systemctl list-unit-files --state=enabled --no-legend --no-pager 2>/dev/null | awk '{print "    " $1}'
echo "  Your user:"
systemctl --user list-unit-files --state=enabled --no-legend --no-pager 2>/dev/null | awk '{print "    " $1}'

section "Biggest caches (safe-to-shrink places)"
du -sh /var/cache/pacman/pkg 2>/dev/null | sed 's/^/  pacman download cache: /'
du -sh "$HOME/.cache" 2>/dev/null | sed 's/^/  your app caches:       /'
du -sh "$HOME/.cache/yay" 2>/dev/null | sed 's/^/  yay build files:       /'
du -sh "$HOME/.cache/llama.cpp" 2>/dev/null | sed 's/^/  llama.cpp models:      /'
du -sh /var/lib/flatpak "$HOME/.local/share/flatpak" 2>/dev/null | sed 's/^/  flatpak:               /'
du -sh "$HOME/.local/share/Trash" 2>/dev/null | sed 's/^/  trash:                 /'
journalctl --disk-usage 2>/dev/null | sed 's/^/  system logs:           /'

section "Settings folders in ~/.config (names only)"
ls -1 "$HOME/.config" 2>/dev/null | cols | sed 's/^/  /'
} 2>/dev/null | tilde > "$OUT"

echo "Report written to: ${OUT/#$HOME/~}"
echo "It's plain text: open it with  nano ${OUT/#$HOME/~}  to look it over before sharing."
