# Hyprland Meridian layer

This directory is isolated to the Hyprland session. It recreates the public
visual language of SaneAspect's Meridian previews with an original wallpaper,
Waybar, Rofi, SwayNC, Wlogout, Hyprlock, and Matugen-generated colors.

It does not modify Plasma/KWin monitor profiles, Niri, Noctalia, the shared
Kitty config, fcitx5/Mozc profiles, keyd, browsers, portals, or audio settings.
`monitors.lua` remains owned by nwg-displays.

The `scripts/session` hook imports Hyprland's live Wayland environment into the
user service manager, then restarts fcitx5 inside `hyprland-meridian.target`.
This gives GTK, Qt, XWayland, and Mozc the same three input-method variables as
the working Niri session.

Key controls:

- `Super+Space` or `Super+D`: launcher
- `Super+,`: theme picker
- `Super+W`: wallpaper browser
- `Super+S`: notifications/control center
- `Super+Shift+C`: clipboard history
- `Super+Shift+L`: lock
- `Super+Shift+P`: power menu
- `Super+Print`: region screenshot
- `Super+Shift+Print`: focused-output screenshot

The theme picker includes `Niri Current`. It reads Noctalia's effective or
last persisted wallpaper path and gives Hyprland the same image file directly;
the Niri/Noctalia settings are never rewritten.

Every wallpaper applied through the Meridian picker is passed through Matugen.
In the wallpaper browser, `Alt+S` toggles the selected image as a favorite.
Favorites are marked with a star and kept at the beginning of the grid.
Wallpaper changes use two alternating static Awww surfaces and Hyprland's GPU
layer fade; Awww does not generate transition frames on the CPU. The watcher
tracks the active surface, so a wallpaper changed by a different Awww command
is detected and the Waybar, Rofi, SwayNC, Kitty, Hyprlock, Wlogout, and
Hyprland border colors are regenerated from the image.

Plasma 6 remains the SDDM default and recovery session.
