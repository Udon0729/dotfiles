-- Hyprland profile ported from Horizon0427/Arch-Config (Arch rice).
--
-- Appearance-focused port: gaps/borders/blur, spring animations, the
-- scrolling layout, ghostty + ironbar + walker + mako + wlogout +
-- hyprlock and wallpaper-driven matugen theming.
--
-- Shares the host baseline (hyprland.lua, desktop.lua, overview.lua,
-- portal.lua): bindings already defined there are not repeated here,
-- because Hyprland fires every matching bind and a duplicate would run
-- the dispatcher twice.

local mainMod = "SUPER"
local root = os.getenv("HOME") .. "/.config/hypr/horizon"

-- Make require("configuration.xxx") resolve inside the profile directory.
package.path = root .. "/?.lua;" .. root .. "/?/init.lua;" .. package.path

-- Reference env minus the host-incompatible bits: LANG/locale stay ja_JP
-- (input_method.lua provides the fcitx5 variables) and cursor sizes come
-- from cursor_fix.lua.
hl.env("XCURSOR_THEME",    "BreezeX-RosePine-Linux")
hl.env("HYPRCURSOR_THEME", "rose-pine-hyprcursor")
hl.env("GSK_RENDERER",     "gl")
hl.env("GDK_DISABLE",      "vulkan")

require("configuration.cursor_fix")
require("configuration.appearance")
require("configuration.animations2")
require("configuration.scrolling")
require("configuration.input")
require("configuration.keybinds")
require("configuration.rules")

-- Host launch bindings. SUPER+Q stays the baseline close action, so the
-- terminal lives on Return like the other profiles on this host.
hl.bind(mainMod .. " + Return", hl.dsp.exec_cmd("ghostty"))
hl.bind(mainMod .. " + T", hl.dsp.exec_cmd("ghostty"))
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd(root .. "/scripts/smart_lock.sh"))
hl.bind(
    mainMod .. " + Z",
    hl.dsp.exec_cmd(root .. "/session wallpaper-random")
)

hl.on("hyprland.start", function()
    -- The ironbar control script owns bar start/reload/toggle, matching
    -- the reference setup. The remaining daemons are user services in
    -- hyprland-horizon.target (nixos/horizon-shell.nix).
    hl.exec_cmd("~/.config/ironbar/scripts/ironbar-control.sh start top")
    hl.exec_cmd("blueman-applet")
    hl.exec_cmd("nm-applet")
    hl.exec_cmd("hyprsunset -t 6500 -g 100")
    hl.exec_cmd([[printf 'Xcursor.theme: %s\nXcursor.size: %s\n' "${XCURSOR_THEME:-BreezeX-RosePine-Linux}" "${XCURSOR_SIZE:-28}" | xrdb -merge]])
    hl.exec_cmd("sleep 2 && xsetroot -cursor_name left_ptr")
    hl.exec_cmd(root .. "/session start")
end)

hl.on("hyprland.shutdown", function()
    hl.exec_cmd("~/.config/ironbar/scripts/ironbar-control.sh stop")
    hl.exec_cmd(root .. "/session stop")
end)
