#!/usr/bin/env bash
# Pull the current live configs back into this repo (run from the repo root).
# Use after ad-hoc GUI edits (nwg-displays, EasyEffects, fcitx5, etc.) to
# capture the result before committing.
#
# The repo copy becomes a mirror of the live one: files deleted live are
# deleted here too (git keeps the history). Per-machine files go to
# machines/<hostname>/ instead of config/.
set -euo pipefail
cd "$(dirname "$0")"
source ./targets.sh

mkdir -p nixos config home share state "$HOST_DIR"

# /etc/nixos is root-owned; reading it needs sudo. /etc/nixos is its own git
# repository, so leave its .git out (it would nest a repo inside nixos/), and
# write the copies as the invoking user rather than root.
#
# Edits made here in nixos/ and not yet deployed would be overwritten by the
# mirror, so it only runs when nixos/ has no uncommitted changes.
NIXOS_RSYNC=(sudo rsync -rlpt --delete --chown="$(id -u):$(id -g)"
  --exclude='.git' --exclude='*backup*' --exclude='result')
if [ -z "$(git status --porcelain -- nixos)" ]; then
  "${NIXOS_RSYNC[@]}" /etc/nixos/ nixos/
elif [ -n "$("${NIXOS_RSYNC[@]}" --dry-run --itemize-changes /etc/nixos/ nixos/)" ]; then
  echo "sync: nixos/ has uncommitted changes that differ from /etc/nixos;" >&2
  echo "      left alone. Run './deploy.sh nixos' first if they should go live." >&2
fi

for d in "${CONFIG_DIRS[@]}"; do
  [ -d "$HOME/.config/$d" ] || continue
  mapfile -t hx < <(host_excludes "$d")
  mkdir -p "config/$d"
  rsync -a --delete "${EXCLUDES[@]}" "${hx[@]}" "$HOME/.config/$d/" "config/$d/"
done

for d in "${SHARE_DIRS[@]}"; do
  [ -d "$HOME/.local/share/$d" ] || continue
  mapfile -t sx < <(share_excludes "$d")
  mkdir -p "share/$d"
  rsync -a --delete "${EXCLUDES[@]}" "${sx[@]}" \
    "$HOME/.local/share/$d/" "share/$d/"
done

for f in "${STATE_FILES[@]}"; do
  [ -f "$HOME/.local/state/$f" ] || continue
  mkdir -p "state/$(dirname "$f")"
  cp -p "$HOME/.local/state/$f" "state/$f"
done

for f in "${HOME_FILES[@]}"; do
  [ -e "$HOME/$f" ] || [ -L "$HOME/$f" ] || continue
  mkdir -p "home/$(dirname "$f")"
  cp -pP "$HOME/$f" "home/$f"
done

for f in "${HOST_FILES[@]}"; do
  rm -f "config/$f" # a host file must not linger in the shared tree
  [ -f "$HOME/.config/$f" ] || continue
  mkdir -p "$HOST_DIR/$(dirname "$f")"
  cp -p "$HOME/.config/$f" "$HOST_DIR/$f"
done

git status --short
