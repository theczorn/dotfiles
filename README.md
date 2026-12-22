# dotfiles

My setup for **CachyOS** (Arch Linux underneath) with **KDE Plasma and Hyprland**,
in Gruvbox Dark. A Mac version can come later (see `Brewfile`).

"Dotfiles" are the settings files programs read from your home folder. Their
names usually start with a dot (like `.zshrc`), which hides them. Keeping them all
in one folder under git means a new machine can get the whole setup with one script.

---

## Set up a new machine

1. **Install CachyOS** and pick **KDE Plasma** as the desktop. Any shell choice
   is fine; the script switches you to zsh.
2. **Put this folder at `~/dotfiles`** (your home folder, then `dotfiles`).
   `update-all` looks for it there.
3. **Run the setup script** in a terminal:
   ```sh
   cd ~/dotfiles
   ./bootstrap.sh
   ```
   It asks for your password a few times (installing software needs admin rights,
   and changing your shell asks once). Building `llama.cpp-cuda` for your graphics
   card takes a long while; that's normal. It's safe to run the script again at
   any time.
4. **Log out and back in.** On the login screen, pick **Hyprland (uwsm-managed)** for
   the tiled desktop or **Plasma** for normal KDE.
5. **One-time sign-ins and choices** (any order, whenever you're ready):
   - `claude` in a terminal: sign in to Claude Code.
   - Pick a local AI model: see [Local AI](#local-ai-llamacpp--pi).
   - Git name and email (needed before your first commit):
     ```sh
     git config --global user.name "Your Name"
     git config --global user.email "you@example.com"
     ```

**Running it again is safe**, and so is running it on a machine that already has
some of these apps:

- Packages you already have are left alone (newer or older, it doesn't upgrade them).
- If a package clashes with something you already have (for example Microsoft's
  VS Code instead of Code - OSS), yours is kept, that one package is reported, and
  everything else still installs.
- Lines in `packages/*.txt` ending in `# skip-if: <command>` are skipped when that
  command already exists. `llama.cpp-cuda` uses this, so a llama.cpp you built
  yourself is kept.
- If the script says a package wasn't found, its name has changed: search with
  `yay -Ss <name>`, fix it in `packages/arch.txt` or `packages/aur.txt`, run again.
- Your existing settings files that would be replaced (like the `.zshrc` CachyOS
  creates, or your own `~/.claude/CLAUDE.md`) are moved to
  `~/.dotfiles-backup/<date-time>/`, never deleted. Identical copies are just
  replaced. A folder that's a link into another dotfiles tool is never touched;
  that one app is skipped with a message.
- Settings it merges rather than replaces keep your values: an existing Claude
  Code status line, git name/email, other pi model providers, and a real
  `~/Pictures/wallpapers` folder all stay as they are.

---

## How this folder works

**Each top-level folder is one "stow package".** GNU Stow puts a shortcut
(a *symlink*) in your home folder for every file inside it. For example
`kitty/.config/kitty/kitty.conf` appears as `~/.config/kitty/kitty.conf`.
The shortcut and the file in this repo are the same file: edit either one.

| Folder | Sets up | Lands in |
|---|---|---|
| `zsh` | the shell: plugins, aliases, history, `update-all` | `~/.zshrc`, `~/.scripts/` |
| `starship` | the prompt (Gruvbox Rainbow) | `~/.config/starship.toml` |
| `atuin` | searchable command history (Ctrl+R) | `~/.config/atuin/` |
| `bat` | `bat` file viewer colors | `~/.config/bat/` |
| `git` | git shows diffs through delta | `~/.config/git/delta.gitconfig` |
| `lazygit` | lazygit colors | `~/.config/lazygit/` |
| `kitty` | terminal font, size, colors | `~/.config/kitty/` |
| `nano` | default editor: colors, line numbers, mouse | `~/.config/nano/nanorc` |
| `code` | Code - OSS settings | `~/.config/Code - OSS/User/` |
| `claude` | Claude Code: instructions, status line, notifications, writing skill | `~/.claude/` |
| `pi` | pi: Gruvbox theme and status bar | `~/.pi/agent/` |
| `llama` | llama.cpp settings, background service, `llama-pi-sync` | `~/.config/llama-server/`, `~/.config/systemd/user/`, `~/.local/bin/` |
| `yay` | warning when an AUR package changes owner | `~/.config/yay/init.lua` |
| `hyprland` | tiled desktop, shortcuts, lock screen, idle timing | `~/.config/hypr/` |
| `waybar` | top bar | `~/.config/waybar/` |
| `rofi` | app launcher, window list, clipboard | `~/.config/rofi/` |
| `swaync` | notifications | `~/.config/swaync/` |
| `swayosd` | volume bubble | `~/.config/swayosd/` |
| `wlogout` | power menu (Super+M) | `~/.config/wlogout/` |


Other folders (not linked):

- `packages/`: what gets installed. `arch.txt` (official repos), `aur.txt`
  (community AUR), `code-extensions.txt`, `flatpak.txt` (empty). Add a line,
  then run `./bootstrap.sh` or `update-all -s`.
- `wallpapers/`: your wallpaper images (linked to `~/Pictures/wallpapers`).
- `tools/inventory.sh`: a read-only report of everything installed.
- `tools/cleanup.sh`: removes the extras chosen during setup, asking first (see
  [Tidying up](#tidying-up-a-default-install)).

**After adding or moving files**, run `./bootstrap.sh --no-packages` so the
shortcuts are refreshed.

**Settings that never go in git**: `~/.gitconfig` (your name/email),
`~/.local_env` (secrets; read by zsh if it exists), `~/.claude/settings.json`,
`~/.pi/agent/settings.json` and `models.json` (the script fills these in).

---

## Cheat sheet

### Desktop (Hyprland). Super = the Windows key

| Keys | Does |
|---|---|
| Super+Enter | terminal (Kitty) |
| Super+Space | search and open apps |
| Super+Tab | jump to an open window |
| Super+E | file manager (Dolphin) |
| Super+Q or Super+W | close window (apps can ask to save) |
| Super+Shift+Q | force-quit a frozen app (unsaved work is lost) |
| Super+F | fullscreen |
| Super+V | float the window above the others |
| Super+R | flip a split from side-by-side to top-and-bottom |
| Super+arrows | move between windows |
| Super+1…0 | switch workspace (virtual desktop) |
| Super+Shift+1…0 | send window to that workspace |
| Super+scroll wheel | next/previous workspace |
| Super+drag (main button) | move a window |
| Super+drag (other button) | resize a window |
| Super+Shift+V | clipboard history |
| Super+Shift+W | next wallpaper |
| Print / Ctrl+Print / Ctrl+Shift+Print | screenshot: screen / window / drag an area |
| Super+L | lock the screen |
| Super+M | power menu: log out / reboot / shut down (apps get asked to close first) |

Your mouse is set left-handed (buttons swapped).
Idle: locks after 5 min, screen off at 5½. It never sleeps on its own.

**Top bar**: hover the Arch logo for app launchers, the speaker for a volume
slider, the bell for the system tray. Clicks: Wi-Fi → System Settings › Wi-Fi &
Internet; Bluetooth → System Settings › Bluetooth (right-click: on/off, pair,
send a file); speaker → volume mixer; bell → notification
panel (right-click: do not disturb). An orange pill shows while Vorta runs a
backup; click it to open Vorta.

### Kitty (terminal)

| Keys | Does |
|---|---|
| Ctrl+Shift+T / Ctrl+Shift+Q | new tab / close tab |
| Ctrl+Shift+Enter / Ctrl+Shift+W | split / close split |
| Ctrl+Shift+C / Ctrl+Shift+V | copy / paste |
| Ctrl+Shift+= / Ctrl+Shift+- | bigger / smaller text |

### Shell (zsh)

| Type | Does |
|---|---|
| start typing, then → | accept the grey suggestion from your history |
| Tab | searchable completion menu |
| Esc Esc | re-run the last command with `sudo` (as administrator) |
| Ctrl+R | search every command you've ever run (atuin) |
| ↑ | previous commands, as usual |
| Ctrl+T | find a file and paste its path |
| Alt+C | find a folder and jump into it |
| `cd dotf` | jump to a folder you've visited by part of its name (zoxide) |
| `ls` / `la` | list a folder / detailed list with hidden files and git status |
| `bat file` | show a file with colors and line numbers |
| `rg text` | find text inside files in this folder |
| `fd name` | find files by name |
| `lazygit` | full-screen git app |
| `fastfetch` | system info |
| a missing command | suggests which package provides it |

### nano (default editor). ^ = Ctrl, M- = Alt

Ctrl+O save · Ctrl+X quit · Ctrl+W search · Ctrl+K cut line · Ctrl+U paste ·
Alt+U undo · Alt+E redo · Ctrl+G help. The keys are listed at the bottom of the screen.

### Keeping things up to date

```sh
update-all          # dotfiles, system packages, AUR, zsh plugins, Claude Code…
update-all -p       # only system packages (pacman)
update-all -y       # only AUR packages (yay)
update-all -z       # only zsh plugins
update-all -c       # only Claude Code
update-all -s       # install anything newly added to packages/*.txt
```

It first pulls new commits for `~/dotfiles` (once it's on GitHub) and restarts
your shell when it's done.

---

## Local AI (llama.cpp + pi)

- **llama.cpp** runs a model on your graphics card. A background service starts
  it at login, using the settings in `llama/.config/llama-server/llama-server.env`
  (open it with `nano ~/.config/llama-server/llama-server.env`).
- **pi** is the coding assistant for local models only. Its model list is written
  from that same settings file, so its context size always matches the server.
- **Claude Code** (`claude`) is for Claude. **T3 Code** is the app that runs both.

**Check it uses the graphics card:** `llama-server --list-devices` should list your
RTX 3060 (CUDA). If it prints nothing, a processor-only build is installed: run
`sudo pacman -Rns llama-cpp`, then `./bootstrap.sh` to install `llama.cpp-cuda`.
That build compiles on your machine and needs NVIDIA's CUDA toolkit (several GB),
so it takes a while.

**The model is still a placeholder.** To set it:

1. In `llama-server.env`, fill in `LLAMA_ARG_HF_REPO=<user>/<model>-GGUF:<quant>`
   (a Hugging Face name) and set `LLAMA_ARG_CTX_SIZE` to what your card can hold.
   It downloads on first start into `~/.cache/llama.cpp`.
2. Run:
   ```sh
   llama-pi-sync                            # update pi's model list
   systemctl --user restart llama-server    # start the server with the new settings
   ```
3. Check it: `systemctl --user status llama-server`, or open
   http://127.0.0.1:8080 for llama.cpp's own chat page. Logs:
   `journalctl --user -u llama-server -f`.

---

## Tidying up a default install

```sh
bash ~/dotfiles/tools/cleanup.sh
```

Run it after `./bootstrap.sh`. It goes through the extras you chose to remove,
one group at a time, and **asks before each one**; then pacman shows exactly
what it will remove and asks again. A group is skipped automatically when it
isn't safe yet:

**Never remove** your kernels and their NVIDIA packages, `linux-firmware*`,
`cachyos-*` system packages, your login screen (`greetd`, `noctalia-greeter`),
`limine`, `snapper`, `os-prober` (finds Windows for the boot menu), or anything in
`packages/*.txt`. Keep `/usr/local/bin/mkinitcpio`: it's CachyOS's reminder to
update the Limine boot menu.

To see what's installed at any time (read-only, no password):
`bash ~/dotfiles/tools/inventory.sh`
