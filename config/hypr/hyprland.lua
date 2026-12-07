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
        layout = "scrolling",
    },

    -- Native Niri/PaperWM-style scrolling layout. Keep the defaults explicit
    -- so the behavior remains stable across Hyprland updates.
    scrolling = {
        direction = "right",
        column_width = 0.5,
        explicit_column_widths = "0.333, 0.5, 0.667, 1.0",
        focus_fit_method = 1,
        follow_focus = true,
        fullscreen_on_one_column = true,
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

    render = {
        -- Allow fullscreen video to use direct scanout when eligible.
        direct_scanout = true,
    },

    -- Steam currently runs through XWayland. Avoid the low-resolution
    -- intermediate surface on the 1.5x-scaled primary display.
    xwayland = {
        force_zero_scaling = true,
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
-- Super+Shift+E (即終了) は削除: 確認なしでセッションが落ち、Moonlight越しに
-- Cmd+Shift+Eで誤爆すると外から復帰できない。ログアウトは Super+Esc の電源メニュー(確認あり)で行う。

-- Scrolling's native focus dispatcher keeps the active column in view.
hl.bind(mainMod .. " + left", hl.dsp.layout("focus l"))
hl.bind(mainMod .. " + right", hl.dsp.layout("focus r"))
hl.bind(mainMod .. " + up", hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + down", hl.dsp.focus({ direction = "down" }))

-- Column navigation and reordering, matching the official scrolling examples.
hl.bind(mainMod .. " + comma", hl.dsp.layout("move -col"))
hl.bind(mainMod .. " + period", hl.dsp.layout("move +col"))
hl.bind(mainMod .. " + SHIFT + comma", hl.dsp.layout("swapcol l"))
hl.bind(mainMod .. " + SHIFT + period", hl.dsp.layout("swapcol r"))

-- Match Niri's switch-preset-column-width bindings.
hl.bind(mainMod .. " + R", hl.dsp.layout("colresize +conf"))
hl.bind(mainMod .. " + SHIFT + R", hl.dsp.layout("colresize -conf"))

for i = 1, 10 do
    local key = i % 10
    hl.bind(mainMod .. " + " .. key, hl.dsp.focus({ workspace = i }))
    hl.bind(
        mainMod .. " + SHIFT + " .. key,
        hl.dsp.window.move({ workspace = i })
    )
end

-- Keep session and shell integration separate. If either module needs to be
-- disabled, the terminal, launcher, workspace, and close bindings remain.
-- Desktop enhancements and the optional overview are Hyprland-only modules;
-- neither one reads or writes Plasma's KScreen/KWin state.
require("desktop")
require("overview")
require("shortcuts")
require("display-settings")
require("games")
require("portal")
require("shell_profile")
