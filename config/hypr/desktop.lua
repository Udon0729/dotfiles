-- Hyprland-only desktop ergonomics.
--
-- Keep display and keyboard layout ownership in hyprland.lua: the monitor
-- stays independent from Plasma/KScreen, while keyd continues to provide the
-- host's JIS-to-US conversion.

local mainMod = "SUPER"

hl.config({
    general = {
        gaps_in = 5,
        gaps_out = 10,
        resize_on_border = true,
        allow_tearing = false,
    },

    decoration = {
        rounding = 8,
        rounding_power = 2,
        shadow = {
            enabled = true,
            range = 8,
            render_power = 3,
            color = "rgba(00000055)",
            offset = "0 3",
        },
    },

    animations = {
        enabled = true,
    },

    dwindle = {
        preserve_split = true,
    },

    misc = {
        -- Meridian's awww service owns the wallpaper in this session.
        force_default_wallpaper = 0,
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
        animate_mouse_windowdragging = true,
        close_special_on_empty = true,
    },
})

-- Short, low-cost animations. Meridian layer surfaces use matching fades.
hl.curve("desktopEase", {
    type = "bezier",
    points = { { 0.22, 1 }, { 0.36, 1 } },
})
hl.curve("desktopLinear", {
    type = "bezier",
    points = { { 0, 0 }, { 1, 1 } },
})

hl.animation({
    leaf = "global",
    enabled = true,
    speed = 10,
    bezier = "default",
})
hl.animation({
    leaf = "windows",
    enabled = true,
    speed = 5,
    bezier = "desktopEase",
})
hl.animation({
    leaf = "windowsIn",
    enabled = true,
    speed = 5,
    bezier = "desktopEase",
    style = "popin 92%",
})
hl.animation({
    leaf = "windowsOut",
    enabled = true,
    speed = 3,
    bezier = "desktopEase",
    style = "popin 92%",
})
hl.animation({
    leaf = "fade",
    enabled = true,
    speed = 3,
    bezier = "desktopLinear",
})
hl.animation({
    leaf = "layers",
    enabled = true,
    speed = 3,
    bezier = "desktopEase",
})
hl.animation({
    leaf = "workspaces",
    enabled = true,
    speed = 4,
    bezier = "desktopEase",
    style = "slide",
})

-- Horizontal three-finger swipes remain native Hyprland workspace gestures.
-- Hyprspace's legacy vertical gesture hook is disabled in the Nix package
-- until the plugin migrates its settings to Hyprland's Lua config API.
hl.gesture({
    fingers = 3,
    direction = "horizontal",
    action = "workspace",
})

-- Window state and layout controls.
hl.bind(mainMod .. " + F", hl.dsp.window.fullscreen({ mode = 0 }))
hl.bind(mainMod .. " + SHIFT + F", hl.dsp.window.fullscreen({ mode = 1 }))
hl.bind(mainMod .. " + V", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + P", hl.dsp.window.pseudo())

-- HJKL complements the existing arrow-key focus bindings. Ctrl moves the
-- window, matching the movement convention in the Niri session.
local directions = {
    h = "left",
    j = "down",
    k = "up",
    l = "right",
}

for key, direction in pairs(directions) do
    hl.bind(mainMod .. " + " .. key, hl.dsp.focus({ direction = direction }))
    hl.bind(
        mainMod .. " + CTRL + " .. key,
        hl.dsp.window.move({ direction = direction })
    )
end

local arrowDirections = {
    left = "left",
    down = "down",
    up = "up",
    right = "right",
}

for key, direction in pairs(arrowDirections) do
    hl.bind(
        mainMod .. " + CTRL + " .. key,
        hl.dsp.window.move({ direction = direction })
    )
end

-- Workspace history, wheel navigation, and a scratchpad.
hl.bind(mainMod .. " + Tab", hl.dsp.focus({ workspace = "previous" }))
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up", hl.dsp.focus({ workspace = "e-1" }))
hl.bind(
    mainMod .. " + grave",
    hl.dsp.workspace.toggle_special("scratchpad")
)
hl.bind(
    mainMod .. " + SHIFT + grave",
    hl.dsp.window.move({ workspace = "special:scratchpad" })
)

-- Mouse move/resize and repeatable keyboard resizing.
hl.bind(
    mainMod .. " + mouse:272",
    hl.dsp.window.drag(),
    { mouse = true }
)
hl.bind(
    mainMod .. " + mouse:273",
    hl.dsp.window.resize(),
    { mouse = true }
)
hl.bind(
    mainMod .. " + minus",
    hl.dsp.window.resize({ x = -40, y = 0, relative = true }),
    { repeating = true }
)
hl.bind(
    mainMod .. " + equal",
    hl.dsp.window.resize({ x = 40, y = 0, relative = true }),
    { repeating = true }
)
hl.bind(
    mainMod .. " + SHIFT + minus",
    hl.dsp.window.resize({ x = 0, y = -40, relative = true }),
    { repeating = true }
)
hl.bind(
    mainMod .. " + SHIFT + equal",
    hl.dsp.window.resize({ x = 0, y = 40, relative = true }),
    { repeating = true }
)

-- These are inert on the current single-output setup, but make a second
-- monitor usable without changing any persistent output profile.
hl.bind(mainMod .. " + ALT + left", hl.dsp.focus({ monitor = "prev" }))
hl.bind(mainMod .. " + ALT + right", hl.dsp.focus({ monitor = "next" }))
hl.bind(
    mainMod .. " + ALT + SHIFT + left",
    hl.dsp.window.move({ monitor = "prev" })
)
hl.bind(
    mainMod .. " + ALT + SHIFT + right",
    hl.dsp.window.move({ monitor = "next" })
)

-- Small, targeted rules only; application placement remains user-driven.
hl.window_rule({
    name = "picture-in-picture",
    match = {
        title = "^([Pp]icture[- ]?[Ii]n[- ]?[Pp]icture)(.*)$",
    },
    float = true,
    pin = true,
})

hl.window_rule({
    name = "fix-xwayland-drags",
    match = {
        class = "^$",
        title = "^$",
        xwayland = true,
        float = true,
        fullscreen = false,
        pin = false,
    },
    no_focus = true,
})
