-- Keyboard shortcuts. SUPER is the Windows key.
-- "uwsm app --" runs each app in its own systemd unit (see autostart.lua).
local terminal = "uwsm app -- kitty --single-instance"
local file_manager = "uwsm app -- dolphin"
local menu = "rofi -show drun"
local windows = "rofi -show window"
local main_mod = "SUPER"
local super_shift = "SUPER + SHIFT"

-- Open things
hl.bind(main_mod .. " + RETURN", hl.dsp.exec_cmd(terminal))
hl.bind(main_mod .. " + A", hl.dsp.exec_cmd(terminal))
hl.bind(main_mod .. " + E", hl.dsp.exec_cmd(file_manager))
hl.bind(main_mod .. " + SPACE", hl.dsp.exec_cmd(menu))
hl.bind(main_mod .. " + TAB", hl.dsp.exec_cmd(windows))

-- Closing windows
-- close() asks the app to close, so it can offer to save your work.
-- kill() ends the app at once (unsaved work is lost): only for frozen apps.
hl.bind(main_mod .. " + Q", hl.dsp.window.close())
hl.bind(main_mod .. " + W", hl.dsp.window.close())
hl.bind(super_shift .. " + Q", hl.dsp.window.kill())

-- Arranging windows
hl.bind(main_mod .. " + F", hl.dsp.window.fullscreen({ action = "toggle" }))
hl.bind(main_mod .. " + V", hl.dsp.window.float({ action = "toggle" }))
hl.bind(main_mod .. " + P", hl.dsp.window.pseudo())
hl.bind(main_mod .. " + R", hl.dsp.layout("togglesplit"))

-- Move focus between windows: vim-style letters or arrow keys
hl.bind(main_mod .. " + H", hl.dsp.focus({ direction = "l" }))
hl.bind(main_mod .. " + J", hl.dsp.focus({ direction = "d" }))
hl.bind(main_mod .. " + K", hl.dsp.focus({ direction = "u" }))
hl.bind(main_mod .. " + L", hl.dsp.focus({ direction = "r" }))
hl.bind(main_mod .. " + LEFT", hl.dsp.focus({ direction = "l" }))
hl.bind(main_mod .. " + DOWN", hl.dsp.focus({ direction = "d" }))
hl.bind(main_mod .. " + UP", hl.dsp.focus({ direction = "u" }))
hl.bind(main_mod .. " + RIGHT", hl.dsp.focus({ direction = "r" }))

-- Workspaces 1-10: Super+number switches, Super+Shift+number sends the window there
for index, key in ipairs({ "1", "2", "3", "4", "5", "6", "7", "8", "9", "0" }) do
  local workspace = tostring(index)
  hl.bind(main_mod .. " + " .. key, hl.dsp.focus({ workspace = workspace }))
  hl.bind(main_mod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = workspace }))
end

hl.bind(main_mod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(main_mod .. " + mouse_up", hl.dsp.focus({ workspace = "e-1" }))

-- Super + drag: main button moves a window, the other button resizes it.
-- (left_handed in settings.lua swaps the physical buttons; these follow along.)
hl.bind(main_mod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(main_mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Scratchpad: a hidden workspace you can pop over everything
hl.bind(main_mod .. " + S", hl.dsp.workspace.toggle_special("magic"))
hl.bind(super_shift .. " + S", hl.dsp.window.move({ workspace = "special:magic", follow = false }))

-- Volume, microphone and media keys (swayosd shows the bubble)
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("swayosd-client --output-volume raise"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("swayosd-client --output-volume lower"), { locked = true, repeating = true })
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("swayosd-client --output-volume mute-toggle"), { locked = true })
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("swayosd-client --input-volume mute-toggle"), { locked = true })
hl.bind("XF86AudioNext", hl.dsp.exec_cmd("swayosd-client --playerctl next"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("swayosd-client --playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("swayosd-client --playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("swayosd-client --playerctl previous"), { locked = true })

-- Screenshots (saved to your Pictures folder)
hl.bind("PRINT", hl.dsp.exec_cmd("hyprshot -m output"))
hl.bind("CTRL + PRINT", hl.dsp.exec_cmd("hyprshot -m window"))
hl.bind("CTRL + SHIFT + PRINT", hl.dsp.exec_cmd("hyprshot -m region"))

-- Pickers: clipboard history and emoji
hl.bind(super_shift .. " + V", hl.dsp.exec_cmd("~/.config/rofi/scripts/clipboard.sh"))
hl.bind(main_mod .. " + PERIOD", hl.dsp.exec_cmd("rofimoji --selector rofi --action copy"))

-- Next wallpaper
hl.bind(super_shift .. " + W", hl.dsp.exec_cmd("~/.config/hypr/scripts/wallpaper.sh next"))

-- Session: lock, and log out gracefully (hyprshutdown asks apps to close first).
-- This machine's login screen is greetd (Noctalia greeter), not SDDM, so
-- hyprshutdown's NVIDIA + SDDM workaround (--vt) isn't used. If logging out
-- ever leaves a black screen, try "hyprshutdown --vt 1" (greetd's usual console).
hl.bind(super_shift .. " + L", hl.dsp.exec_cmd("hyprlock"))
hl.bind(main_mod .. " + M", hl.dsp.exec_cmd("hyprshutdown"))
