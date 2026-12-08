-- Audited NixOS port of ilyamiro's Hyprland + Quickshell desktop.
--
-- Plasma/SDDM, monitors.lua, keyd, fcitx5/Mozc, portals, browsers, and the
-- existing Meridian profile remain independent and reversible.

local mainMod = "SUPER"
local root = os.getenv("HOME") .. "/.config/hypr"
local scripts = root .. "/scripts/"
local session = root .. "/ilyamiro/session"

hl.config({
    general = {
        gaps_in = 4,
        gaps_out = 8,
        border_size = 2,
        resize_on_border = true,
        col = {
            active_border = {
                colors = { "rgba(f2b8b5ff)", "rgba(d0bcffee)" },
                angle = 45,
            },
            inactive_border = "rgba(4a404466)",
        },
    },

    decoration = {
        rounding = 8,
        rounding_power = 2,
        active_opacity = 1.0,
        -- Keep inactive windows opaque so a full-screen window on the
        -- secondary output does not require continuous background blending.
        inactive_opacity = 1.0,
        blur = {
            enabled = true,
            -- A small single-pass blur preserves the shell's visual depth
            -- without the full 4K cost of the original 8px/two-pass profile.
            size = 3,
            passes = 1,
            vibrancy = 0.15,
            new_optimizations = true,
        },
        shadow = {
            enabled = true,
            range = 12,
            render_power = 3,
            color = "rgba(00000055)",
            offset = "0 4",
        },
    },

    misc = {
        force_default_wallpaper = 0,
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
    },
})

hl.curve("ilyamiroEase", {
    type = "bezier",
    points = { { 0.05, 0.9 }, { 0.1, 1.0 } },
})

hl.animation({
    leaf = "windows",
    enabled = true,
    speed = 5,
    bezier = "ilyamiroEase",
    style = "popin 88%",
})
hl.animation({
    leaf = "layers",
    enabled = true,
    speed = 5,
    bezier = "ilyamiroEase",
    style = "fade",
})
hl.animation({
    leaf = "workspaces",
    enabled = true,
    speed = 5,
    bezier = "ilyamiroEase",
    style = "slide",
})

for _, layer in ipairs({
    -- Floating.qml and Main.qml use full-screen surfaces for edge/input
    -- handling. Their actual cards provide their own opaque backgrounds, so
    -- blurring those full-screen buffers adds 4K composition work without a
    -- meaningful visual benefit. Keep blur on the bar, notifications, and
    -- the short-lived screenshot overlay.
    {
        name = "shell",
        namespace = "^(quickshell|qs-popups|qs-screenshot-overlay)$",
    },
    { name = "lock", namespace = "^ext-session-lock$" },
}) do
    hl.layer_rule({
        name = "ilyamiro-" .. layer.name,
        match = { namespace = layer.namespace },
        blur = true,
        blur_popups = true,
        ignore_alpha = 0.12,
    })
end

local function shell(action)
    return hl.dsp.exec_cmd(scripts .. "qs_manager.sh " .. action)
end

hl.bind(mainMod .. " + Return", hl.dsp.exec_cmd("kitty"))
hl.bind(mainMod .. " + T", hl.dsp.exec_cmd("kitty"))
hl.bind(mainMod .. " + D", shell("toggle applauncher"))
hl.bind(mainMod .. " + C", shell("toggle clipboard"))
hl.bind(mainMod .. " + W", shell("toggle wallpaper"))
hl.bind(mainMod .. " + S", shell("toggle calendar"))
hl.bind(mainMod .. " + N", shell("toggle network"))
hl.bind(mainMod .. " + B", shell("toggle battery"))
hl.bind(mainMod .. " + H", shell("toggle guide"))
hl.bind(mainMod .. " + SHIFT + S", shell("toggle settings"))
hl.bind(mainMod .. " + SHIFT + V", shell("toggle volume"))
hl.bind(mainMod .. " + SHIFT + T", shell("toggle focustime"))
hl.bind(mainMod .. " + M", hl.dsp.exec_cmd("nwg-displays"))
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd(scripts .. "lock.sh"))
hl.bind(mainMod .. " + SHIFT + L", hl.dsp.exec_cmd(scripts .. "lock.sh"))
hl.bind(mainMod .. " + Print", hl.dsp.exec_cmd(scripts .. "screenshot.sh"))
hl.bind(
    mainMod .. " + SHIFT + Print",
    hl.dsp.exec_cmd(scripts .. "screenshot.sh --full --edit")
)

hl.bind(
    "XF86AudioRaiseVolume",
    hl.dsp.exec_cmd("swayosd-client --output-volume raise"),
    { locked = true, repeating = true }
)
hl.bind(
    "XF86AudioLowerVolume",
    hl.dsp.exec_cmd("swayosd-client --output-volume lower"),
    { locked = true, repeating = true }
)
hl.bind(
    "XF86AudioMute",
    hl.dsp.exec_cmd("swayosd-client --output-volume mute-toggle"),
    { locked = true }
)
hl.bind(
    "XF86AudioMicMute",
    hl.dsp.exec_cmd("swayosd-client --input-volume mute-toggle"),
    { locked = true }
)
hl.bind(
    "XF86MonBrightnessUp",
    hl.dsp.exec_cmd("swayosd-client --brightness raise"),
    { locked = true, repeating = true }
)
hl.bind(
    "XF86MonBrightnessDown",
    hl.dsp.exec_cmd("swayosd-client --brightness lower"),
    { locked = true, repeating = true }
)
hl.bind(
    "XF86AudioPlay",
    hl.dsp.exec_cmd(os.getenv("HOME") .. "/.config/hypr/scripts/quickshell/music/player_control.sh play-pause"),
    { locked = true }
)
hl.bind(
    "XF86AudioPause",
    hl.dsp.exec_cmd(os.getenv("HOME") .. "/.config/hypr/scripts/quickshell/music/player_control.sh play-pause"),
    { locked = true }
)
hl.bind(
    "XF86AudioNext",
    hl.dsp.exec_cmd(os.getenv("HOME") .. "/.config/hypr/scripts/quickshell/music/player_control.sh next"),
    { locked = true }
)
hl.bind(
    "XF86AudioPrev",
    hl.dsp.exec_cmd(os.getenv("HOME") .. "/.config/hypr/scripts/quickshell/music/player_control.sh previous"),
    { locked = true }
)

hl.on("hyprland.start", function()
    hl.exec_cmd(session .. " start")
end)

hl.on("hyprland.shutdown", function()
    hl.exec_cmd(session .. " stop")
end)
