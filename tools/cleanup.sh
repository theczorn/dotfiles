#!/usr/bin/env bash
# cleanup.sh — remove the CachyOS extras chosen during setup, one group at a time.
#
# Nothing is removed without asking. For each group it:
#   1. shows what's in it and why it can go,
#   2. runs that group's safety check (and skips the group if the check fails),
#   3. works out everything pacman would remove, including dependencies nothing
#      else needs, and skips the group if that includes anything on the keep list
#      (login shells, login screen and greeter, desktop, network, audio, kernel),
#   4. shows you that full list and asks; then `sudo pacman -Rns` asks AGAIN.
#      Careful: at pacman's own [Y/n] question, Enter means YES. Type n to keep.
# If pacman refuses because something still needs a package, that group is left as it is.
#
# Run it AFTER ./bootstrap.sh AND a fresh login (the shell group checks that this
# session already runs zsh), ideally with a second login open on a TTY (Ctrl+Alt+F3):
#   bash ~/dotfiles/tools/cleanup.sh
 
# Run it, don't source it: sourced, `exit` would close your terminal.
[[ "${BASH_SOURCE[0]:-}" == "$0" ]] || { echo "Run cleanup.sh, don't source it: bash ~/dotfiles/tools/cleanup.sh" >&2; return 1; }
 
set -uo pipefail
 
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"   # links resolved, to compare with readlink -f
 
if [[ -t 1 ]]; then
    B='\033[1;34m'; G='\033[1;32m'; Y='\033[1;33m'; D='\033[2m'; R='\033[0m'
else
    B=''; G=''; Y=''; D=''; R=''
fi
say()  { printf '%b\n' "$*"; }
ask()  { local a; read -r -p "$1 [y/N] " a; [[ "$a" == [yY]* ]]; }
installed() { local p; for p in "$@"; do pacman -Qq "$p" >/dev/null 2>&1 && printf '%s ' "$p"; done; }
 
[[ $EUID -ne 0 ]] || { say "Run this as yourself, not with sudo (it asks for your password when needed)."; exit 1; }
command -v pacman >/dev/null || { say "This script is for CachyOS/Arch."; exit 1; }
 
# ---- never removed -----------------------------------------------------------
# No group may remove these, directly or as a dependency that -Rns takes along.
# Add anything your desktop can't start without. Added automatically on top:
# every account's login shell, the shell this session runs, the login screen and
# its greeter, the running kernel and the loaded NVIDIA module.
KEEP_ALWAYS=(
    base bash sudo systemd pambase polkit mkinitcpio limine grub
    hyprland xdg-desktop-portal-hyprland hyprpolkitagent
    greetd networkmanager pipewire wireplumber nvidia-utils kitty
)
# zsh and the plugins your dotfiles use. The shell group marks these as explicitly
# installed before it runs, so -Rns can't take them along as orphans.
SHELL_KEEP=(zsh zsh-autosuggestions zsh-syntax-highlighting fzf)
 
owner() { [[ -n "${1:-}" && -e "$1" ]] && pacman -Qoq "$1" 2>/dev/null; }
 
protected_pkgs() {
    local s unit word conf=/etc/greetd/config.toml
    printf '%s\n' "${KEEP_ALWAYS[@]}" "${SHELL_KEEP[@]}"
    # login shells of root and real accounts, and the shell this session runs
    { getent passwd | awk -F: '$3==0 || ($3>=1000 && $3<60000) {print $7}'; echo "${SHELL:-}"; } |
        sort -u | while read -r s; do owner "$s"; done
    # whatever display-manager.service starts
    unit="$(readlink -f /etc/systemd/system/display-manager.service 2>/dev/null)"
    owner "$unit"
    # greetd's greeter: each program named in [default_session] command
    if [[ -r "$conf" ]]; then
        # shellcheck disable=SC2013  # word-splitting is wanted here
        for word in $(awk -F'["\047]' '/^\[default_session\]/ {s=1; next} /^\[/ {s=0}
                      s && /^[[:space:]]*command[[:space:]]*=/ {print $2; exit}' "$conf"); do
            owner "$(command -v -- "$word" 2>/dev/null)"
        done
    fi
    # the running kernel and, if loaded, the NVIDIA kernel module
    owner "/usr/lib/modules/$(uname -r)/vmlinuz"
    owner "$(modinfo -n nvidia 2>/dev/null)"
    return 0
}
 
# ---- safety checks: print a reason and return 1 to skip the group ----------
check_none() { return 0; }
 
check_no_dkms() {
    if pacman -Qq dkms >/dev/null 2>&1; then
        say "${Y}  Skipped: dkms is installed, so something may build kernel add-ons and need the headers.${R}"
        return 1
    fi
}
 
# greetd must be what you logged in through for this session. "Enabled" alone
# isn't enough: it's true before you've ever booted into it, and removing the old
# login screen would make your next boot the first test of greetd.
check_greetd() {
    local sid svc
    if [[ "$(systemctl is-enabled greetd 2>/dev/null)" != "enabled" ]]; then
        say "${Y}  Skipped: greetd isn't your active login screen, so these might be in use.${R}"
        return 1
    fi
    sid="$(loginctl show-user "$(id -un)" -p Display --value 2>/dev/null)"
    svc="$(loginctl show-session "$sid" -p Service --value 2>/dev/null)"
    if [[ "$svc" != greetd* ]]; then
        say "${Y}  Skipped: your desktop session didn't start from greetd (${svc:-no desktop session found}).${R}"
        say "  Log in through greetd once and run this from that session."
        return 1
    fi
}
 
check_shell() {
    if [[ "$(readlink -f "$HOME/.zshrc" 2>/dev/null)" != "$REPO_DIR"/* ]]; then
        say "${Y}  Skipped: ~/.zshrc isn't the one from your dotfiles yet. Run ./bootstrap.sh first.${R}"
        return 1
    fi
    if getent passwd | awk -F: '$7 ~ /fish$/ {found=1} END {exit !found}'; then
        say "${Y}  Skipped: an account still logs in with fish:${R}"
        getent passwd | awk -F: '$7 ~ /fish$/ {print "    " $1}'
        say "  Change it first, e.g.: sudo chsh -s /usr/bin/zsh <name>"
        return 1
    fi
    # Terminals start whatever $SHELL names (kitty does by default), and $SHELL only
    # changes at your next login after chsh. Removing that shell now would make
    # every new terminal window close at once.
    if [[ "${SHELL:-}" == *fish || ! -x "${SHELL:-/nonexistent}" ]]; then
        say "${Y}  Skipped: this session still runs ${SHELL:-an unknown shell}. Log out and back in, then run this again.${R}"
        return 1
    fi
    # keep zsh (and plugins the dotfiles use) from being removed as orphans by -Rns
    local deps
    deps="$(pacman -Qqd "${SHELL_KEEP[@]}" 2>/dev/null)"
    if [[ -n "$deps" ]]; then
        say "  Marking as explicitly installed so they stay: $(tr '\n' ' ' <<<"$deps")"
        # shellcheck disable=SC2086
        sudo pacman -D --asexplicit $deps >/dev/null ||
            { say "${Y}  Skipped: couldn't mark them, so pacman could still remove them.${R}"; return 1; }
    fi
}
 
# netctl is a network manager: only remove it if nothing uses it
check_netctl_unused() {
    local active enabled
    active="$(systemctl list-units --no-legend --plain --state=active 'netctl*' 2>/dev/null | awk '{print $1}')"
    enabled="$(compgen -G '/etc/systemd/system/*.wants/netctl*' || true)"
    if [[ -n "$active$enabled" ]]; then
        say "${Y}  Skipped: netctl is active or enabled, so it may be running your network:${R}"
        # shellcheck disable=SC2086
        printf '    %s\n' $active $enabled
        return 1
    fi
}
 
# ---- groups: title | why | safety check | packages ------------------------
CLEANUP_GROUPS=(
"Kernel headers|Only needed to build your own kernel add-ons. Your NVIDIA driver comes ready-made.|check_no_dkms|linux-cachyos-headers linux-cachyos-lts-headers"
"micro editor|nano is your default editor; vim stays.|check_none|micro cachyos-micro-settings"
"Extra system monitors|KDE System Monitor stays (the top bar opens it).|check_none|btop glances"
"Unused login screens|greetd with the Noctalia greeter is your login screen.|check_greetd|plasma-login-manager sddm-kcm"
"KDE and CachyOS extras|Welcome screens, developer tools, the old Oxygen look, remote-desktop server, old-style messages, extra fonts.|check_none|plasma-welcome cachyos-hello plasma-sdk oxygen oxygen-sounds krdp kwrited awesome-terminal-fonts wqy-zenhei ttf-vlgothic"
"Old network tool|netctl, the older network tool CachyOS installs next to NetworkManager.|check_netctl_unused|netctl"
"Old shell setups|Your dotfiles' zsh setup replaces CachyOS's (Oh My Zsh, Powerlevel10k, Meslo font); fish isn't used.|check_shell|cachyos-zsh-config ttf-meslo-nerd fish cachyos-fish-config"
)
 
say "${B}This removes only what you agreed to during setup, one group at a time.${R}"
say "${D}At this script's questions, Enter (or n) keeps the group. At pacman's own [Y/n] question, Enter means YES.${R}"
 
PROTECTED="$(protected_pkgs | LC_ALL=C sort -u)"
errf="$(mktemp)"; trap 'rm -f "$errf"' EXIT
 
for entry in "${CLEANUP_GROUPS[@]}"; do
    IFS='|' read -r title why check pkgs <<<"$entry"
    # shellcheck disable=SC2086
    present="$(installed $pkgs)"
    say "\n${B}== $title ==${R}"
    if [[ -z "$present" ]]; then
        say "${D}  Already gone.${R}"
        continue
    fi
    say "  $why"
    say "  Installed: ${present% }"
    "$check" || continue
    # Everything -Rns would take, dependencies included, worked out before asking.
    # (-n can't be combined with --print, and it doesn't change what's removed.)
    # shellcheck disable=SC2086
    if ! plan="$(pacman -Rsp --print-format '%n' $present 2>"$errf")"; then
        say "${Y}  Skipped: pacman can't remove these cleanly:${R}"
        { cat "$errf"; printf '%s\n' "$plan"; } | sed '/^$/d; s/^/    /'
        continue
    fi
    hits="$(LC_ALL=C comm -12 <(LC_ALL=C sort -u <<<"$plan") <(printf '%s\n' "$PROTECTED"))"
    if [[ -n "$hits" ]]; then
        # shellcheck disable=SC2086
        named="$(LC_ALL=C comm -12 <(printf '%s\n' $present | LC_ALL=C sort -u) <(printf '%s\n' "$hits"))"
        hits="$(tr '\n' ' ' <<<"$hits")"; hits="${hits% }"
        if [[ -n "$named" ]]; then
            named="$(tr '\n' ' ' <<<"$named")"
            say "${Y}  Skipped: this group lists ${named% }, which is on the keep list. Edit the group or KEEP_ALWAYS.${R}"
        else
            say "${Y}  Skipped: removing these would also remove $hits, which you need.${R}"
            say "  They're only installed as dependencies. To keep them and allow this group:"
            say "    sudo pacman -D --asexplicit $hits"
            say "  then run this script again."
        fi
        continue
    fi
    say "  pacman would remove: $(tr '\n' ' ' <<<"$plan")"
    if ask "  Remove these?"; then
        say "${D}  pacman asks once more. There, Enter means YES; type n to keep.${R}"
        # shellcheck disable=SC2086
        if sudo pacman -Rns $present; then
            say "${G}  Removed.${R}"
        else
            say "${Y}  Not removed (you said no, or something still needs one of them).${R}"
        fi
    else
        say "${D}  Kept.${R}"
    fi
done
 
# ---- an installer leftover that removes drivers without asking -------------
if [[ -f /usr/local/bin/remove-nvidia ]]; then
    say "\n${B}== Installer leftover: /usr/local/bin/remove-nvidia ==${R}"
    say "  Left over from the CachyOS installer. If run by mistake it removes your NVIDIA"
    say "  driver without asking. Renaming it keeps it, but stops it running as a command."
    if pacman -Qoq /usr/local/bin/remove-nvidia >/dev/null 2>&1; then
        say "${Y}  Skipped: a package owns it after all ($(pacman -Qoq /usr/local/bin/remove-nvidia)).${R}"
    elif ask "  Rename it to remove-nvidia.disabled?"; then
        sudo mv /usr/local/bin/remove-nvidia /usr/local/bin/remove-nvidia.disabled && say "${G}  Renamed.${R}"
    fi
fi
 
# ---- free space: package cache and Trash ----------------------------------
say "\n${B}== Free up space ==${R}"
if command -v paccache >/dev/null; then
    say "  pacman keeps every downloaded package. This keeps the last 2 versions of each"
    say "  (so you can still roll back) and deletes older ones:"
    paccache -dk2 2>/dev/null | tail -n 1 | sed 's/^/    /'
    ask "  Clean the package cache?" && sudo paccache -rk2
fi
trash="$HOME/.local/share/Trash"
if [[ -d "$trash/files" ]] && [[ -n "$(ls -A "$trash/files" 2>/dev/null)" ]]; then
    say "  Trash: $(du -sh "$trash" 2>/dev/null | cut -f1). Emptying it can't be undone."
    if ask "  Empty the Trash?"; then
        if command -v gio >/dev/null; then gio trash --empty; else find "$trash/files" "$trash/info" -mindepth 1 -delete; fi
        say "${G}  Trash emptied.${R}"
    fi
fi
 
say "\n${G}Done.${R} Run ${B}bash ~/dotfiles/tools/inventory.sh${R} again to see the result."
 