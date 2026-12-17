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

# fzf colors (Gruvbox Dark) — also used by the fzf-tab completion menu
export FZF_DEFAULT_OPTS=" \
--color=bg+:#3c3836,bg:#282828,spinner:#8ec07c,hl:#83a598 \
--color=fg:#bdae93,header:#83a598,info:#fabd2f,pointer:#8ec07c \
--color=marker:#fe8019,fg+:#ebdbb2,prompt:#fabd2f,hl+:#83a598 \
--color=selected-bg:#504945 \
--multi"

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
