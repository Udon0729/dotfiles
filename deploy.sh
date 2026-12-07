#!/usr/bin/env bash
# deploy.sh — push this repo's configs to their live locations.
#
# Usage:
#   ./deploy.sh                    # everything for the user session:
#                                  #   config/*, home/*, share, state, host
#   ./deploy.sh hypr kitty         # selected targets only
#   ./deploy.sh share              # ~/.local/share parts (Ukishima, qylock, icons)
#   ./deploy.sh state              # seed session state where missing
#   ./deploy.sh host               # this machine's monitor files (see below)
#   ./deploy.sh nixos              # /etc/nixos (uses sudo; never implied)
#   ./deploy.sh --force host       # overwrite live monitor files from the repo
#   ./deploy.sh restore <snap> ... # roll back a previous deploy
#
# Every deploy first snapshots the live directories it touches into
# ~/.local/state/dotfiles-snapshots/<branch>-<timestamp>/ so switching
# between rice branches is always reversible.
#
# Monitor layouts and other per-machine files (HOST_FILES in targets.sh) are
# kept under machines/<hostname>/ and are never touched by a directory
# deploy. The "host" target installs them only where the live file is
# missing (a fresh machine); --force overwrites.
set -euo pipefail
cd "$(dirname "$0")"
REPO="$(pwd)"

source ./targets.sh

STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles-snapshots"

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
  if [ ${#TARGETS[@]} -eq 0 ]; then
    for d in "$SNAP"/config/*/; do
      [ -d "$d" ] && TARGETS+=("$(basename "$d")")
    done
    for t in home share state; do
      [ -d "$SNAP/$t" ] && TARGETS+=("$t")
    done
  fi

  for t in "${TARGETS[@]}"; do
    if [ "$t" = nixos ]; then
      [ -d "$SNAP/nixos" ] || { echo "no nixos in snapshot" >&2; exit 1; }
      sudo rsync -rlpt --delete --chown=root:root "${EXCLUDE_NIXOS[@]}" \
        "$SNAP/nixos/" /etc/nixos/
      echo "restored /etc/nixos from $SNAP (run nixos-rebuild switch)"
    elif [ "$t" = share ] || [ "$t" = state ]; then
      [ -d "$SNAP/$t" ] || { echo "no $t in snapshot" >&2; exit 1; }
      rsync -a "$SNAP/$t/" "$HOME/.local/$t/"
      echo "restored ~/.local/$t from $SNAP"
    elif [ "$t" = home ]; then
      [ -d "$SNAP/home" ] || { echo "no home in snapshot" >&2; exit 1; }
      cp -a "$SNAP/home/." "$HOME/"
      echo "restored home files from $SNAP"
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
[ ${#TARGETS[@]} -gt 0 ] || TARGETS=("${CONFIG_DIRS[@]}" home share state host)

for t in "${TARGETS[@]}"; do
  case "$t" in
    nixos)
      mkdir -p "$SNAP_DIR/nixos"
      sudo rsync -rlpt --chown="$(id -u):$(id -g)" "${EXCLUDE_NIXOS[@]}" \
        /etc/nixos/ "$SNAP_DIR/nixos/"
      sudo rsync -rlpt --delete --chown=root:root "${EXCLUDE_NIXOS[@]}" \
        "$REPO/nixos/" /etc/nixos/
      echo "deployed /etc/nixos (snapshot: $SNAP_DIR/nixos)"
      echo "  rebuild with: sudo nixos-rebuild switch --flake /etc/nixos"
      # The configuration decrypts nixos/secrets/ when it is activated.
      [ -e "$SOPS_KEY_FILE" ] ||
        echo "  first install the secrets key: ./secrets.sh unlock  (no key at $SOPS_KEY_FILE)"
      ;;
    home)
      for f in "${HOME_FILES[@]}"; do
        [ -e "$REPO/home/$f" ] || [ -L "$REPO/home/$f" ] || continue
        if [ -e "$HOME/$f" ] || [ -L "$HOME/$f" ]; then
          mkdir -p "$SNAP_DIR/home/$(dirname "$f")"
          cp -pP "$HOME/$f" "$SNAP_DIR/home/$f"
        fi
        mkdir -p "$HOME/$(dirname "$f")"
        cp -pP --remove-destination "$REPO/home/$f" "$HOME/$f"
        echo "deployed ~/$f"
      done
      ;;
    share)
      for d in "${SHARE_DIRS[@]}"; do
        [ -d "$REPO/share/$d" ] || continue
        mapfile -t sx < <(share_excludes "$d")
        if [ -d "$HOME/.local/share/$d" ]; then
          mkdir -p "$SNAP_DIR/share/$d"
          rsync -a "${EXCLUDES[@]}" "${sx[@]}" \
            "$HOME/.local/share/$d/" "$SNAP_DIR/share/$d/"
        fi
        mkdir -p "$HOME/.local/share/$d"
        rsync -a --delete "${EXCLUDES[@]}" "${sx[@]}" \
          "$REPO/share/$d/" "$HOME/.local/share/$d/"
        echo "deployed ~/.local/share/$d"
      done
      # qylock's themes import Qt modules through these links. NixOS exposes
      # the modules at a fixed path (nixos/modules/qylock.nix).
      qy="$HOME/.local/share/qylock-trial"
      if [ -d "$qy" ]; then
        for m in qt5compat qtsvg; do
          [ -e "$qy/gc-$m" ] || ln -sfn "/etc/qylock/$m" "$qy/gc-$m"
        done
      fi
      ;;
    state)
      for f in "${STATE_FILES[@]}"; do
        [ -f "$REPO/state/$f" ] || continue
        live="$HOME/.local/state/$f"
        if [ ! -f "$live" ] || [ "$FORCE" = 1 ]; then
          if [ -f "$live" ]; then
            mkdir -p "$SNAP_DIR/state/$(dirname "$f")"
            cp -p "$live" "$SNAP_DIR/state/$f"
          fi
          mkdir -p "$(dirname "$live")"
          cp -p "$REPO/state/$f" "$live"
          echo "seeded state $f"
        fi
      done
      ;;
    host)
      for f in "${HOST_FILES[@]}"; do
        live="$HOME/.config/$f"
        if [ -f "$live" ]; then
          mkdir -p "$SNAP_DIR/config/$(dirname "$f")"
          cp -p "$live" "$SNAP_DIR/config/$f"
        fi
        if [ -f "$REPO/$HOST_DIR/$f" ]; then
          if [ ! -f "$live" ] || [ "$FORCE" = 1 ]; then
            mkdir -p "$(dirname "$live")"
            cp -p "$REPO/$HOST_DIR/$f" "$live"
            echo "deployed $HOST_NAME's $f"
          else
            echo "kept live $f (override with --force)"
          fi
        fi
      done
      # Fresh machine with nothing saved yet: the compositor configs include
      # these unconditionally, so make sure they at least exist.
      for f in "${HOST_PLACEHOLDERS[@]}"; do
        live="$HOME/.config/$f"
        if [ ! -e "$live" ] && [ -d "$(dirname "$live")" ]; then
          : > "$live"
          echo "created empty $f (configure displays, then ./sync.sh)"
        fi
      done
      ;;
    *)
      found=0
      for d in "${CONFIG_DIRS[@]}"; do [ "$t" = "$d" ] && found=1; done
      [ "$found" = 1 ] || { echo "unknown target: $t" >&2; exit 1; }
      [ -d "$REPO/config/$t" ] || continue # not part of this branch

      mapfile -t hx < <(host_excludes "$t")
      if [ -d "$HOME/.config/$t" ]; then
        mkdir -p "$SNAP_DIR/config/$t"
        rsync -a "${EXCLUDES[@]}" "$HOME/.config/$t/" "$SNAP_DIR/config/$t/"
      fi
      mkdir -p "$HOME/.config/$t"
      rsync -a --delete "${EXCLUDES[@]}" "${hx[@]}" \
        "$REPO/config/$t/" "$HOME/.config/$t/"
      echo "deployed ~/.config/$t"
      ;;
  esac
done

echo "snapshot: $SNAP_DIR"
