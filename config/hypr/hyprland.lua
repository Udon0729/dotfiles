-- Hyprland 0.55 baseline for this host.
--
-- Plasma 6 and SDDM remain the recovery desktop and login manager.
-- Plasma's EDID-specific display files are not read or modified here.
-- nwg-displays owns monitors.lua and reloads Hyprland after Apply.
require("monitors")

hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
require("input_method")

hl.config({
    general = {
        gaps_in = 4,
        gaps_out = 8,
        border_size = 2,
        layout = "dwindle",
    },

    decoration = {
        rounding = 6,
        shadow = {
            enabled = false,
        },
        blur = {
            enabled = false,
        },
    },

    animations = {
        enabled = false,
    },

    input = {
        -- keyd converts the physical JIS keyboard to the system US layout.
        -- Keeping Hyprland on US avoids applying the conversion twice.
        kb_layout = "us",
        follow_mouse = 1,
        touchpad = {
            natural_scroll = false,
        },
    },

    misc = {
        disable_hyprland_logo = false,
        force_default_wallpaper = -1,
    },
})

local mainMod = "SUPER"

hl.bind(mainMod .. " + Q", hl.dsp.window.close())
hl.bind(mainMod .. " + SHIFT + E", hl.dsp.exit())

hl.bind(mainMod .. " + left", hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + up", hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + down", hl.dsp.focus({ direction = "down" }))

for i = 1, 10 do
    local key = i % 10
    hl.bind(mainMod .. " + " .. key, hl.dsp.focus({ workspace = i }))
    hl.bind(
        mainMod .. " + SHIFT + " .. key,
        hl.dsp.window.move({ workspace = i })
    )
end

-- Keep session and shell integration separate. If either module needs to be
-- disabled, the terminal, launcher, workspace, close, and exit bindings remain.
-- Desktop enhancements and the optional overview are Hyprland-only modules;
-- neither one reads or writes Plasma's KScreen/KWin state.
require("desktop")
require("overview")
require("shortcuts")
require("display-settings")
require("games")
require("portal")
require("shell_profile")
