#!/usr/bin/env bash
# Power menu (wlogout): Log out, Reboot, Shut down as one row of square tiles
# centered on the focused monitor. Run again while open to close it.
# Opened by Super+M and the power button in the notification panel.
pkill -x wlogout && exit 0

tile=260
read -r w h < <(hyprctl monitors -j |
  jq -r '.[] | select(.focused) | "\(.width / .scale | floor) \(.height / .scale | floor)"')
x=$(( (w - 3 * tile) / 2 ))
y=$(( (h - tile) / 2 ))

exec wlogout -b 3 -L "$x" -R "$x" -T "$y" -B "$y"
