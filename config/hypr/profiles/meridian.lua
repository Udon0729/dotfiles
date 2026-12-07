-- Hyprland-only shell inspired by SaneAspect's public Meridian previews.
-- It deliberately does not read or write Plasma, Niri, Noctalia, KScreen,
-- fcitx5/Mozc, or browser configuration.

local mainMod = "SUPER"
local root = os.getenv("HOME") .. "/.config/hypr/meridian"
local script = root .. "/scripts/"

-- Profile-owned launch bindings keep Meridian independently restorable.
hl.bind(mainMod .. " + Return", hl.dsp.exec_cmd(script .. "terminal"))
hl.bind(mainMod .. " + T", hl.dsp.exec_cmd(script .. "terminal"))
hl.bind(mainMod .. " + D", hl.dsp.exec_cmd(script .. "launcher"))

hl.config({
    general = {
        gaps_in = 8,
        gaps_out = 14,
        border_size = 2,
        col = {
            active_border = {
                colors = { "rgba(70d9b9ee)", "rgba(cabeffee)" },
                angle = 45,
            },
            inactive_border = "rgba(87948e66)",
        },
    },

    decoration = {
        rounding = 12,
        rounding_power = 2,
        active_opacity = 0.97,
        inactive_opacity = 0.92,
        shadow = {
            enabled = true,
            range = 18,
            render_power = 3,
            color = "rgba(00000066)",
            offset = "0 5",
        },
        blur = {
            enabled = true,
            size = 4,
            passes = 2,
            vibrancy = 0.18,
            new_optimizations = true,
        },
    },

    misc = {
        force_default_wallpaper = 0,
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
    },
})

-- Keep the five-workspace composition visible on the primary display.
for i = 1, 5 do
    hl.workspace_rule({
        workspace = tostring(i),
        monitor = "HDMI-A-1",
        persistent = true,
    })
end

-- Blur the shell surfaces themselves while preserving their rounded CSS.
local shellLayers = {
    { name = "waybar", namespace = "^waybar$", alpha = 0.20 },
    { name = "rofi", namespace = "^rofi$", alpha = 0.15 },
    {
        name = "swaync",
        namespace = "^swaync-(control-center|notification-window)$",
        alpha = 0.15,
    },
    {
        name = "wlogout",
        namespace = "^(logout_dialog|wlogout)$",
        alpha = 0.05,
    },
}

for _, layer in ipairs(shellLayers) do
    hl.layer_rule({
        name = "meridian-" .. layer.name,
        match = { namespace = layer.namespace },
        blur = true,
        blur_popups = true,
        ignore_alpha = layer.alpha,
    })
end

-- Double-buffered wallpaper layers use Hyprland's compositor fade. Each image
-- is uploaded once; awww does not synthesize transition frames on the CPU.
hl.layer_rule({
    name = "meridian-wallpaper-crossfade",
    match = { namespace = "^awww-daemon(-meridian-.*)?$" },
    animation = "fade",
})

-- Shell, wallpaper, and session controls.
hl.bind(mainMod .. " + Space", hl.dsp.exec_cmd(script .. "launcher"))
hl.bind(mainMod .. " + W", hl.dsp.exec_cmd(script .. "wallpaper-menu"))
hl.bind(mainMod .. " + comma", hl.dsp.exec_cmd(script .. "theme-menu"))
hl.bind(
    mainMod .. " + S",
    hl.dsp.exec_cmd("swaync-client --toggle-panel")
)
hl.bind(
    mainMod .. " + SHIFT + D",
    hl.dsp.exec_cmd("swaync-client --toggle-dnd")
)
hl.bind(mainMod .. " + SHIFT + L", hl.dsp.exec_cmd(script .. "lock"))
hl.bind(
    mainMod .. " + SHIFT + C",
    hl.dsp.exec_cmd(script .. "clipboard")
)
hl.bind(mainMod .. " + SHIFT + P", hl.dsp.exec_cmd(script .. "power-menu"))
hl.bind(
    "ALT + Tab",
    hl.dsp.exec_cmd(
        "hyprctl dispatch cyclenext && hyprctl dispatch bringactivetotop"
    )
)

-- Captures are placed in ~/Pictures/Screenshots and opened in Swappy for
-- annotation. Nothing is written to Plasma's screenshot configuration.
hl.bind(
    mainMod .. " + Print",
    hl.dsp.exec_cmd(script .. "screenshot region")
)
hl.bind(
    mainMod .. " + SHIFT + Print",
    hl.dsp.exec_cmd(script .. "screenshot output")
)

-- Hardware/media keys use PipeWire, brightnessctl, and MPRIS directly.
hl.bind(
    "XF86AudioRaiseVolume",
    hl.dsp.exec_cmd("wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+"),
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
    "XF86AudioPlay",
    hl.dsp.exec_cmd("playerctl play-pause"),
    { locked = true }
)
hl.bind(
    "XF86AudioPause",
    hl.dsp.exec_cmd("playerctl play-pause"),
    { locked = true }
)
hl.bind(
    "XF86AudioNext",
    hl.dsp.exec_cmd("playerctl next"),
    { locked = true }
)
hl.bind(
    "XF86AudioPrev",
    hl.dsp.exec_cmd("playerctl previous"),
    { locked = true }
)
hl.bind(
    "XF86AudioStop",
    hl.dsp.exec_cmd("playerctl stop"),
    { locked = true }
)
hl.bind(
    "XF86MonBrightnessUp",
    hl.dsp.exec_cmd("brightnessctl set 5%+"),
    { locked = true, repeating = true }
)
hl.bind(
    "XF86MonBrightnessDown",
    hl.dsp.exec_cmd("brightnessctl set 5%-"),
    { locked = true, repeating = true }
)

hl.on("hyprland.start", function()
    hl.exec_cmd(script .. "session start")
end)

hl.on("hyprland.shutdown", function()
    hl.exec_cmd(script .. "session stop")
end)
