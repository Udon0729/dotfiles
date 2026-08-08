-- Noctalia v5 integration for Hyprland only.
--
-- Noctalia's own TOML and state remain shared with Niri and are not changed
-- here. Plasma does not load this compositor configuration.

local mainMod = "SUPER"
local ipc = "noctalia msg "

-- A restrained blur profile for the integrated Renoir GPU and 1024x600 output.
-- Noctalia publishes the precise regions that Hyprland should blur.
hl.config({
    decoration = {
        blur = {
            enabled = true,
            size = 3,
            passes = 2,
            vibrancy = 0.1696,
        },
    },
})

-- Keep the main workspaces visible in Noctalia's workspace indicator.
for i = 1, 5 do
    hl.workspace_rule({
        workspace = tostring(i),
        monitor = "HDMI-A-1",
        persistent = true,
    })
end

-- Core Noctalia controls. Fuzzel remains available on Super+D.
hl.bind(
    mainMod .. " + Space",
    hl.dsp.exec_cmd(ipc .. "panel-toggle launcher")
)
hl.bind(
    mainMod .. " + S",
    hl.dsp.exec_cmd(ipc .. "panel-toggle control-center")
)
hl.bind(
    mainMod .. " + comma",
    hl.dsp.exec_cmd(ipc .. "settings-toggle")
)
hl.bind("ALT + Tab", hl.dsp.exec_cmd(ipc .. "window-switcher"))
hl.bind(
    mainMod .. " + SHIFT + L",
    hl.dsp.exec_cmd(ipc .. "session lock")
)
hl.bind(
    mainMod .. " + SHIFT + C",
    hl.dsp.exec_cmd(ipc .. "panel-toggle clipboard")
)
hl.bind(
    mainMod .. " + SHIFT + I",
    hl.dsp.exec_cmd(ipc .. "caffeine-toggle")
)
hl.bind(
    mainMod .. " + SHIFT + D",
    hl.dsp.exec_cmd(ipc .. "notification-dnd-toggle")
)
hl.bind(
    mainMod .. " + SHIFT + N",
    hl.dsp.exec_cmd(ipc .. "nightlight-force-toggle")
)
hl.bind(
    mainMod .. " + SHIFT + P",
    hl.dsp.exec_cmd(ipc .. "power-cycle")
)
hl.bind(
    mainMod .. " + SHIFT + S",
    hl.dsp.exec_cmd(ipc .. "panel-open control-center system")
)
hl.bind(
    mainMod .. " + SHIFT + G",
    hl.dsp.exec_cmd(
        ipc .. "plugin noctalia/screen_recorder:service all toggle"
    )
)

-- Screenshots use Noctalia's compositor-aware v5 IPC.
hl.bind(
    mainMod .. " + Print",
    hl.dsp.exec_cmd(ipc .. "screenshot-region")
)
hl.bind(
    mainMod .. " + SHIFT + Print",
    hl.dsp.exec_cmd(ipc .. "screenshot-fullscreen")
)

-- Media and hardware keys go through Noctalia so its OSD stays in sync.
hl.bind(
    "XF86AudioRaiseVolume",
    hl.dsp.exec_cmd(ipc .. "volume-up"),
    { locked = true, repeating = true }
)
hl.bind(
    "XF86AudioLowerVolume",
    hl.dsp.exec_cmd(ipc .. "volume-down"),
    { locked = true, repeating = true }
)
hl.bind(
    "XF86AudioMute",
    hl.dsp.exec_cmd(ipc .. "volume-mute"),
    { locked = true }
)
hl.bind(
    "XF86AudioMicMute",
    hl.dsp.exec_cmd(ipc .. "mic-mute"),
    { locked = true }
)
hl.bind(
    "XF86AudioPlay",
    hl.dsp.exec_cmd(ipc .. "media toggle"),
    { locked = true }
)
hl.bind(
    "XF86AudioPause",
    hl.dsp.exec_cmd(ipc .. "media toggle"),
    { locked = true }
)
hl.bind(
    "XF86AudioNext",
    hl.dsp.exec_cmd(ipc .. "media next"),
    { locked = true }
)
hl.bind(
    "XF86AudioPrev",
    hl.dsp.exec_cmd(ipc .. "media previous"),
    { locked = true }
)
hl.bind(
    "XF86AudioStop",
    hl.dsp.exec_cmd(ipc .. "media stop"),
    { locked = true }
)
hl.bind(
    "XF86MonBrightnessUp",
    hl.dsp.exec_cmd(ipc .. "brightness-up"),
    { locked = true, repeating = true }
)
hl.bind(
    "XF86MonBrightnessDown",
    hl.dsp.exec_cmd(ipc .. "brightness-down"),
    { locked = true, repeating = true }
)

-- Fit Noctalia Settings inside the current 1024x600 logical output.
hl.window_rule({
    match = {
        class = "dev.noctalia.Noctalia",
    },
    float = true,
    size = { 900, 520 },
})

-- Blur only Noctalia surfaces, and let Noctalia provide their animations.
hl.layer_rule({
    name = "noctalia",
    match = {
        namespace =
            "^noctalia-(bar-.+|notification|dock|panel|attached-panel|osd|window-switcher)$",
    },
    no_anim = true,
    ignore_alpha = 0.5,
    blur = true,
    blur_popups = true,
})

hl.on("hyprland.start", function()
    hl.exec_cmd("noctalia")
end)
