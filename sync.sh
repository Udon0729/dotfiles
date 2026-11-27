#!/usr/bin/env bash
# Pull the current live configs back into this repo (run from the repo root).
# Use after ad-hoc GUI edits (nwg-displays, EasyEffects, fcitx5, etc.) to
# capture the result before committing.
set -euo pipefail
cd "$(dirname "$0")"

RSYNC=(rsync -a
  --exclude='*backup*'
  --exclude='*.bak'
  --exclude='.pre-*'
  --exclude='cached_layouts'
  --exclude='*.log'
  --exclude='easyeffectsrc')

mkdir -p nixos config home

# /etc/nixos is root-owned; reading it needs sudo. /etc/nixos is its own git
# repository, so leave its .git out (it would nest a repo inside nixos/), and
# write the copies as the invoking user rather than root.
sudo rsync -rlpt --chown="$(id -u):$(id -g)" \
  --exclude='.git' --exclude='*backup*' --exclude='result' \
  /etc/nixos/ nixos/

for d in hypr niri kitty noctalia kanshi fcitx5 fontconfig gtk-3.0 gtk-4.0 \
         qt6ct easyeffects environment.d; do
  "${RSYNC[@]}" "$HOME/.config/$d/" "config/$d/"
done

cp "$HOME/.gtkrc-2.0" home/.gtkrc-2.0
mkdir -p home/.local/bin
cp "$HOME/.local/bin/touhou" home/.local/bin/touhou

git status --short
