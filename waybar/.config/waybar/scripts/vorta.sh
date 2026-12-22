#!/usr/bin/env bash
# Waybar: show a pill while Vorta has borg doing real work; hidden otherwise.
# Vorta's quick list/info refreshes are ignored so the pill doesn't flicker.
op=$(ps -C borg -o args= | awk '{
  for (i = 1; i <= NF; i++) if ($i ~ /\/borg$/) {
    for (j = i + 1; j <= NF; j++) if ($j !~ /^-/) { print $j; exit }
  }
}')

case "$op" in
  create)  label="Backing up" ;;
  prune)   label="Pruning" ;;
  compact) label="Compacting" ;;
  check)   label="Checking" ;;
  extract) label="Restoring" ;;
  *) printf '{"text":""}\n'; exit 0 ;;
esac

printf '{"text":"<span size=\\"13.5pt\\">󰁯</span> %s","tooltip":"Vorta: borg %s running","class":"%s"}\n' "$label" "$op" "$op"
