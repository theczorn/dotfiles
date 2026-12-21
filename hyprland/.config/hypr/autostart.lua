-- Kitty runs as one background process ("single instance") so new terminal
-- windows open instantly. binds.lua opens windows in this same instance.
local terminal_server = "uwsm app -- kitty --single-instance --start-as=hidden"

-- Dark mode for GTK (GNOME-style) apps, and the same cursor as KDE.
hl.exec_cmd('gsettings set org.gnome.desktop.interface color-scheme "prefer-dark"')
hl.exec_cmd('gsettings set org.gnome.desktop.interface gtk-theme "adw-gtk3-dark"')
hl.exec_cmd('gsettings set org.gnome.desktop.interface cursor-theme "default"')

hl.on("hyprland.start", function()
  -- uwsm has already started graphical-session.target and passed the
  -- environment to systemd and D-Bus, so the portal and other services can start.
  -- The top bar, notifications, idle/lock manager and the admin-password pop-up
  -- (waybar, swaync, hypridle, hyprpolkitagent) are systemd services that
  -- bootstrap.sh attaches to this session. Everything below that keeps running
  -- starts through "uwsm app --", so each gets its own unit and a crash or
  -- out-of-memory kill takes down only that program, not Hyprland.
  hl.exec_cmd(terminal_server)
  -- KDE Wallet (saved Wi-Fi and app passwords) is unlocked by your login
  -- password. Plasma runs this step itself; Hyprland does not, so do it here.
  hl.exec_cmd("/usr/lib/pam_kwallet_init")
  hl.exec_cmd("hyprctl setcursor default 24")
  -- Clipboard history for Super+Shift+V (text and images).
  hl.exec_cmd("uwsm app -- wl-paste --type text --watch cliphist store")
  hl.exec_cmd("uwsm app -- wl-paste --type image --watch cliphist store")
  hl.exec_cmd("uwsm app -- ~/.config/hypr/scripts/wallpaper.sh init")
  -- Volume bubble.
  hl.exec_cmd("uwsm app -- swayosd-server")
end)
