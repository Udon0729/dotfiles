#!/usr/bin/env bash
# switch-profile.sh — select which Hyprland shell profile shell_profile.lua
# loads, then deploy config/hypr to the live location.
#
# Usage:
#   ./switch-profile.sh            # show current and available profiles
#   ./switch-profile.sh meridian   # switch to a profile
set -euo pipefail
cd "$(dirname "$0")"

# Anything hyprland.lua already requires is not a swappable profile.
NON_PROFILES=" hyprland shell_profile monitors desktop overview shortcuts display-settings portal input_method "

PROFILES=()
for f in config/hypr/*.lua; do
  base="$(basename "$f" .lua)"
  case "$NON_PROFILES" in *" $base "*) continue ;; esac
  PROFILES+=("$base")
done

current="$(sed -n 's/^require("\(.*\)")$/\1/p' config/hypr/shell_profile.lua)"

if [ $# -eq 0 ]; then
  echo "current: ${current:-none}"
  echo "available: ${PROFILES[*]}"
  exit 0
fi

target="$1"
found=0
for p in "${PROFILES[@]}"; do [ "$p" = "$target" ] && found=1; done
if [ "$found" = 0 ]; then
  echo "unknown profile: $target (available: ${PROFILES[*]})" >&2
  exit 1
fi

printf 'require("%s")\n' "$target" > config/hypr/shell_profile.lua
./deploy.sh hypr
echo "profile is now: $target (restart the Hyprland session to apply)"
