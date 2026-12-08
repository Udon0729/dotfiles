-- Hyprland-only shortcut reference.
--
-- The helper uses Kitty, which is already part of the system configuration.
-- A versioned state marker makes the automatic welcome a one-time event;
-- Super+/ remains available in every Hyprland session.

local shortcutScript =
    os.getenv("HOME") .. "/.config/hypr/scripts/show-shortcuts"

hl.bind(
    "SUPER + slash",
    hl.dsp.exec_cmd(shortcutScript)
)

hl.window_rule({
    name = "hyprland-shortcuts",
    match = {
        class = "hyprland-shortcuts",
    },
    float = true,
    center = true,
    size = { 900, 520 },
})

hl.on("hyprland.start", function()
    hl.exec_cmd(shortcutScript .. " --first-run")
end)
