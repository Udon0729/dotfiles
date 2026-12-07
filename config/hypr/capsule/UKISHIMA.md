# Ukishima integration

Pinned upstream revision: `56fcbdeaaf2a9af480e8c46c84b603990861d044`

Install path: `~/.local/share/quickshell/ukishima`

The repository is intentionally not installed through `remote-install.sh` and is
not updated from the in-app Update surface. Review a new upstream revision
before replacing the pinned checkout.

Local changes:

- `Singletons/Flags.qml`: default to autohide so a startup state-load race
  does not reserve a top band and leave windows offset from the screen edge.
- `Pill.qml`: disable drag-and-drop package installation.
- `surfaces/UpdateSurface.qml`: disable unreviewed `git pull` updates.
- `scripts/lock.sh`: route lock requests to the audited Capsule lock wrapper.
- `scripts/app-install.sh`: reject AppImage/drop installation.
- `scripts/rec-thumbs.sh`: supply the missing recording-thumbnail helper.
- `~/.local/state/ukishima/flags.json`: disable clock seconds.

The Capsule NixOS user target launches this checkout and does not start the
Capsule swaync or SwayOSD units because Ukishima owns notifications and OSDs.
The vendor `swaync.service` is user-masked to prevent D-Bus activation races.
The legacy Capsule island/control-center QML and its dedicated control scripts
are no longer in the active configuration; they are archived at
`~/.local/state/old-capsule-control-center-20260901-1825/`.

Rollback (if ever needed):

1. Restore the archived legacy UI files to `~/.config/hypr/capsule/`.
2. Restore the old `hyprland-capsule-quickshell.service` ExecStart pointing to
   `~/.config/hypr/capsule/Shell.qml`.
3. Re-add the Capsule swaync and SwayOSD units to the target.
4. Run `systemctl --user unmask swaync.service`.
5. Rebuild/switch NixOS and re-enter the Hyprland session.
