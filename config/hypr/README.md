# Hyprland rice configuration

This directory is the user-side Hyprland configuration. Its parent
`~/.config` is the local Git repository for the selected desktop files and
Hyprland-specific user units.

## Safe workflow

```text
git -C ~/.config status
git -C ~/.config diff -- hypr
git -C ~/.config log --oneline -- hypr
```

Profile switching is documented in `profiles/README.md` and is available via
`scripts/profilectl`. The current default is `ilyamiro`.

Generated or old `*.backup-*` files are deliberately left in place but are
ignored by Git. They are not deleted by the profile split; the Git history
starts from the live configuration captured in the initial commit.

The NixOS module that generates Ilyamiro systemd units is maintained in the
separate `/etc/nixos` repository. Do not replace Plasma or SDDM when changing
this directory.
