# ~/.zshrc — read by zsh every time you open a terminal.
# After editing, run `exec zsh` (or open a new terminal) to load the changes.

export XDG_CONFIG_HOME=${XDG_CONFIG_HOME:=$HOME/.config}
export XDG_CACHE_HOME=${XDG_CACHE_HOME:-$HOME/.cache}

# Homebrew (macOS only; skipped on Linux)
if [[ -f "/opt/homebrew/bin/brew" && -z "$HOMEBREW_PREFIX" ]] then
  eval "$(/opt/homebrew/bin/brew shellenv)"
fi

# ---------------------------------------------------------------------------
# Plugins (zinit downloads and updates them; `update-all -z` updates them)
# ---------------------------------------------------------------------------
ZINIT_HOME="${XDG_DATA_HOME:-${HOME}/.local/share}/zinit/zinit.git"

if [[ -z "$__ZINIT_LOADED" ]]; then
  # Download zinit the first time
  [ ! -d $ZINIT_HOME ] && mkdir -p "$(dirname $ZINIT_HOME)"
  [ ! -d $ZINIT_HOME/.git ] && git clone https://github.com/zdharma-continuum/zinit.git "$ZINIT_HOME"

  source "${ZINIT_HOME}/zinit.zsh"

  zinit light zsh-users/zsh-syntax-highlighting   # commands turn green/red as you type
  zinit light zsh-users/zsh-completions           # Tab completion for hundreds of programs
  zinit light zsh-users/zsh-autosuggestions       # grey suggestion from history; press → to accept
  zinit light Aloxaf/fzf-tab                      # Tab opens a searchable menu

  # Oh My Zsh extras
  zinit snippet OMZP::sudo                # press Esc twice to re-run the last command with sudo
  zinit snippet OMZP::command-not-found   # suggests the package for a missing command (uses pkgfile)

  autoload -Uz compinit && compinit
  zinit cdreplay -q

  __ZINIT_LOADED=1
fi

# ---------------------------------------------------------------------------
# History
# ---------------------------------------------------------------------------
HISTSIZE=5000
HISTFILE=~/.zsh_history
SAVEHIST=$HISTSIZE
HISTDUP=erase
setopt appendhistory
setopt sharehistory
setopt hist_ignore_space        # commands starting with a space are not saved
setopt hist_ignore_all_dups
setopt hist_save_no_dups
setopt hist_ignore_dups
setopt hist_find_no_dups

# ---------------------------------------------------------------------------
# Completion menu styling
# ---------------------------------------------------------------------------
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}'   # case-insensitive
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
zstyle ':completion:*' menu no
zstyle ':fzf-tab:complete:cd:*' fzf-preview 'ls --color $realpath'
zstyle ':fzf-tab:complete:__zoxide_z:*' fzf-preview 'ls --color $realpath'

# ---------------------------------------------------------------------------
# Prompt (Starship, Gruvbox Rainbow design)
# ---------------------------------------------------------------------------
# Check for the starship_precmd function rather than an env var (which tmux inherits)
if command -v starship &>/dev/null && ! typeset -f starship_precmd >/dev/null; then
  STARSHIP_CONFIG=${XDG_CONFIG_HOME}/starship.toml
  # theme-sync's copy, recolored from the wallpaper (read again at every prompt)
  [[ -r ~/.cache/theme/starship.toml ]] && STARSHIP_CONFIG=~/.cache/theme/starship.toml
  export STARSHIP_CONFIG
  eval "$(starship init zsh)"
fi

# ---------------------------------------------------------------------------
# Default editor: nano (git commit messages, sudoedit, etc.)
# ---------------------------------------------------------------------------
export EDITOR=nano
export VISUAL=nano

# ---------------------------------------------------------------------------
# update-all: update everything (see zsh/.scripts/update-all-dependencies.sh)
# ---------------------------------------------------------------------------
# A function, not an alias: alias arguments are appended after the whole
# expansion, so `update-all -h` would pass -h to `exec zsh` instead of the
# script. exec replaces this shell rather than re-sourcing .zshrc into an
# already-initialised one, which would re-run compinit and re-register hooks.
update-all() {
  ~/.scripts/update-all-dependencies.sh "$@" && exec zsh
}

# ---------------------------------------------------------------------------
# Listing files: eza (icons, colors, git status) with a plain fallback
# ---------------------------------------------------------------------------
if (( $+commands[eza] )); then
  alias ls='eza --icons=always --group-directories-first --color=always'
  alias la='eza --icons=always --group-directories-first -lhgmUa --time-style=long-iso --git --color=always'
else
  alias ls='ls --color'
  alias la='ls -la --color'
fi

# ---------------------------------------------------------------------------
# fzf (fuzzy finder): Ctrl+T = pick a file, Alt+C = jump into a folder
# ---------------------------------------------------------------------------
if [[ ! "$PATH" == *$HOME/.fzf/bin* ]]; then
  PATH="${PATH:+${PATH}:}$HOME/.fzf/bin"
fi

# fzf colors and options — also used by the fzf-tab completion menu. fzf reads
# the file every time it starts, so theme-sync's wallpaper-colored copy reaches
# shells that are already open. Gruvbox Dark until that copy exists.
export FZF_DEFAULT_OPTS_FILE=~/.config/fzf/gruvbox.fzfrc
[[ -r ~/.cache/theme/fzfrc ]] && FZF_DEFAULT_OPTS_FILE=~/.cache/theme/fzfrc

# lazygit: theme-sync's copy of its config, recolored from the wallpaper
[[ -r ~/.cache/theme/lazygit.yml ]] && export LG_CONFIG_FILE=~/.cache/theme/lazygit.yml

# Only initialize fzf once (check if fzf widgets are already loaded)
if command -v fzf &>/dev/null && ! bindkey | grep -q "fzf-file-widget"; then
  source <(fzf --zsh)
fi

# ---------------------------------------------------------------------------
# atuin: Ctrl+R opens a full-screen search of every command you've run.
# The ↑ key stays zsh's normal history (--disable-up-arrow).
# Must come after the fzf block so atuin's Ctrl+R wins.
# ---------------------------------------------------------------------------
if command -v atuin &>/dev/null && ! typeset -f _atuin_search_widget >/dev/null; then
  eval "$(atuin init zsh --disable-up-arrow)"
fi

# ---------------------------------------------------------------------------
# zoxide: `cd` remembers folders, so `cd dotf` jumps to ~/dotfiles
# ---------------------------------------------------------------------------
if command -v zoxide &>/dev/null && ! typeset -f __zoxide_z >/dev/null; then
  eval "$(zoxide init zsh)"

  # A cd wrapper that falls back to the built-in cd.
  # Skip zoxide in non-interactive shells (scripts, Claude Code's Bash tool):
  # they source a snapshot of this function without zoxide's chpwd hook, which
  # makes zoxide print a spurious "configuration issue" doctor warning.
  cd() {
    if [[ -o interactive ]] && typeset -f __zoxide_z >/dev/null; then
      __zoxide_z "$@"
    else
      builtin cd "$@"
    fi
  }
fi

# ---------------------------------------------------------------------------
# PATH: personal scripts and tools installed per-user (Claude Code lives here)
# ---------------------------------------------------------------------------
if [[ -d "$HOME/.local/bin" && ! "$PATH" == *$HOME/.local/bin* ]]; then
  export PATH="$HOME/.local/bin:$PATH"
fi

# Per-machine secrets and settings that never go in git (create it yourself)
[[ -f "$HOME/.local_env" ]] && source "$HOME/.local_env"

# ---------------------------------------------------------------------------
# System info when the first terminal opens (not in nested shells)
# ---------------------------------------------------------------------------
if (( $+commands[fastfetch] )) && [[ $SHLVL -eq 1 ]]; then
  fastfetch --config neofetch
fi

# ---------------------------------------------------------------------------
# Custom Keybinds
# ---------------------------------------------------------------------------
  # Del / Backspace delete the selection if there is one, else one character
  _sel-delete-char() { if (( REGION_ACTIVE )); then zle kill-region; else zle delete-char; fi }
  _sel-backward-delete-char() { if (( REGION_ACTIVE )); then zle kill-region; else zle backward-delete-char; fi }
  zle -N _sel-delete-char
  zle -N _sel-backward-delete-char
  bindkey '^[[3~' _sel-delete-char
  bindkey '^?'    _sel-backward-delete-char
  # Typing replaces the selection
  _sel-self-insert() { (( REGION_ACTIVE )) && zle kill-region; zle .self-insert }
  zle -N self-insert _sel-self-insert
  # Ctrl+Shift+C copies the selection to the clipboard (OSC 52). Kitty sends this
  # key here only when nothing is selected with the mouse (copy_or_noop in kitty.conf).
  _sel-copy() {
    (( REGION_ACTIVE )) || return 0
    local a=$(( MARK < CURSOR ? MARK : CURSOR )) b=$(( MARK > CURSOR ? MARK : CURSOR ))
    printf '\e]52;c;%s\a' "$(print -rn -- "${BUFFER[a+1,b]}" | base64 | tr -d '\n')" > /dev/tty
  }
  zle -N _sel-copy
  bindkey '^[[99;6u' _sel-copy
  # Pasting replaces the selection
  _sel-bracketed-paste() { (( REGION_ACTIVE )) && zle kill-region; zle .bracketed-paste }
  zle -N bracketed-paste _sel-bracketed-paste
  # Moving without Shift clears the selection. _sel-move-<widget> runs <widget>.
  _sel-move() { REGION_ACTIVE=0; zle ${WIDGET#_sel-move-} }
  zle -N _sel-move-beginning-of-line _sel-move
  zle -N _sel-move-end-of-line       _sel-move
  zle -N _sel-move-backward-char     _sel-move
  zle -N _sel-move-forward-char      _sel-move
  # Home (normal mode, application mode, tmux/screen)
  bindkey '^[[H'     _sel-move-beginning-of-line
  bindkey '^[OH'     _sel-move-beginning-of-line
  bindkey '^[[1~'    _sel-move-beginning-of-line
  # End
  bindkey '^[[F'     _sel-move-end-of-line
  bindkey '^[OF'     _sel-move-end-of-line
  bindkey '^[[4~'    _sel-move-end-of-line
  # Left / Right (normal mode, application mode)
  bindkey '^[[D'     _sel-move-backward-char
  bindkey '^[OD'     _sel-move-backward-char
  bindkey '^[[C'     _sel-move-forward-char
  bindkey '^[OC'     _sel-move-forward-char
  # Shift+Home/End/Left/Right select; moving back over the selection shrinks it.
  # _sel-extend-<widget> starts a selection if there is none, then runs <widget>.
  _sel-extend() { (( REGION_ACTIVE )) || zle set-mark-command; zle ${WIDGET#_sel-extend-} }
  zle -N _sel-extend-beginning-of-line _sel-extend
  zle -N _sel-extend-end-of-line       _sel-extend
  zle -N _sel-extend-backward-char     _sel-extend
  zle -N _sel-extend-forward-char      _sel-extend
  bindkey '^[[1;2H'  _sel-extend-beginning-of-line
  bindkey '^[[1;2F'  _sel-extend-end-of-line
  bindkey '^[[1;2D'  _sel-extend-backward-char
  bindkey '^[[1;2C'  _sel-extend-forward-char
