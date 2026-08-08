-- Niri-like workspace overview for Hyprland.
--
-- The plugin binary is supplied by the pinned NixOS generation and built
-- against the exact Hyprland package used by this host. It does not use
-- hyprpm or write plugin state into the home directory.

local pluginPath = "/etc/hyprland/plugins/libhyprspace.so"

hl.plugin.load(pluginPath)

-- Match the Niri session's overview shortcut. The same key closes the panel.
hl.bind(
    "SUPER + O",
    hl.dsp.exec_cmd("hyprctl dispatch overview:toggle")
)
