-- Kitty runs as one background process ("single instance") so new terminal
-- windows open instantly. binds.lua opens windows in this same instance.
local terminal_server = "kitty --single-instance --start-as=hidden"

-- Dark mode for GTK (GNOME-style) apps, and the same cursor as KDE.
hl.exec_cmd('gsettings set org.gnome.desktop.interface color-scheme "prefer-dark"')
hl.exec_cmd('gsettings set org.gnome.desktop.interface gtk-theme "adw-gtk3-dark"')
hl.exec_cmd('gsettings set org.gnome.desktop.interface cursor-theme "breeze_cursors"')

hl.on("hyprland.start", function()
  -- xdg-desktop-portal.service has Requisite=graphical-session.target, which
  -- Hyprland never activates on its own. Without it the portal refuses to start,
  -- so any app that registers with the portal (ksecretd, swaync) fails with
  -- "Could not activate remote peer 'org.freedesktop.portal.Desktop'".
  -- graphical-session.target itself has RefuseManualStart=yes, so we start our
  -- hyprland-session.target (BindsTo it), which pulls it up as a dependency.
  -- Import env into the user bus first so portal-activated services inherit it.
  hl.exec_cmd("dbus-update-activation-environment --systemd --all")
  hl.exec_cmd("systemctl --user start hyprland-session.target")
  hl.exec_cmd(terminal_server)
  -- The pop-up that asks for your password when an app needs admin rights.
  hl.exec_cmd("systemctl --user start hyprpolkitagent")
  -- KDE Wallet (saved Wi-Fi and app passwords) is unlocked by your login
  -- password. Plasma runs this step itself; Hyprland does not, so do it here.
  hl.exec_cmd("/usr/lib/pam_kwallet_init")
  hl.exec_cmd("hyprctl setcursor breeze_cursors 24")
  -- Clipboard history for Super+Shift+V (text and images).
  hl.exec_cmd("wl-paste --type text --watch cliphist store &")
  hl.exec_cmd("wl-paste --type image --watch cliphist store &")
  hl.exec_cmd("~/.config/hypr/scripts/wallpaper.sh init")
  -- Top bar, notifications, volume bubble, idle/lock manager.
  hl.exec_cmd("waybar & swaync & swayosd-server & hypridle")
end)
