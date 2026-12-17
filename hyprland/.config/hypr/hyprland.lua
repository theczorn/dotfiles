-- Hyprland entry point. Each require() loads a file from this folder:
--   settings.lua   monitor, look and feel, keyboard and mouse
--   autostart.lua  programs started when Hyprland starts
--   binds.lua      keyboard shortcuts
--   rules.lua      per-app window rules
-- Hyprland reloads automatically when you save any of these files.
require("settings")
require("autostart")
require("binds")
require("rules")
