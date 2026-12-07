-- Reconstructed capsule-style Hyprland + Quickshell desktop.
-- The visual proportions and transitions are based on saneAspect's 2026 video;
-- all configuration and shell code here is local and independently authored.

local mainMod = "SUPER"
local root = os.getenv("HOME") .. "/.config/hypr/capsule"
local scripts = root .. "/scripts/"
local session = scripts .. "session"
local ukishima = scripts .. "ukishimactl"
local terminal = "kitty --class capsule-terminal --config " .. root .. "/kitty.conf"

hl.config({
    general = {
        gaps_in = 8,
        gaps_out = 10,
        border_size = 1,
        resize_on_border = true,
        col = {
            active_border = "rgba(89dcebdd)",
            inactive_border = "rgba(cdd6f422)",
        },
    },

    decoration = {
        rounding = 18,
        rounding_power = 2,
        active_opacity = 1.0,
        -- Keep background windows opaque to avoid continuous 4K blending.
        inactive_opacity = 1.0,
        blur = {
            enabled = true,
            -- Single-pass blur leaves more GPU time for 4K/120 Hz rendering.
            size = 3,
            passes = 1,
            vibrancy = 0.12,
            new_optimizations = true,
            ignore_opacity = false,
        },
        shadow = {
            enabled = true,
            range = 18,
            render_power = 3,
            color = "rgba(00000066)",
            offset = "0 5",
        },
    },

    misc = {
        force_default_wallpaper = 0,
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
        animate_mouse_windowdragging = true,
        -- ロック画面 (Quickshell) が落ちたとき、hyprlock が引き継いで解錠できるようにする
        allow_session_lock_restore = true,
    },
})

hl.curve("capsuleEase", {
    type = "bezier",
    points = { { 0.05, 0.9 }, { 0.1, 1.0 } },
})

hl.curve("capsuleFade", {
    type = "bezier",
    points = { { 0.2, 0.0 }, { 0.0, 1.0 } },
})

hl.animation({
    leaf = "windows",
    enabled = true,
    speed = 6,
    bezier = "capsuleEase",
    style = "popin 92%",
})

hl.animation({
    leaf = "layers",
    enabled = true,
    speed = 6,
    bezier = "capsuleEase",
    style = "fade",
})

hl.animation({
    leaf = "fade",
    enabled = true,
    speed = 5,
    bezier = "capsuleFade",
})

hl.animation({
    leaf = "workspaces",
    enabled = true,
    speed = 6,
    bezier = "capsuleEase",
    style = "slide",
})

for _, layer in ipairs({
    { name = "shell", namespace = "^capsule-.*$" },
    { name = "notifications", namespace = "^(swaync-control-center|swaync-notification-window)$" },
    { name = "osd", namespace = "^swayosd$" },
}) do
    hl.layer_rule({
        name = "capsule-" .. layer.name,
        match = { namespace = layer.namespace },
        blur = true,
        blur_popups = true,
        ignore_alpha = 0.10,
    })
end

hl.bind(mainMod .. " + Return", hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + T", hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + D", hl.dsp.exec_cmd(ukishima .. " page launcher"))
hl.bind(mainMod .. " + Space", hl.dsp.exec_cmd(ukishima .. " page launcher"))
hl.bind(mainMod .. " + slash", hl.dsp.exec_cmd(ukishima .. " page launcher"))
hl.bind(mainMod .. " + W", hl.dsp.exec_cmd(ukishima .. " page wallpaper"))
hl.bind(mainMod .. " + C", hl.dsp.exec_cmd(ukishima .. " peek"))
hl.bind(mainMod .. " + M", hl.dsp.exec_cmd(ukishima .. " page display"))
hl.bind(mainMod .. " + SHIFT + T", hl.dsp.exec_cmd(ukishima .. " page theme"))
hl.bind(mainMod .. " + SHIFT + V", hl.dsp.exec_cmd(ukishima .. " page clipboard"))
hl.bind(mainMod .. " + N", hl.dsp.exec_cmd(ukishima .. " page link"))
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd(scripts .. "lock"))
hl.bind(mainMod .. " + Escape", hl.dsp.exec_cmd(ukishima .. " page power"))
hl.bind(mainMod .. " + Print", hl.dsp.exec_cmd(os.getenv("HOME") .. "/.config/hypr/scripts/screenshot.sh"))

hl.bind(
    "XF86AudioRaiseVolume",
    hl.dsp.exec_cmd("wpctl set-volume -l 1.5 @DEFAULT_AUDIO_SINK@ 5%+"),
    { locked = true, repeating = true }
)
hl.bind(
    "XF86AudioLowerVolume",
    hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),
    { locked = true, repeating = true }
)
hl.bind(
    "XF86AudioMute",
    hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),
    { locked = true }
)
hl.bind(
    "XF86AudioMicMute",
    hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),
    { locked = true }
)
hl.bind(
    "XF86MonBrightnessUp",
    hl.dsp.exec_cmd("sg i2c -c '" .. os.getenv("HOME") .. "/.local/bin/monitor-brightness +5'"),
    { locked = true, repeating = true }
)
hl.bind(
    "XF86MonBrightnessDown",
    hl.dsp.exec_cmd("sg i2c -c '" .. os.getenv("HOME") .. "/.local/bin/monitor-brightness -5'"),
    { locked = true, repeating = true }
)

hl.on("hyprland.start", function()
    hl.exec_cmd(session .. " start")
end)

hl.on("hyprland.shutdown", function()
    hl.exec_cmd(session .. " stop")
end)
