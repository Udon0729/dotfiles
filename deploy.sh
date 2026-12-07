#!/usr/bin/env bash
# deploy.sh — push this repo's configs to their live locations.
#
# Usage:
#   ./deploy.sh                    # all user configs (config/* + home/*)
#   ./deploy.sh hypr kitty         # selected targets only
#   ./deploy.sh nixos              # /etc/nixos (uses sudo)
#   ./deploy.sh --force ...        # also overwrite machine-local files
#   ./deploy.sh restore <snap> ... # roll back a previous deploy
#
# Every deploy first snapshots the live directories it touches into
# ~/.local/state/dotfiles-snapshots/<branch>-<timestamp>/ so switching
# between rice branches is always reversible.
set -euo pipefail
cd "$(dirname "$0")"
REPO="$(pwd)"

CONFIG_DIRS=(hypr niri kitty noctalia kanshi fcitx5 fontconfig gtk-3.0
  gtk-4.0 qt6ct easyeffects environment.d ghostty ironbar walker mako
  wlogout copyq btop matugen fastfetch yazi zathura)

STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles-snapshots"

# Files owned by display tools (nwg-displays, Noctalia). The live copy is
# usually newer than the repo copy, so keep it unless --force is given.
PROTECTED=(
  "hypr:monitors.lua"
  "niri:monitor.kdl"
  "niri:noctalia.kdl"
)

EXCLUDE_USER=(--exclude='*backup*' --exclude='*.bak' --exclude='.pre-*'
  --exclude='cached_layouts' --exclude='*.log' --exclude='*.qmlc'
  --exclude='easyeffectsrc')

# /etc/nixos is its own git repository and holds backups and a result link
# that the repo does not track. --delete must never touch them, and files
# written there stay root-owned.
EXCLUDE_NIXOS=(--exclude='.git' --exclude='*backup*' --exclude='result')

FORCE=0
RESTORE=""
TARGETS=()

for arg in "$@"; do
  case "$arg" in
    --force) FORCE=1 ;;
    restore) RESTORE=1 ;;
    *) TARGETS+=("$arg") ;;
  esac
done

if [ -n "$RESTORE" ]; then
  [ ${#TARGETS[@]} -ge 1 ] || {
    echo "usage: $0 restore <snapshot-dir> [targets...]" >&2; exit 1; }
  SNAP="${TARGETS[0]}"
  [ -d "$SNAP" ] || { echo "snapshot not found: $SNAP" >&2; exit 1; }
  TARGETS=("${TARGETS[@]:1}")
  [ ${#TARGETS[@]} -gt 0 ] || TARGETS=("${CONFIG_DIRS[@]}")

  for t in "${TARGETS[@]}"; do
    if [ "$t" = nixos ]; then
      [ -d "$SNAP/nixos" ] || { echo "no nixos in snapshot" >&2; exit 1; }
      sudo rsync -rlpt --delete --chown=root:root "${EXCLUDE_NIXOS[@]}" \
        "$SNAP/nixos/" /etc/nixos/
      echo "restored /etc/nixos from $SNAP (run nixos-rebuild switch)"
    else
      [ -d "$SNAP/config/$t" ] || {
        echo "no config/$t in snapshot" >&2; exit 1; }
      rsync -a "$SNAP/config/$t/" "$HOME/.config/$t/"
      echo "restored ~/.config/$t from $SNAP"
    fi
  done
  exit 0
fi

BRANCH="$(git rev-parse --abbrev-ref HEAD)"
DIRTY=""
git diff --quiet && git diff --cached --quiet || DIRTY="-dirty"
SNAP_DIR="$STATE_DIR/$BRANCH$DIRTY-$(date +%Y%m%d-%H%M%S)"
[ ${#TARGETS[@]} -gt 0 ] || TARGETS=("${CONFIG_DIRS[@]}" home nixos)

for t in "${TARGETS[@]}"; do
  case "$t" in
    nixos)
      mkdir -p "$SNAP_DIR/nixos"
      sudo rsync -rlpt --chown="$(id -u):$(id -g)" "${EXCLUDE_NIXOS[@]}" \
        /etc/nixos/ "$SNAP_DIR/nixos/"
      sudo rsync -rlpt --delete --chown=root:root "${EXCLUDE_NIXOS[@]}" \
        "$REPO/nixos/" /etc/nixos/
      echo "deployed /etc/nixos (snapshot: $SNAP_DIR/nixos)"
      echo "  rebuild with: sudo nixos-rebuild switch --flake /etc/nixos#nixos"
      ;;
    home)
      mkdir -p "$SNAP_DIR/home"
      cp -p "$HOME/.gtkrc-2.0" "$SNAP_DIR/home/.gtkrc-2.0"
      cp -p "$REPO/home/.gtkrc-2.0" "$HOME/.gtkrc-2.0"
      echo "deployed ~/.gtkrc-2.0"
      mkdir -p "$SNAP_DIR/home/.local/bin" "$HOME/.local/bin"
      [ -f "$HOME/.local/bin/touhou" ] && cp -p "$HOME/.local/bin/touhou" "$SNAP_DIR/home/.local/bin/touhou"
      cp -p "$REPO/home/.local/bin/touhou" "$HOME/.local/bin/touhou"
      echo "deployed ~/.local/bin/touhou"
      ;;
    *)
      found=0
      for d in "${CONFIG_DIRS[@]}"; do [ "$t" = "$d" ] && found=1; done
      [ "$found" = 1 ] || { echo "unknown target: $t" >&2; exit 1; }

      mkdir -p "$SNAP_DIR/config/$t"
      rsync -a "${EXCLUDE_USER[@]}" \
        "$HOME/.config/$t/" "$SNAP_DIR/config/$t/"
      rsync -a --delete "${EXCLUDE_USER[@]}" \
        "$REPO/config/$t/" "$HOME/.config/$t/"

      if [ "$FORCE" = 0 ]; then
        for p in "${PROTECTED[@]}"; do
          pt="${p%%:*}"; pf="${p#*:}"
          [ "$pt" = "$t" ] || continue
          if [ -f "$SNAP_DIR/config/$t/$pf" ]; then
            cp -p "$SNAP_DIR/config/$t/$pf" "$HOME/.config/$t/$pf"
            echo "kept machine-local $t/$pf (override with --force)"
          fi
        done
      fi
      echo "deployed ~/.config/$t"
      ;;
  esac
done

echo "snapshot: $SNAP_DIR"
