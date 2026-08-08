-- Initial layout for nwg-displays.
-- This file is the GUI-owned display configuration for Hyprland. Clicking
-- Apply in nwg-displays rewrites it and reloads Hyprland.

hl.monitor({
    output = "HDMI-A-1",
    mode = "3840x2160@120.000",
    position = "0x0",
    scale = 1.5,
    bitdepth = 8,
    vrr = 0,
})

hl.monitor({
    output = "DP-2",
    mode = "1024x600@59.821",
    position = "0x1440",
    scale = 1,
    bitdepth = 8,
    vrr = 0,
})
