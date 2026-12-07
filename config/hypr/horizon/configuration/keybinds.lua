-- Reference keybinds adapted to the host baseline. Bindings already owned
-- by hyprland.lua/desktop.lua (SUPER+Q close, SUPER+F fullscreen, SUPER+V
-- float, arrows, HJKL focus, CTRL+arrows move, wheel workspaces, mouse
-- drag/resize, workspace focus numbers, SUPER+SHIFT+E exit) are not
-- repeated because duplicate binds all fire on this Hyprland build.

local mainMod     = "SUPER"
local fileManager = "thunar"
local menu        = "walker"

hl.bind(mainMod .. " + E", hl.dsp.exec_cmd(fileManager))
hl.bind(mainMod .. " + R", hl.dsp.exec_cmd(menu))
hl.bind(mainMod .. " + S", hl.dsp.exec_cmd("firefox"))
hl.bind(mainMod .. " + C", hl.dsp.window.close())
hl.bind(mainMod .. " + U", hl.dsp.exec_cmd([[command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch exit]]))
hl.bind(mainMod .. " + X", hl.dsp.workspace.toggle_special("spotify"))
hl.bind(mainMod .. " + D", hl.dsp.exec_cmd("~/.config/hypr/horizon/scripts/toggle_layout.sh"))
hl.bind(mainMod .. " + SHIFT + A", hl.dsp.exec_cmd("~/.config/hypr/horizon/scripts/toggle_animation.sh"))

hl.bind(mainMod .. " + F1", hl.dsp.exec_cmd("~/.config/ironbar/scripts/ironbar-control.sh toggle"))
hl.bind(mainMod .. " + F2", hl.dsp.exec_cmd("~/.config/ironbar/scripts/ironbar-control.sh reload"))

hl.bind(mainMod .. " + ALT + L",   hl.dsp.exec_cmd("~/.config/hypr/horizon/scripts/smart_lock.sh"))
hl.bind(mainMod .. " + ALT + V",   hl.dsp.exec_cmd("copyq toggle"))
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.exec_cmd("~/.config/hypr/horizon/scripts/screenshot.sh"))

for i = 1, 9 do
    hl.bind(mainMod .. " + ALT + " .. i, hl.dsp.window.move({ workspace = i }))
end
hl.bind(mainMod .. " + ALT + 0", hl.dsp.window.move({ workspace = 10 }))

-- Scrolling layout column controls. SUPER+O stays owned by the overview
-- plugin on this host, so fit-all moves to SHIFT+O.
hl.bind(mainMod .. " + W",            hl.dsp.layout("colresize +conf"))
hl.bind(mainMod .. " + SHIFT + O",    hl.dsp.layout("fit all"))
hl.bind(mainMod .. " + ALT + O",      hl.dsp.layout("fit active"))
hl.bind(mainMod .. " + ALT + P",      hl.dsp.layout("promote"))
hl.bind(mainMod .. " + bracketleft",  hl.dsp.layout("colresize -0.1"))
hl.bind(mainMod .. " + bracketright", hl.dsp.layout("colresize +0.1"))
hl.bind(mainMod .. " + comma",        hl.dsp.layout("swapcol l"))
hl.bind(mainMod .. " + period",       hl.dsp.layout("swapcol r"))

hl.bind(mainMod .. " + SHIFT + R", hl.dsp.layout("expel"))
hl.bind(mainMod .. " + SHIFT + I", hl.dsp.layout("consume"))
hl.bind(mainMod .. " + SHIFT + T", hl.dsp.layout("consume_or_expel prev"))
hl.bind(mainMod .. " + M",         hl.dsp.layout("center"))

hl.bind(mainMod .. " + SHIFT + J", hl.dsp.layout("togglesplit"))
hl.bind(mainMod .. " + N",         hl.dsp.layout("rotatesplit"))

-- Group moves ride on top of the baseline CTRL+arrow window moves.
hl.bind(mainMod .. " + CTRL + SHIFT + left",  hl.dsp.window.move({ into_or_create_group = "l" }))
hl.bind(mainMod .. " + CTRL + SHIFT + right", hl.dsp.window.move({ into_or_create_group = "r" }))
hl.bind(mainMod .. " + CTRL + SHIFT + up",    hl.dsp.window.move({ into_or_create_group = "u" }))
hl.bind(mainMod .. " + CTRL + SHIFT + down",  hl.dsp.window.move({ into_or_create_group = "d" }))
hl.bind(mainMod .. " + CTRL + SHIFT + O",     hl.dsp.window.move({ out_of_group = true }))

local el = { locked = true, repeating = true }
local l  = { locked = true }

hl.bind("XF86AudioRaiseVolume",  hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"),  el)
hl.bind("XF86AudioLowerVolume",  hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),       el)
hl.bind("XF86AudioMute",         hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),      el)
hl.bind("XF86AudioMicMute",      hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),    el)
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+"),                   el)
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%-"),                   el)
hl.bind("Print",                 hl.dsp.exec_cmd([[mkdir -p ~/Pictures/quickshot && grim ~/Pictures/quickshot/quickshot_$(date +'%Y-%m-%d_%H-%M-%S').png]]), l)
hl.bind("XF86AudioNext",         hl.dsp.exec_cmd("playerctl next"),       l)
hl.bind("XF86AudioPause",        hl.dsp.exec_cmd("playerctl play-pause"), l)
hl.bind("XF86AudioPlay",         hl.dsp.exec_cmd("playerctl play-pause"), l)
hl.bind("XF86AudioPrev",         hl.dsp.exec_cmd("playerctl previous"),   l)
