#!/usr/bin/env bash
set -eu

# MatugenColors.qml polls the isolated palette once per second.  Keep theme
# reloads local to this Quickshell profile; do not rewrite GTK, Qt, Kitty,
# SwayOSD, browser, or audio configuration shared with Plasma and Niri.
notify-send "Ilyamiro shell" "Wallpaper colors updated"
