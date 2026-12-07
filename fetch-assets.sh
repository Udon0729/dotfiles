#!/usr/bin/env bash
# fetch-assets.sh — copy the large assets that are deliberately not in git
# (wallpapers, qylock themes) from the machine that has them. Secrets do
# not travel this way: they are in git, encrypted (see secrets.sh).
#
# Usage:
#   ./fetch-assets.sh <host>       # from that machine over SSH (Tailscale SSH)
#   ./fetch-assets.sh /some/path   # from a mounted copy of a home directory
#   ./fetch-assets.sh -n ...       # show what would be copied
#
# The source can also be given as DOTFILES_ASSET_SOURCE in the environment.
#
# Safe to re-run: only missing or changed files are transferred, and nothing
# on this machine is deleted.
set -uo pipefail
cd "$(dirname "$0")"
source ./targets.sh

DRY=()
SRC="${DOTFILES_ASSET_SOURCE:-}"
for arg in "$@"; do
  case "$arg" in
    -n|--dry-run) DRY=(--dry-run) ;;
    *) SRC="$arg" ;;
  esac
done

if [ -z "$SRC" ]; then
  echo "usage: $0 [-n] <host or directory that has the assets>" >&2
  exit 1
fi
if [ "$SRC" = "$(hostname)" ]; then
  echo "this machine is the asset source ($SRC); nothing to fetch"
  exit 0
fi

case "$SRC" in
  /*) prefix="${SRC%/}/"; RSH=() ;;
  *)  prefix="$SRC:"
      RSH=(-e "ssh -o StrictHostKeyChecking=accept-new -o ConnectTimeout=10") ;;
esac

failed=()
for d in "${ASSET_DIRS[@]}"; do
  echo "==> $d"
  mkdir -p "$HOME/$d"
  if ! rsync -a --partial --info=stats1,progress2 --exclude='.git' \
      "${DRY[@]}" "${RSH[@]}" "$prefix$d/" "$HOME/$d/"; then
    failed+=("$d")
  fi
done

# qylock's themes can also come straight from upstream at the pinned commit.
repo=".local/share/qylock-trial/repo"
if [[ " ${failed[*]} " == *" $repo "* ]] && [ ${#DRY[@]} -eq 0 ] \
    && [ ! -d "$HOME/$repo/themes" ]; then
  echo "==> $repo: source unavailable, fetching $QYLOCK_REV from upstream"
  tmp="$(mktemp -d)"
  if git -C "$tmp" init -q \
      && git -C "$tmp" fetch -q --depth 1 "$QYLOCK_URL" "$QYLOCK_REV" \
      && git -C "$tmp" checkout -q FETCH_HEAD; then
    rm -rf "$tmp/.git"
    cp -a "$tmp/." "$HOME/$repo/"
    failed=("${failed[@]/$repo}")
  fi
  rm -rf "$tmp"
fi

missing=()
for d in "${failed[@]}"; do [ -n "$d" ] && missing+=("$d"); done
if [ ${#missing[@]} -gt 0 ]; then
  echo
  echo "could not fetch: ${missing[*]}" >&2
  echo "check that '$SRC' is reachable (tailscale status) and re-run $0" >&2
  exit 1
fi
echo "assets are in place"
