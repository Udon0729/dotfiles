# Hyprland profiles

`hyprland.lua` contains the shared Hyprland configuration. The profile
selector is `../shell_profile.lua`, and the profile implementations live in
this directory.

The active profile is intentionally `ilyamiro`. It keeps the current desktop
as the default and leaves Plasma, SDDM, Niri, KWin output files, fcitx5/Mozc,
browser profiles, and other recovery paths independent.

## Select a profile

```text
~/.config/hypr/scripts/profilectl current
~/.config/hypr/scripts/profilectl list
~/.config/hypr/scripts/profilectl set meridian
```

`set` changes the next Hyprland startup selection. Log out and choose the
Hyprland session again from SDDM to apply it. A profile switch is not a
`hyprctl reload`, because the profile also owns systemd user services and
wallpaper/session processes.

Available profiles:

- `ilyamiro`: the current Quickshell-based desktop, preserved as the default.
- `meridian`: the existing independent Waybar/Rofi/SwayNC-based alternative.

The old top-level `noctalia.lua` is retained as an unselected legacy file; it
is not advertised as a tested profile.
