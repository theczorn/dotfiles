# Wallpaper-derived color theming: tool choice and integration design

Research date: 2026-12-21. Research only: nothing in the repo was changed apart from adding this file.
"Unverified" marks a claim I could not confirm from a primary source or by reading the code.

## 1. Summary and recommendation

**Recommendation: matugen** ([InioX/matugen](https://github.com/InioX/matugen)), driven from the
existing `hyprland/.config/hypr/scripts/wallpaper.sh`.

Why:

- **Packaging:** it is in Arch's official `extra` repo (`matugen` 4.2.0), and CachyOS ships its own
  rebuild too. It goes in `packages/arch.txt` and needs no AUR build. It is one Rust binary that
  depends only on glibc and libgcc (`pacman -Si matugen`;
  [archlinux.org/packages/extra/x86_64/matugen](https://archlinux.org/packages/extra/x86_64/matugen)).
- **Active:** v4.2.0 came out 2026-08-17 and the latest push was 2026-11-19 (GitHub API). The repo
  is not archived.
- **It keeps our named slots:** `[config.custom_colors]` takes fixed colors and "harmonizes" them
  toward the wallpaper's source color (`blend = true`). The Gruvbox `red green yellow blue purple
  aqua orange` slots therefore stay recognisably red, green and so on, tinted toward the wallpaper,
  so the meanings of error, warning and ok survive. The original value stays available as
  `<name>_source`. See `src/scheme.rs`, `src/color/color.rs` (`OwnCustomColor { color, blend }`) and
  `example/config.toml` in the repo.
- **Readability by design:** Material You roles (`surface`, `surface_container*`, `on_surface`,
  `outline`, `primary`…) are tonal steps chosen so text pairs stay readable. `--contrast -1..1`
  adjusts them, and `--mode dark` pins a dark scheme like Gruvbox Dark (`src/util/arguments.rs`).
- **Templates fit our formats:** each template has its own `input_path`/`output_path`, so we can
  write `@define-color`, `gruvbox-<name>` rasi, `$name`/`$nameAlpha` hyprlock and bare-hex Lua with
  the same variable names we use now. There are `hex`, `hex_stripped`, `rgb`, `rgba` and other
  formats, plus filters (`lighten`, `set_lightness`, `saturate`, `blend`, `harmonize`…). Each
  template also takes `pre_hook`/`post_hook` (`src/template.rs`, `src/main.rs`).
- **Existing ecosystem:** the official [matugen-themes](https://github.com/InioX/matugen-themes) repo
  has a **Lua** Hyprland template (`templates/hyprland-colors.lua`), plus kitty, rofi, GTK and
  starship templates. A VS Code extension watches matugen output and recolors live
  (`haikalllp.matugen-theme` on Open VSX).

Main trade-off: Material You builds the whole scheme from **one source color**. The result is a
tonal scheme around the wallpaper's dominant hue, not a sampled "16 colors from the image" palette.
On a multi-colored wallpaper it can look less like the image than pywal or wallust output. The
scheme variants (`SchemeContent`, `SchemeFidelity`, `SchemeVibrant`…), `--prefer` and
`source_color_index` reduce this but do not remove it.

**Runner-up: wallust** ([codeberg.org/explosion-mental/wallust](https://codeberg.org/explosion-mental/wallust)).
Its colors are closer to the actual image. It has Jinja2 templates with color filters, an optional
`check_contrast`, `[hooks]`, and built-in themes including `Gruvbox-Dark`, which would make a neat
static fallback through the same templates. Against it:

- it is **AUR only** (`wallust` 3.5.2, built with cargo);
- upstream is in a **v4 alpha** that renames every palette (`dark`… → `salience` + `style`), while
  the AUR package stays on 3.5.2;
- its 16 slots are not ordered by hue unless you use the `ansidark` palette with the `lchansi`
  colorspace;
- there is no orange slot, and orange is our main accent.

pywal16 is a reasonable third choice (Python, AUR, the widest set of built-in reloaders), but its
palettes have the same "not hue-ordered" problem. The original pywal is archived.

## 2. Comparison table

| Tool | Status (checked 2026-12-21) | Lang / deps | Arch package | Color model | Named/semantic slots | Templates | Hooks | Built-in reload |
|---|---|---|---|---|---|---|---|---|
| **matugen** | active; v4.2.0 2026-08-17 | Rust; glibc only | `extra/matugen` (also AUR `matugen-bin`) | Material You from 1 source color; 10 scheme types; dark/light; `--contrast`; base16 (wal backend) | Yes: `custom_colors` harmonized to source; MD3 roles | own engine `{{colors.X.default.hex}}`, filters, loops, includes; per-template in/out paths | per-template `pre_hook`/`post_hook`; wallpaper `command` | none built in (hooks); can set the wallpaper itself |
| **wallust** | active; 3.5.2 stable 2026-01-18; 4.1.0-alpha 2026-09-13 | Rust | AUR `wallust`, `wallust-git` | 6 backends, colorspaces, palettes (v3: dark/harddark/softdark/light/ansidark/salience*) | Partial: `ansidark`+`lchansi` keeps tty order; no orange | Jinja2 subset (minijinja) or pywal syntax; per-template in/out | `[hooks]` (v3), `[templated_hooks]` (v4) | sends OSC sequences to all `/dev/pts` |
| **pywal16** | active; 3.8.15 2026-04-11 | Python ≥3.11, imagemagick | AUR `python-pywal16` | 16 colors; many backends (wal, colorthief, colorz, haishoku, okthief, wallust, semantic…); `-l` light; `--contrast`; `--cols16` | No (except optional `semantic` backend, unverified) | Python-format `{color1}` with methods (`.strip`, `.lighten()`…); templates dir → `~/.cache/wal` | `-o script` | kitty (remote control), waybar SIGUSR2, sway, i3, polybar, mako, nvim, tty |
| pywal (original) | **archived**; last release 3.3.0 2019-01-21 | Python, imagemagick | AUR `python-pywal` | as above, 8 colors | No | `{color1}` | `-o` | as above, older |
| **hellwal** | active; v1.0.9 2026-10-23 | C, no runtime deps | AUR `hellwal` | 16 colors; "comfort mode" with explicit contrast targets; light/dark; neon | Yes in effect: `--theme gruvbox --override-colors <slots>` keeps a Gruvbox palette and swaps chosen slots | `%%color1.hex%%` with filters; templates dir → `~/.cache/hellwal/` | `--script` | none (sequences script template) |
| wpgtk | tags to 6.7.1; GitHub "latest release" 6.5.0 (2021) | Python + GTK3, **depends on archived python-pywal** | AUR `wpgtk` | pywal | No | pywal-style | — | GTK/openbox themes; GUI |
| pyprland `wallpapers` | active; 3.4.6 2026-10-18 | Python daemon (`pypr`) | AUR `pyprland` | "Material Design-inspired" | MD3-like roles | matugen-like syntax | `post_hook`, `post_command` | — ; **templates documented as hyprlang only, not Lua** |
| KDE Plasma "accent color from wallpaper" | built into Plasma ≥5.25 | — | — | single accent color | — | none | — | Plasma only; only for Plasma's own wallpaper |
| kde-material-you-colors | active; v2.3.0 2026-11-14 | Python + Plasma widget | AUR `kde-material-you-colors` | Material You | MD3 roles | none of ours; can drive pywal16 | yes (scripts on change) | Plasma, Konsole |
| hyprpaper / hyprtoolkit | — | — | — | **no color extraction found** | — | — | — | — |
| tinct, wallrust | small/young (tinct v0.6.2, 21★; wallrust v1.0.5 2025-05) | Go / Rust | AUR `tinct-bin`, `wallrust` | not evaluated in depth | — | — | — | — |

## 3. Per-tool notes

### matugen
- Metadata: GPL-2.0, Rust, 2.2k stars, not archived; latest release v4.2.0 (2026-08-17), last push
  2026-11-19 (GitHub API `repos/InioX/matugen`). Arch `extra/matugen 4.2.0-1`, depends on `glibc
  libgcc` (`pacman -Si`). AUR `matugen-bin` 4.2.0
  ([aur.archlinux.org/packages/matugen-bin](https://aur.archlinux.org/packages/matugen-bin)).
- Generation: `matugen image <path>` or `matugen color hex "#…"`
  ([README](https://github.com/InioX/matugen#quick-start)). Scheme types `SchemeContent,
  SchemeExpressive, SchemeFidelity, SchemeFruitSalad, SchemeMonochrome, SchemeNeutral, SchemeRainbow,
  SchemeTonalSpot, SchemeVibrant, SchemeSmart` (`example/config.toml`, `src/scheme.rs`). CLI:
  `--mode` (light/dark), `--contrast -1..1`, `--lightness-dark`, `--fallback-color`, `--prefer`
  (darkness, lightness, saturation, less-saturation, value, closest-to-fallback), `--dry-run`,
  `--json`, `--import-json`, `--base16-backend` (only `wal`), `--continue-on-error`
  (`src/util/arguments.rs`, `src/color/base16.rs`). Config keys `fallback_color`, `prefer`,
  `contrast`, `source_color_index`, `caching`, `custom_colors` (`src/util/config.rs`,
  `example/config.toml`). Tonal palettes `palettes.<name>._<tone>` exist for tones 0,5,10…95,98,99,100
  (`src/util/color.rs` `DEFAULT_TONES`).
- Custom colors: `[config.custom_colors] red = "#ff0000"` defaults to `blend = true`. Each one adds
  `red`, `on_red`, `red_container`, `on_red_container`, `red_source`, `red_value`, per mode
  (`src/scheme.rs` `get_custom_color_schemes`; `src/color/color.rs`). The example config says
  "If you want to use the original color without any harmonization, add `_source`".
- Templates: `[templates.<name>] input_path, output_path, index, type, pre_hook, post_hook,
  input_path_modes, compare_to, colors_to_compare`, plus per-template `expr_prefix/postfix`
  (`example/config.toml`, `src/template.rs`). Syntax `{{ colors.primary.default.hex }}`,
  `{{ base16.base00.dark.hex }}`, blocks `<* for … *>`, `<* include "x" *>`. Formats include
  `hex`, `hex_stripped`, `rgb`, `rgba`, `hsl`, `hex_alpha`, `alpha_hex` (`src/template_util/template.rs`,
  `example/colors.whatever-extension`). Filters include `set_hue`, `set_saturation`,
  `set_lightness`, `lighten`, `auto_lightness`, `saturate`, `blend`, `harmonize`, `invert`,
  `grayscale`, `to_color`, `replace` (`src/main.rs`).
- Wallpaper: `[config.wallpaper] set, command, arguments, pre_hook`. The example uses
  `command = "awww img --transition-type center {{ image }}"` (`example/config.toml`,
  `src/wallpaper/mod.rs`).
- Changelog: 4.1.0 (2026-03-22) added the `contrast` config option, per-template scheme types and
  `--opacity`. 4.2.0 added `source_color_index` in config, `SchemeSmart`, and an
  `image-colors`/list-source-colors option (`CHANGELOG.md`).
- Ready-made templates: [InioX/matugen-themes](https://github.com/InioX/matugen-themes) `templates/`
  has `hyprland-colors.lua`, `hyprland-colors.conf`, `kitty-colors.conf`, `rofi-colors.rasi`,
  `gtk-colors.css`, `starship-colors.toml`, `vscode-colors(.json)`, `terminal-sequences`, among
  others. Its README loads the Lua output with `require("colors")` from `~/.config/hypr/colors.lua`.
- No built-in app reloading: reloads go in hooks or in our own script.

### wallust
- Hosted on Codeberg. The GitHub `explosion-mental/wallust` is a small mirror (15 stars, last push
  2026-01). Codeberg releases: `4.1.0-alpha` 2026-09-13, `4.0.0-alpha` 2026-04-20, `3.5.2`
  2026-01-18 (Codeberg API `repos/explosion-mental/wallust/releases`). Last main commit
  2026-09-14 (`git log`). The README says "This is a pre-release of the v4-alpha".
- AUR `wallust` 3.5.2-2 (makedepends `cargo`), `wallust-git`
  ([aur.archlinux.org/packages/wallust](https://aur.archlinux.org/packages/wallust)). Not in the
  official repos (`pacman -Si wallust`: not found).
- v3.5.2 config (`wallust.toml` at tag 3.5.2): `backend` (full, resized, wal, thumb, fastresize,
  kmeans), `color_space` (lab, labmixed, lch, lchmixed, salience, lchansi), `palette` (dark,
  harddark, softdark, light, softlight, ansidark, saliencedark*… with `16`/`comp` variants),
  `check_contrast`, `saturation`, `alpha`, `[templates]`, `[hooks]` (`man wallust-run`,
  `docs/parameters/palette.md`). `ansidark` "orders it's colors to preserve a constant tty like
  order: color0 -> black, color1 -> redish, color2 -> greenish". `check_contrast` is "disabled by
  default" and uses the background as reference (`docs/parameters/check_contrast.md`).
- v4 breaking changes: palettes collapsed to `salience`/`ansi` plus `style = "dark"|"light"` and
  `use16cols`, `colorspace` removed, `[templated_hooks]` added, migrated with `wallust migrate`
  (`docs/v4.md`).
- Templates: minijinja (Jinja2 subset) by default, pywal syntax optional. Variables `color0..15,
  background, foreground, cursor, colors, wallpaper, backend, palette, alpha`. Filters `hexa, strip,
  rgb, rgbf, red/green/blue, complementary, blend, lighten, darken, saturate`
  (`docs/templates/variables.md`, `docs/templates/filters.md`). Template entries are `{ template,
  target }` (v3 docs); the vscode extension README uses `{ src, dst }` (v4?, unverified).
- Terminal: sends OSC sequences to all `/dev/pts/*` unless `-s`, and saves them to
  `~/.cache/wallust/sequences` (`man wallust`).
- Built-in themes (compile-time feature, on by default) include `Gruvbox-Dark`, `Gruvbox`,
  `base16-gruvbox-medium-dark` (`man wallust-theme`, `Cargo.toml` `default = ["themes"]`).
- VS Code: `saatvik333.wallust-theme` (Open VSX, 1.1.1, 2026-04-15) watches
  `~/.cache/wallust/colors(.json)`.

### pywal16
- Fork of pywal, MIT, Python; release 3.8.15 2026-04-11, last push 2026-12-15 (GitHub API). AUR
  `python-pywal16` 1:3.8.15 depends on `imagemagick procps python sh`
  ([aur.archlinux.org/packages/python-pywal16](https://aur.archlinux.org/packages/python-pywal16)).
  `python_requires=">=3.11"` (`setup.py`).
- Backends: `wal, colorthief, fast_colorthief, modern_colorthief, colorz, haishoku, img2col, okthief,
  schemer2, semantic, wallust` (`pywal/backends/`). The `semantic` backend needs the separate
  `wal-semantic` package and returns "the 16 slots … without applying generic shading"
  (`pywal/backends/semantic.py`). Whether those slots are hue-stable is unverified.
- Flags: `-l` light, `--contrast 1.0-21.0` (a minimum W3C contrast ratio), `--cols16`, `-o` "External
  script to run after wal", `-n` skip wallpaper, `-s` skip terminals (`pywal/__main__.py`).
- Reloaders (`pywal/reload.py`): kitty via `kitty @ set-colors --all` (or `--to unix:/tmp/kitty_pywal`
  outside kitty), waybar `pkill -USR2`, sway, i3, bspwm, polybar, mako, nvim, xrdb, tty.
- Wallpaper setter supports `swww`/`awww` and `hyprpaper` (`pywal/wallpaper.py`).
- Bundled templates include `colors-kitty.conf`, `colors-rofi-dark.rasi`, `colors-hyprland.conf`,
  `colors-waybar.css`, `colors-vscode.json`, `colors.json`, `colors.lua` (`pywal/templates/`).
  Color methods `lighten/darken/saturate` exist on the template color class (`pywal/util.py`).
- VS Code: `dlasagno.wal-theme` (Open VSX 1.1.2, **2021**) reads pywal output in real time.

### pywal (original)
- `dylanaraps/pywal`: `archived: true`, last push 2024-01-27, last release 3.3.0 2019-01-21
  (GitHub API). AUR `python-pywal` 3.3.0-11 is still packaged.

### hellwal
- MIT, C/C++; v1.0.9 2026-10-23, last push 2026-12-13 (GitHub API). AUR `hellwal` 1.0.9 (depends on
  glibc only; makedepends `make`).
- `hellwal -i <image>`, output in `~/.cache/hellwal/`. Templates `%%color1.hex%%`, with operations
  like `%% color1.saturate(0.2).lighten(0.1).hex %%`. `--script/-s` runs "only if hellwal does not
  encounter any errors". `--comfort-mode` sets explicit contrast targets (7.2:1 main text, 5.2:1
  colored text…). `--check-contrast`. `--theme gruvbox.hellwal`, and `-i img -t gruvbox.hellwal
  --override-colors color1,color2,background` "copies matching image-palette slots into the theme"
  ([README](https://github.com/danihek/hellwal#readme)).
- Templates render to one output folder rather than per-template targets (README: "Generated
  templates are saved in ~/.cache/hellwal/"). That fits our "includes from ~/.cache" design.
- Interesting for "Gruvbox, but tinted": `--override-colors background,color9,...` keeps the
  Gruvbox theme and swaps only the slots you list.

### wpgtk
- GPL-2.0, Python + GTK3 GUI. GitHub tags reach 6.7.1, but the "latest release" object is 6.5.0
  from 2021-08-15. AUR `wpgtk` 6.7.1 **depends on `python-pywal`** (the archived original) (GitHub
  API, AUR RPC). Built for X11/openbox and GTK theme generation. Not a fit.

### pyprland `wallpapers` plugin
- Extracts dominant colors into "Material Design 3"-style roles, with templates in matugen-like
  syntax, per-template `post_hook` and a global `post_command`. The docs say the templates feature
  "only works with hyprlang, not Lua", and it runs inside the `pypr` daemon
  ([docs](https://hyprland-community.github.io/pyprland/wallpapers_templates.html)). We use the Lua
  config, so it is a poor fit. Release 3.4.6 2026-10-18, AUR `pyprland`.

### Hyprland's own tools (hyprpaper, hyprtoolkit)
- hyprpaper is a wallpaper daemon with IPC. hyprtoolkit is a GUI toolkit whose config takes
  Hyprland color options. I found no palette extraction in either
  ([hyprpaper](https://github.com/hyprwm/hyprpaper),
  [hyprtoolkit wiki](https://wiki.hypr.land/0.53.0/hypr-ecosystem/hyprtoolkit/)). The repo does not
  use hyprpaper anyway (it uses awww).

### KDE Plasma
- Plasma's built-in "Accent color from wallpaper" (since about 5.25) is stored as
  `accentColorFromWallpaper` in `kdeglobals [General]`. It sets **one accent color** from
  **Plasma's** wallpaper only, and has known bugs: bad contrast on Breeze Dark, and a Wayland crash
  report against 6.3.5 ([colors.cpp](https://lxr.kde.org/source/plasma/plasma-workspace/kcms/colors/colors.cpp),
  [bug 457861](https://bugs.kde.org/show_bug.cgi?id=457861),
  [bug 506018](https://bugs.kde.org/show_bug.cgi?id=506018)). `plasma-apply-colorscheme
  --accent-color` can push an accent from a script (local `--help`).
- [kde-material-you-colors](https://github.com/luisbocanegra/kde-material-you-colors) v2.3.0
  (2026-11-14) generates whole Plasma color schemes, can drive pywal16, and runs scripts on change.
  It is built on Plasma's D-Bus wallpaper API and widget, so it is not usable under Hyprland
  (inferred; the README does not mention Hyprland).

## 4. Current repo inventory

Wallpaper setter: **awww** (`packages/arch.txt`). `hyprland/.config/hypr/scripts/wallpaper.sh`:
- `init`, run at Hyprland start from `autostart.lua` via `uwsm app --`, starts `awww-daemon` and
  restores the last wallpaper from `~/.cache/current-wallpaper`;
- `next` (Super+Shift+W in `binds.lua`) picks a random image from `~/Pictures/wallpapers`, which
  `setup_wallpapers` in `bootstrap.sh` symlinks to the repo `wallpapers/`;
- each run writes `~/.cache/current-wallpaper` and links `~/.config/backgrounds/current`, which
  hyprlock uses as its blurred background.

It is the **only** place the wallpaper changes, and it only runs under Hyprland. Plasma has its own
wallpaper.

| Consumer | File(s) | How it gets colors | Live reload today |
|---|---|---|---|
| waybar | `waybar/.config/waybar/gruvbox.css` (`@define-color`), `style.css` `@import "gruvbox.css"` | named palette | systemd unit, `ExecReload=kill -SIGUSR2 $MAINPID` (`/usr/lib/systemd/user/waybar.service`) |
| swaync | `swaync/.config/swaync/gruvbox.css`, `style.css` `@import` | named palette | `ExecReload=swaync-client --reload-config ; swaync-client --reload-css` |
| swayosd | `swayosd/.config/swayosd/gruvbox.css`, `style.css` `@import` | named palette | started by `uwsm app -- swayosd-server` (`autostart.lua`); no reload flag (`swayosd-server --help`) |
| rofi | `rofi/.config/rofi/gruvbox.rasi` (`gruvbox-<name>`), `config.rasi` `@import "gruvbox.rasi"` | named palette | read on every launch |
| hyprlock | `hyprland/.config/hypr/gruvbox.conf` (`$name`, `$nameAlpha`), `hyprlock.conf` `source = $HOME/.config/hypr/gruvbox.conf` | named palette | read on every launch |
| Hyprland | `hyprland/.config/hypr/gruvbox.lua` (bare hex table), `settings.lua` `local c = require("gruvbox")` for borders and shadow | named palette | `hyprctl reload` |
| kitty | `kitty/.config/kitty/gruvbox-dark.conf` (upstream gruvbox-contrib file), `kitty.conf` `include gruvbox-dark.conf` | 16 ANSI + fg/bg/cursor/selection | single instance (`--single-instance`); no `allow_remote_control`/`listen_on` set |
| zsh | `zsh/.zshrc` `FZF_DEFAULT_OPTS` hard-coded hex; zsh-syntax-highlighting, eza, `ls` use ANSI | hex (fzf), ANSI (rest) | new shells only |
| starship | `starship/.config/starship.toml` `[palettes.gruvbox_dark]`, mostly **dark\*** values plus a custom red `#de6f6d` | own palette (not the shared names) | read every prompt |
| VS Code (Code - OSS) | `code/.config/Code - OSS/User/settings.json` `"workbench.colorTheme": "Gruvbox Dark Medium"`; extension `jdinhlife.gruvbox` (`packages/code-extensions.txt`) | theme extension | — |
| Claude Code status line | `claude/.claude/statusline.sh` truecolor escapes | hard-coded | each render |
| pi | `pi/.pi/agent/themes/gruvbox-dark.json` (`vars` with shared names), `extensions/gruvbox-footer/index.ts` (hex consts) | hard-coded | pi restart (unverified) |
| lazygit | `lazygit/.config/lazygit/config.yml` hex | hard-coded | on launch |
| atuin | `atuin/.config/atuin/themes/gruvbox-dark.toml` hex | hard-coded | on launch |
| bat / delta | `bat/.config/bat/config` `--theme="gruvbox-dark"`; `git/.config/git/delta.gitconfig` `syntax-theme = gruvbox-dark` | built-in syntax theme | on launch |
| nano | `nano/.config/nano/nanorc` color **names** (black, yellow, orange…) | terminal ANSI | follows the kitty palette already |
| GTK apps / KDE | `autostart.lua` sets `adw-gtk3-dark`, `prefer-dark`; Plasma has its own scheme | not Gruvbox | — |

Note: `.gitignore` does not cover `~/.cache` paths; they are outside the repo, so nothing is needed
there.

## 5. Proposed integration design (matugen)

Design only; no code was written.

### 5.1 Trigger
- Extend `wallpaper.sh`: after `awww img … && echo "$pick" > "$STATE"`, call a new
  `~/.config/hypr/scripts/theme-sync.sh "$pick"`, in the background so the 1.2 s awww transition is
  not delayed. Do this for both `next` and `init`; at login, `init` re-renders from the restored
  wallpaper, so the output always matches. matugen can also cache per image (`caching = true`).
- Why not let matugen set the wallpaper (`[config.wallpaper]`): `wallpaper.sh` already owns the
  transition flags, the state file and the hyprlock symlink. One owner is simpler.
- Why not a systemd `.path` unit on `~/.cache/current-wallpaper`: there is only one setter, so a
  direct call is simpler and easier to debug. Reconsider if a second setter ever appears.
- Under Plasma nothing runs: `wallpaper.sh` is only started by Hyprland (`autostart.lua`,
  `binds.lua`).

### 5.2 `theme-sync.sh` (proposed, about 15 lines)
1. `matugen image "$1" --mode dark -c ~/.config/matugen/config.toml --quiet`. If it fails, render
   nothing and keep the previous output; on first run, keep the seeded Gruvbox.
2. Reload: `hyprctl reload`; `systemctl --user reload waybar.service swaync.service`; restart
   swayosd (no reload exists); recolor kitty (see 5.4). rofi, hyprlock and starship pick up changes
   on their next run.

Keeping the reloads in one script, not spread across per-template `post_hook`s, matches the repo's
existing script style. Per-template `post_hook` remains an option.

### 5.3 Templates and outputs
New stow package `matugen/` (add to `LINUX_ONLY`):
- `matugen/.config/matugen/config.toml`;
- `matugen/.config/matugen/templates/*`: one template per palette file, each **a copy of the
  current Gruvbox file with the values replaced by placeholders and the variable names kept**.

All outputs go to `~/.cache/theme/`. That folder is not in the repo, so nothing generated can be
committed.

Slot mapping, a starting point to tune by eye; all are dark-mode roles:

| Our name | matugen source |
|---|---|
| bghard | `colors.surface_container_lowest` |
| bg | `colors.surface` |
| bg1 | `colors.surface_container` |
| bg2 | `colors.surface_container_high` |
| bg3 | `colors.surface_container_highest` |
| bg4 | `colors.outline_variant` |
| gray | `colors.outline` |
| fg4 / fg3 / fg2 | `colors.on_surface_variant`, then steps toward `on_surface` (e.g. `palettes.neutral._80/_85/_90`; tone 85 is not in `DEFAULT_TONES`, so use a `set_lightness`/`blend` filter) |
| fg / fg0 | `colors.on_surface` / `palettes.neutral._95` |
| orange (main accent) | `colors.primary` |
| darkorange | `palettes.primary._40` or `colors.primary \| lighten: -15` (negative amounts unverified) |
| red green yellow blue purple aqua | `[config.custom_colors]` seeded with the Gruvbox bright values, `blend = true` → `colors.red.default.hex` etc. |
| dark\* variants | the same custom colors darkened with a filter, or `<name>_source` blended toward the bright value |

Files (template → output → consumer change):

| Consumer | Output | Consumer change |
|---|---|---|
| waybar, swaync, swayosd | `~/.cache/theme/colors.css` (`@define-color`) | `style.css` `@import` the cache file (an absolute path or a `~` path; which forms GTK accepts is unverified) |
| rofi | `~/.cache/theme/colors.rasi` (`gruvbox-<name>`, keeping the prefix as CLAUDE.md requires) | `config.rasi` `@import` the cache path |
| hyprlock | `~/.cache/theme/hyprlock.conf` (`$name`, `$nameAlpha` via `hex_stripped`) | `hyprlock.conf` `source = $HOME/.cache/theme/hyprlock.conf` |
| Hyprland | `~/.cache/theme/colors.lua` (bare hex) | `gruvbox.lua` becomes a loader: `pcall(dofile, os.getenv("HOME").."/.cache/theme/colors.lua")`, else return the static table. Whether `dofile`/`os.getenv` are available in Hyprland's Lua is **unverified**: test, or follow matugen-themes and write `~/.config/hypr/colors.lua` (a real file next to the stowed ones, possible because of `--no-folding`) |
| kitty | `~/.cache/theme/kitty.conf` (same layout as `gruvbox-dark.conf`: color1 = darkred, color9 = red…) | `kitty.conf` `include ~/.cache/theme/kitty.conf` instead of `gruvbox-dark.conf` |
| starship | `~/.cache/theme/starship.toml` (whole file rendered from a template copy of `starship.toml`) | `zshrc`: `export STARSHIP_CONFIG=~/.cache/theme/starship.toml` if that file exists ([starship docs](https://starship.rs/config/)) |
| fzf | `~/.cache/theme/fzf.zsh` | `zshrc` sources it if present, else keeps the current Gruvbox `FZF_DEFAULT_OPTS` |
| VS Code | `~/.cache/matugen/vscode-colors(.json)` (the extension's fixed paths) | install `haikalllp.matugen-theme`, set `workbench.colorTheme` to its theme. Optional, see open questions |

Leave static Gruvbox for now (open question): Claude status line, pi theme and footer, lazygit,
atuin, bat/delta, GTK/KDE. nano and zsh's ANSI-colored tools follow kitty automatically.

### 5.4 Reload commands (sources)
- **kitty:** recommended: add `allow_remote_control socket-only` and `listen_on unix:@kitty` to
  `kitty.conf`, then `kitten @ --to unix:@kitty set-colors --all --configured ~/.cache/theme/kitty.conf`.
  `--all` changes every window; `--configured` also changes the colors used "for new windows or
  after a reset" (`kitten @ set-colors --help`; remote control needs `allow_remote_control` and a
  `listen_on`/`--to` socket per [kitty remote control docs](https://sw.kovidgoyal.net/kitty/remote-control/)).
  - Alternative: `pkill -USR1 -x kitty` reloads `kitty.conf`, which re-reads the include
    ([kitty conf docs](https://sw.kovidgoyal.net/kitty/conf/)). Whether a reload recolors existing
    windows is unverified; test it.
  - Kitty's docs also say "The configuration is automatically reloaded when modified"; whether that
    covers an included file in `~/.cache` is unverified.
- **waybar:** `systemctl --user reload waybar` (unit `ExecReload` sends SIGUSR2, whose default
  action is `reload` per the [Waybar wiki](https://github.com/Alexays/Waybar/wiki/Configuration)).
  Or set `"reload_style_on_change": true`, which reloads when the style sheet "or any imported css
  files" change (same page).
- **swaync:** `systemctl --user reload swaync` (`ExecReload` runs `swaync-client --reload-css`), or
  `swaync-client -rs` directly.
- **swayosd:** no reload option (`swayosd-server --help`;
  [README](https://github.com/ErikReider/SwayOSD) only documents `style.css`). Restart it: `pkill -x
  swayosd-server; uwsm app -- swayosd-server &`. Making it a systemd unit attached like waybar would
  be cleaner; open question.
- **Hyprland:** `hyprctl reload`. If `gruvbox.lua` is loaded with `require`, Lua's module cache may
  keep the old table across reloads (unverified for Hyprland). Another reason for the `dofile`
  loader, or a `hyprctl config full-reload`-style command (reported added in 0.55.3, unverified).
- **hyprlock, rofi:** nothing; both read their config at launch.
- **starship:** nothing; config is read for each prompt.
- **VS Code:** the extension watches its files ("File Watcher … Polling Fallback every 5 seconds",
  [Open VSX README](https://open-vsx.org/extension/haikalllp/matugen-theme)).

### 5.5 Fallback to static Gruvbox
- The repo keeps today's Gruvbox files as the source of truth for the static look, so CLAUDE.md's
  palette conventions stay valid.
- `bootstrap.sh` seeds `~/.cache/theme/` by copying the static Gruvbox files **only when a file is
  missing** (`[ -e ] || cp`). That keeps re-runs idempotent: no new files, no backups. It also means
  every consumer works before the first wallpaper change and in a fresh Plasma session.
- `theme-sync.sh gruvbox` (or a toggle) copies the static files back over the cache and reloads: a
  manual "back to Gruvbox" switch.
- If matugen finds no good color (grayscale wallpaper), `fallback_color = "#fe8019"` (Gruvbox
  orange) keeps the accent familiar (`fallback_color` key, `example/config.toml`).

### 5.6 bootstrap and package changes (design)
- `packages/arch.txt`: add `matugen` under "Hyprland desktop".
- `bootstrap.sh`: add `matugen` to `LINUX_ONLY`. Add a `setup_theme_cache` step (seed only if
  missing, end with `return 0`). If kitty remote control is used, no extra unit is needed.
- `packages/code-extensions.txt`: optionally add `haikalllp.matugen-theme`, keeping `jdinhlife.gruvbox`.
- CLAUDE.md "Colors" section: document the cache include and the template ↔ static-file pairing.
  Also add the new `theme-sync.sh` to the shellcheck line.

### 5.7 Risks
- **Readability:** Material roles are built for readable pairs (on_surface on surface and so on),
  and `--contrast` raises contrast further. Harmonized custom colors keep their tone, so red text
  stays readable on `bg`. Risky spots: the hand-derived `fg2..fg4` and `dark*` slots, and the
  starship segments, which put `fg0` on mid-tone colors. Check a few wallpapers (e.g. `Lavender.png`,
  `Bad Moon Rising.png`) before relying on it.
- **Identity:** the desktop stops looking like Gruvbox. Orange as main accent becomes "the
  wallpaper's primary".
- **KDE session:** kitty, starship, fzf and VS Code are shared between sessions, so Plasma would show
  the last Hyprland wallpaper's colors. Harmless, but inconsistent (see open questions).
- **Idempotency:** generation never runs in `bootstrap.sh`, and seeding is only-if-missing, so
  re-running creates nothing and backs up nothing. Generated files never live under a stow package.
  `prepare_package` is unaffected unless we use `~/.config/hypr/colors.lua`, which would be a real
  file in a stow target folder; the repo must then never add a file with that name.
- **VS Code extension:** single maintainer, small. If it disappears, the `jdinhlife.gruvbox` fallback
  still works.
- **Template drift:** each palette file now exists twice (static + template). A small check could
  diff the variable names; that would be a later step.

## 6. Open questions for the user
1. Should the **whole** desktop follow the wallpaper, or keep Gruvbox structure and only tint it
   (matugen `custom_colors` blending / hellwal `--override-colors`)? This decides how far from
   Gruvbox the result goes.
2. Which consumers are in scope? Proposed: Hyprland borders, waybar, swaync, swayosd, rofi, hyprlock,
   kitty, starship, fzf, VS Code. Out for now: the Claude status line, pi, lazygit, atuin, bat/delta,
   GTK/KDE.
3. VS Code: switch to a wallpaper-following theme extension, or keep Gruvbox in the editor?
4. Under Plasma, should shared apps (kitty, starship, VS Code) stay on static Gruvbox? That needs a
   session check, e.g. `XDG_CURRENT_DESKTOP`, in `zshrc`, and a kitty include that differs per
   session.
5. Is enabling kitty remote control (socket-only, abstract socket) acceptable, or try SIGUSR1 first?
6. Should swayosd become a systemd user service (like waybar) so it can be reloaded or restarted
   cleanly?
7. Material You's single-hue look versus wallust's image-sampled colors: try both on a few
   wallpapers before deciding? Both can use the same template structure.

### Decisions (2026-12-21)

1. The whole desktop follows the wallpaper.
2. Every consumer we can theme is in scope, including the ones listed above as "out for now".
3. VS Code switches to the wallpaper-following extension.
4. Plasma follows the wallpaper too: shared apps match it in both sessions. The trigger must
   therefore also catch wallpaper changes made by Plasma, not only `wallpaper.sh`.
5. Enabling kitty remote control is fine.
6. swayosd becomes a systemd user service.
7. Compare matugen and wallust on the repo's wallpapers before choosing.

## 7. Sources
Repos and code (cloned shallowly and read under the scratchpad):
- matugen: https://github.com/InioX/matugen (README.md, CHANGELOG.md, example/config.toml,
  example/colors.whatever-extension, src/template.rs, src/scheme.rs, src/color/color.rs,
  src/color/base16.rs, src/util/config.rs, src/util/arguments.rs, src/util/color.rs, src/main.rs,
  src/wallpaper/mod.rs)
- matugen-themes: https://github.com/InioX/matugen-themes (README.md, templates/)
- wallust: https://codeberg.org/explosion-mental/wallust (README.md, docs/hooks.md, docs/v4.md; tag
  3.5.2: wallust.toml, docs/templates/*.md, docs/config/template.md, docs/parameters/*.md,
  man/wallust.1, man/wallust-run.1, man/wallust-theme.1, Cargo.toml); releases API
  https://codeberg.org/api/v1/repos/explosion-mental/wallust/releases
- pywal16: https://github.com/eylles/pywal16 (README.md, setup.py, pywal/__main__.py,
  pywal/reload.py, pywal/wallpaper.py, pywal/backends/, pywal/templates/, pywal/util.py)
- pywal: https://github.com/dylanaraps/pywal
- hellwal: https://github.com/danihek/hellwal (README.md, templates/)
- wpgtk: https://github.com/deviantfero/wpgtk (setup.py, tags)
- GitHub REST API repo/release metadata: https://api.github.com/repos/{InioX/matugen,
  eylles/pywal16, dylanaraps/pywal, danihek/hellwal, deviantfero/wpgtk,
  luisbocanegra/kde-material-you-colors, hyprland-community/pyprland, jmylchreest/tinct,
  prime-run/wallrust}

Packages:
- https://archlinux.org/packages/extra/x86_64/matugen (also `pacman -Si matugen` locally)
- AUR RPC: https://aur.archlinux.org/rpc/v5/info?arg[]=… for wallust, wallust-git, python-pywal,
  python-pywal16, hellwal, wpgtk, matugen-bin, kde-material-you-colors, pyprland, tinct-bin,
  wallrust

Consumer docs:
- kitty: https://sw.kovidgoyal.net/kitty/conf/, https://sw.kovidgoyal.net/kitty/remote-control/,
  https://sw.kovidgoyal.net/kitty/changelog/, local `kitten @ set-colors --help` (kitty 0.51.1)
- Waybar: https://github.com/Alexays/Waybar/wiki/Configuration; local
  /usr/lib/systemd/user/waybar.service
- swaync: local `swaync-client --help` (0.12.7), /usr/lib/systemd/user/swaync.service
- SwayOSD: https://github.com/ErikReider/SwayOSD (README), local `swayosd-server --help` (0.3.2)
- starship: https://starship.rs/config/
- Hyprland: https://wiki.hypr.land/0.56.0/configuring/Start/ ("Since Hyprland 0.55, hyprlang is
  deprecated in favor of lua"); hyprpaper https://github.com/hyprwm/hyprpaper; hyprtoolkit
  https://wiki.hypr.land/0.53.0/hypr-ecosystem/hyprtoolkit/
- pyprland: https://hyprland-community.github.io/pyprland/wallpapers_templates.html
- KDE: https://lxr.kde.org/source/plasma/plasma-workspace/kcms/colors/colors.cpp,
  https://bugs.kde.org/show_bug.cgi?id=457861, https://bugs.kde.org/show_bug.cgi?id=506018,
  https://github.com/luisbocanegra/kde-material-you-colors; local `plasma-apply-colorscheme --help`
- VS Code extensions (Open VSX API and READMEs): https://open-vsx.org/extension/haikalllp/matugen-theme,
  https://open-vsx.org/extension/saatvik333/wallust-theme,
  https://open-vsx.org/extension/dlasagno/wal-theme

Repo facts: file paths cited inline in section 4 (`hyprland/.config/hypr/scripts/wallpaper.sh`,
`autostart.lua`, `binds.lua`, `settings.lua`, `hyprlock.conf`, `gruvbox.conf`, `gruvbox.lua`, the
`gruvbox.css` files, `rofi/.config/rofi/*.rasi`, `kitty/.config/kitty/*`, `starship/.config/starship.toml`,
`zsh/.zshrc`, `code/.config/Code - OSS/User/settings.json`, `packages/*.txt`, `bootstrap.sh`).
