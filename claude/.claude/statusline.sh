#!/usr/bin/env bash
# shellcheck disable=SC2034  # full color palette below; not every color is used
# Claude Code status line — Gruvbox Dark powerline style.
# Reads session JSON on stdin; prints path/branch on line 1, model + usage on line 2.
# Requires a Nerd Font in your terminal.

input=$(cat)

# Gruvbox Dark — truecolor ANSI (full palette; not every color is used)
BG_BGHARD='\033[48;2;29;32;33m'
BG_BG='\033[48;2;40;40;40m'
BG_BG1='\033[48;2;60;56;54m'
BG_BG2='\033[48;2;80;73;69m'
BG_BG3='\033[48;2;102;92;84m'
BG_BG4='\033[48;2;124;111;100m'
BG_GRAY='\033[48;2;146;131;116m'
BG_FG4='\033[48;2;168;153;132m'
BG_FG3='\033[48;2;189;174;147m'
BG_FG2='\033[48;2;213;196;161m'
BG_FG='\033[48;2;235;219;178m'
BG_FG0='\033[48;2;251;241;199m'
BG_RED='\033[48;2;251;73;52m'
BG_GREEN='\033[48;2;184;187;38m'
BG_YELLOW='\033[48;2;250;189;47m'
BG_BLUE='\033[48;2;131;165;152m'
BG_PURPLE='\033[48;2;211;134;155m'
BG_AQUA='\033[48;2;142;192;124m'
BG_ORANGE='\033[48;2;254;128;25m'
BG_DARKRED='\033[48;2;204;36;29m'
BG_DARKGREEN='\033[48;2;152;151;26m'
BG_DARKYELLOW='\033[48;2;215;153;33m'
BG_DARKBLUE='\033[48;2;69;133;136m'
BG_DARKPURPLE='\033[48;2;177;98;134m'
BG_DARKAQUA='\033[48;2;104;157;106m'
BG_DARKORANGE='\033[48;2;214;93;14m'

FG_BGHARD='\033[38;2;29;32;33m'
FG_BG='\033[38;2;40;40;40m'
FG_BG1='\033[38;2;60;56;54m'
FG_BG2='\033[38;2;80;73;69m'
FG_BG3='\033[38;2;102;92;84m'
FG_BG4='\033[38;2;124;111;100m'
FG_GRAY='\033[38;2;146;131;116m'
FG_FG4='\033[38;2;168;153;132m'
FG_FG3='\033[38;2;189;174;147m'
FG_FG2='\033[38;2;213;196;161m'
FG_FG='\033[38;2;235;219;178m'
FG_FG0='\033[38;2;251;241;199m'
FG_RED='\033[38;2;251;73;52m'
FG_GREEN='\033[38;2;184;187;38m'
FG_YELLOW='\033[38;2;250;189;47m'
FG_BLUE='\033[38;2;131;165;152m'
FG_PURPLE='\033[38;2;211;134;155m'
FG_AQUA='\033[38;2;142;192;124m'
FG_ORANGE='\033[38;2;254;128;25m'
FG_DARKRED='\033[38;2;204;36;29m'
FG_DARKGREEN='\033[38;2;152;151;26m'
FG_DARKYELLOW='\033[38;2;215;153;33m'
FG_DARKBLUE='\033[38;2;69;133;136m'
FG_DARKPURPLE='\033[38;2;177;98;134m'
FG_DARKAQUA='\033[38;2;104;157;106m'
FG_DARKORANGE='\033[38;2;214;93;14m'

# Wallpaper colors from theme-sync's palette ("name=rrggbb"), when it exists,
# replace the Gruvbox values above (red -> BG_RED / FG_RED, and so on).
PALETTE="$HOME/.cache/theme/palette"
if [ -r "$PALETTE" ]; then
  while read -r name hex; do
    rgb="$((16#${hex:0:2}));$((16#${hex:2:2}));$((16#${hex:4:2}))"
    printf -v "BG_$name" '\\033[48;2;%sm' "$rgb"
    printf -v "FG_$name" '\\033[38;2;%sm' "$rgb"
  done < <(awk -F= '/^[a-z0-9]+=[0-9a-fA-F]{6}$/ { print toupper($1), $2 }' "$PALETTE")
fi

BOLD='\033[1m'
RESET='\033[0m'

# Nerd Font glyphs
SEP=$''         # right rounded cap
CAP_L=$''       # left rounded cap
CAP_R=$''       # right rounded cap
ICON_DIR=$''    # folder
ICON_BRANCH=$''  # git branch
ICON_MODEL=$'󰍛'    # chip
ICON_5H=$''     # clock
ICON_7D=$''     # calendar
ICON_CTX=$'󰆅'    # context window
ICON_EFFORT=$'󰓅'  # speedometer
ICON_DIFF=$''     # diff
ICON_COST=$''   # dollar

# Extract all fields in one jq pass (unit separator handles empties)
IFS=$'\x1f' read -r DIR MODEL EFFORT ADDED REMOVED FIVE_H SEVEN_D CTX COST < <(
  echo "$input" | jq -r '[
    (.workspace.current_dir // .cwd // ""),
    (.model.display_name // .model // ""),
    (.effort.level // ""),
    (.cost.total_lines_added // ""),
    (.cost.total_lines_removed // ""),
    (.rate_limits.five_hour.used_percentage // ""),
    (.rate_limits.seven_day.used_percentage // ""),
    (.context_window.used_percentage // ""),
    (.cost.total_cost_usd // "")
  ] | join("")'
)

DIR_NAME=""
[ -n "$DIR" ] && DIR_NAME=$(basename "$DIR")

GIT_BRANCH=""
if [ -n "$DIR" ]; then
  GIT_BRANCH=$(git -C "$DIR" symbolic-ref --short -q HEAD 2>/dev/null \
    || git -C "$DIR" describe --tags --exact-match 2>/dev/null \
    || git -C "$DIR" rev-parse --short HEAD 2>/dev/null)
fi

# Pick BG|FG colors for a percentage (0-100).
pct_color() {
  local n
  n=$(printf '%.0f' "$1" 2>/dev/null) || n=0
  if   [ "$n" -ge 80 ]; then printf '%s|%s' "$BG_ORANGE"  "$FG_ORANGE"
  elif [ "$n" -ge 50 ]; then printf '%s|%s' "$BG_YELLOW" "$FG_YELLOW"
  else                       printf '%s|%s' "$BG_GREEN"  "$FG_GREEN"
  fi
}

LINE1=""
LAST_FG=""

# Append a segment to line 1; left cap on the first segment, powerline arrow otherwise.
append_segment() {
  local bg="$1" fg="$2" content="$3"
  if [ -z "$LAST_FG" ]; then
    LINE1="${RESET}${fg}${CAP_L}${bg}${FG_FG0}${BOLD}${content}"
  else
    LINE1="${LINE1}${LAST_FG}${bg}${SEP}${FG_FG0}${BOLD} ${content}"
  fi
  LAST_FG="$fg"
}

LINE2=""

# Append a segment to line 2: transparent background, segment color as text color.
append_plain() {
  local fg="$1" content="$2"
  [ -n "$LINE2" ] && LINE2="${LINE2}  "
  LINE2="${LINE2}${RESET}${fg}${BOLD}${content}${RESET}"
}

# Segment colors and light text as in the starship prompt (starship.toml)
[ -n "$DIR_NAME"   ] && append_segment "$BG_DARKYELLOW" "$FG_DARKYELLOW" "${ICON_DIR} ${DIR_NAME}"
[ -n "$GIT_BRANCH" ] && append_segment "$BG_DARKAQUA" "$FG_DARKAQUA" "${ICON_BRANCH} ${GIT_BRANCH}"

if [ "${ADDED:-0}" -gt 0 ] 2>/dev/null || [ "${REMOVED:-0}" -gt 0 ] 2>/dev/null; then
  append_segment "$BG_BG1" "$FG_BG1" "${ICON_DIFF} +${ADDED:-0} -${REMOVED:-0}"
fi

[ -n "$MODEL"  ] && append_plain "$FG_ORANGE"    "${ICON_MODEL} ${MODEL}"
[ -n "$EFFORT" ] && append_plain "$FG_BLUE" "${ICON_EFFORT} ${EFFORT}"

add_pct() {
  local icon="$1" pct="$2"
  [ -z "$pct" ] && return
  local n; n=$(printf '%.0f' "$pct" 2>/dev/null) || n=0
  IFS='|' read -r bg fg <<<"$(pct_color "$pct")"
  append_plain "$fg" "${icon} ${n}%"
}

add_pct "$ICON_CTX" "$CTX"
add_pct "$ICON_5H"  "$FIVE_H"
add_pct "$ICON_7D"  "$SEVEN_D"

if [ -n "$COST" ] && awk -v c="$COST" 'BEGIN { exit !(c+0 > 0) }'; then
  COST_FMT=$(awk -v c="$COST" 'BEGIN { printf "%.4f", c+0 }')
  append_plain "$FG_AQUA" "${ICON_COST} ${COST_FMT}"
fi

# Right rounded cap on line 1
[ -n "$LAST_FG" ] && LINE1="${LINE1}${RESET}${LAST_FG}${CAP_R}${RESET}"

[ -n "$LINE1" ] && printf '%b\n' "$LINE1"
[ -n "$LINE2" ] && printf '%b\n' "$LINE2"
